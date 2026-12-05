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
  private var pending = Set<UUID>()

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

  func start(_ rate: NSNumber) throws {
    let value = rate.doubleValue
    guard CFGetTypeID(rate) != CFBooleanGetTypeID(),
          (8000...96000).contains(value), value.rounded() == value else {
      throw PcmPlaybackError.invalidRate
    }
    guard sampleRate != value else { return }

    stop()
    let nextRenderer = makeRenderer()
    let id = UUID()
    let callbackQueue = queue
    do {
      try nextRenderer.start(sampleRate: value) { [weak self] message in
        callbackQueue.async { [weak self] in
          guard let self = self, self.sessionID == id else { return }
          self.stop()
          self.emit?("error", message)
        }
      }
    } catch {
      nextRenderer.stop()
      throw error
    }
    renderer = nextRenderer
    sessionID = id
    sampleRate = value
    emit?("started", nil)
  }

  func enqueue(_ base64: String) {
    guard !base64.isEmpty else { return }
    guard let renderer = renderer else {
      emit?("error", "PCM player is stopped")
      return
    }
    guard pending.count < Self.maximumPendingChunks else {
      emit?("error", "PCM queue is full")
      return
    }
    guard let data = Data(base64Encoded: base64), !data.isEmpty, data.count.isMultiple(of: 2) else {
      emit?("error", "Expected base64-encoded 16-bit PCM samples")
      return
    }

    let chunkID = UUID()
    let callbackQueue = queue
    pending.insert(chunkID)
    do {
      try renderer.schedule(data) { [weak self] in
        callbackQueue.async { [weak self] in
          guard let self = self, self.pending.remove(chunkID) != nil else { return }
          if self.pending.isEmpty {
            self.emit?("drained", nil)
          }
        }
      }
    } catch PcmPlaybackError.engineStopped {
      stop()
      emit?("error", PcmPlaybackError.engineStopped.localizedDescription)
    } catch {
      pending.remove(chunkID)
      emit?("error", error.localizedDescription)
    }
  }

  func flush() {
    pending.removeAll()
    renderer?.flush()
  }

  func stop() {
    pending.removeAll()
    sessionID = nil
    sampleRate = nil
    let previousRenderer = renderer
    renderer = nil
    previousRenderer?.stop()
  }

  var status: [String: Any] {
    let state = renderer == nil ? "stopped" : (pending.isEmpty ? "idle" : "playing")
    return ["state": state, "queueDepth": pending.count]
  }
}

enum PcmPlaybackError: LocalizedError {
  case invalidRate
  case bufferAllocation
  case engineStopped

  var errorDescription: String? {
    switch self {
    case .invalidRate:
      return "Sample rate must be an integer from 8000 to 96000 Hz"
    case .bufferAllocation:
      return "Failed to allocate a PCM audio buffer"
    case .engineStopped:
      return "PCM audio engine stopped"
    }
  }
}
