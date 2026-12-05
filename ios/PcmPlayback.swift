import CoreFoundation
import Foundation

protocol PcmRendering: AnyObject {
  func start(sampleRate: Double, onFailure: @escaping (String) -> Void) throws
  func schedule(_ data: Data, playedBack: @escaping () -> Void) throws
  func flush()
  func stop()
}

// Calls from React Native and renderer callbacks are serialized on this queue.
final class PcmPlayback {
  static let maximumPendingChunks = 64

  let queue = DispatchQueue(label: "com.pcmplayer.playback")
  private let queueKey = DispatchSpecificKey<Bool>()
  private let makeRenderer: () -> PcmRendering
  private var renderer: PcmRendering?
  private var sessionID: UUID?
  private var sampleRate: Double?
  private var engineRecoveryID: UUID?
  private var interruptedRate: Double?
  private var preserveQueue = true
  private var retained: [Data] = []
  private var pending: [(id: UUID, data: Data)] = []

  var emit: ((String, String?) -> Void)?

  init(makeRenderer: @escaping () -> PcmRendering) {
    self.makeRenderer = makeRenderer
    queue.setSpecific(key: queueKey, value: true)
  }

  deinit {
    renderer?.stop()
  }

  func sync<T>(_ body: () throws -> T) rethrows -> T {
    if DispatchQueue.getSpecific(key: queueKey) == true {
      return try body()
    }
    return try queue.sync(execute: body)
  }

  func start(_ rate: NSNumber, preserve: Bool = true) throws {
    let value = rate.doubleValue
    guard CFGetTypeID(rate) != CFBooleanGetTypeID(),
          (8000...96000).contains(value), value.rounded() == value else {
      throw PcmPlaybackError.invalidRate
    }
    preserveQueue = preserve
    guard sampleRate != value else { return }

    let previousInterruption = interruptedRate
    let restore = interruptedRate == value && preserve ? retained : []
    stop()
    let nextRenderer = makeRenderer()
    let id = UUID()
    let callbackQueue = queue
    do {
      try nextRenderer.start(sampleRate: value) { [weak self] message in
        callbackQueue.async { [weak self] in
          guard let self = self, self.sessionID == id else { return }
          if message == PcmPlaybackError.configurationChanged.localizedDescription {
            self.engineInterrupted()
          } else {
            self.stop()
            self.emit?("error", message)
          }
        }
      }
    } catch {
      nextRenderer.stop()
      interruptedRate = previousInterruption
      retained = restore
      throw error
    }
    renderer = nextRenderer
    sessionID = id
    sampleRate = value
    emit?("started", nil)
    for data in restore {
      guard sessionID == id else { break }
      schedule(data, on: nextRenderer)
    }
  }

  func enqueue(_ base64: String) {
    guard !base64.isEmpty, interruptedRate == nil || preserveQueue else { return }
    guard renderer != nil || interruptedRate != nil else {
      emit?("error", "PCM player is stopped")
      return
    }
    guard pending.count + retained.count < Self.maximumPendingChunks else {
      emit?("error", "PCM queue is full")
      return
    }
    guard let data = Data(base64Encoded: base64), !data.isEmpty, data.count.isMultiple(of: 2) else {
      emit?("error", "Expected base64-encoded 16-bit PCM samples")
      return
    }

    if let renderer = renderer {
      schedule(data, on: renderer)
    } else {
      retained.append(data)
    }
  }

  private func schedule(_ data: Data, on renderer: PcmRendering) {
    let chunkID = UUID()
    let callbackQueue = queue
    pending.append((chunkID, data))
    do {
      try renderer.schedule(data) { [weak self] in
        callbackQueue.async { [weak self] in
          guard let self = self, let index = self.pending.firstIndex(where: { $0.id == chunkID }) else { return }
          self.pending.remove(at: index)
          if self.pending.isEmpty {
            self.emit?("drained", nil)
          }
        }
      }
    } catch PcmPlaybackError.engineStopped {
      engineInterrupted()
    } catch {
      pending.removeAll { $0.id == chunkID }
      emit?("error", error.localizedDescription)
    }
  }

  func flush() {
    retained.removeAll()
    pending.removeAll()
    renderer?.flush()
  }

  // The engine can stop before AVAudioSession delivers the interruption notification.
  private func engineInterrupted() {
    interruptionBegan()
    let id = UUID()
    engineRecoveryID = id
    queue.asyncAfter(deadline: .now() + .milliseconds(500)) { [weak self] in
      guard let self = self, self.engineRecoveryID == id else { return }
      self.interruptionEnded(shouldResume: true)
    }
  }

  func interruptionBegan() {
    engineRecoveryID = nil
    guard let rate = sampleRate else { return }
    let saved = preserveQueue ? pending.map { $0.data } : []
    stop()
    retained = saved
    interruptedRate = rate
    emit?("interrupted", nil)
  }

  func interruptionEnded(shouldResume: Bool) {
    engineRecoveryID = nil
    guard let rate = interruptedRate else { return }
    guard shouldResume else {
      emit?("error", "Playback requires a manual restart after interruption")
      return
    }
    do { try start(NSNumber(value: rate), preserve: preserveQueue) }
    catch { emit?("error", error.localizedDescription) }
  }

  func stop() {
    engineRecoveryID = nil
    retained.removeAll()
    interruptedRate = nil
    pending.removeAll()
    sessionID = nil
    sampleRate = nil
    let previousRenderer = renderer
    renderer = nil
    previousRenderer?.stop()
  }

  var status: [String: Any] {
    let state = interruptedRate != nil ? "interrupted" : renderer == nil ? "stopped" : (pending.isEmpty ? "idle" : "playing")
    return ["state": state, "queueDepth": pending.count + retained.count]
  }
}

enum PcmPlaybackError: LocalizedError {
  case invalidRate
  case bufferAllocation
  case configurationChanged
  case engineStopped

  var errorDescription: String? {
    switch self {
    case .invalidRate:
      return "Sample rate must be an integer from 8000 to 96000 Hz"
    case .bufferAllocation:
      return "Failed to allocate a PCM audio buffer"
    case .configurationChanged:
      return "Audio engine configuration changed"
    case .engineStopped:
      return "PCM audio engine stopped"
    }
  }
}
