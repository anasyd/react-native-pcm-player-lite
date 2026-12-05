import AVFoundation

final class PcmAudioRenderer: PcmRendering {
  private let engine = AVAudioEngine()
  private let player = AVAudioPlayerNode()
  private let session = AVAudioSession.sharedInstance()
  private var format: AVAudioFormat?
  private var sessionActive = false
  private var observers: [NSObjectProtocol] = []

  func start(sampleRate: Double, onFailure: @escaping (String) -> Void) throws {
    guard let format = AVAudioFormat(
      commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false
    ) else {
      throw PcmPlaybackError.invalidRate
    }

    let notifications = NotificationCenter.default
    observers = [
      notifications.addObserver(forName: AVAudioSession.interruptionNotification,
                                object: session, queue: nil) { notification in
        if notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
          == AVAudioSession.InterruptionType.began.rawValue {
          onFailure("Audio playback was interrupted")
        }
      },
      notifications.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification,
                                object: session, queue: nil) { _ in
        onFailure("Audio media services were reset")
      }
    ]

    try session.setCategory(.playback, options: [.duckOthers])
    try session.setActive(true)
    sessionActive = true

    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: format)
    try engine.start()
    self.format = format
    observers.append(
      notifications.addObserver(forName: .AVAudioEngineConfigurationChange,
                                object: engine, queue: nil) { _ in
        onFailure("Audio engine configuration changed")
      }
    )
  }

  func schedule(_ data: Data, playedBack: @escaping () -> Void) throws {
    guard engine.isRunning else { throw PcmPlaybackError.engineStopped }
    guard let format = format,
          let frameCount = AVAudioFrameCount(exactly: data.count / 2),
          let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount),
          let channel = buffer.floatChannelData?[0] else {
      throw PcmPlaybackError.bufferAllocation
    }
    buffer.frameLength = frameCount
    data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
      for frame in 0..<Int(frameCount) {
        let offset = frame * 2
        let sample = UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
        channel[frame] = Float(Int16(bitPattern: sample)) / 32768
      }
    }

    player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in
      playedBack()
    }
    if !player.isPlaying {
      player.play()
    }
  }

  func flush() {
    player.stop()
  }

  func stop() {
    observers.forEach { NotificationCenter.default.removeObserver($0) }
    observers.removeAll()
    if player.engine != nil {
      player.stop()
      engine.stop()
      engine.detach(player)
    }
    format = nil
    if sessionActive {
      try? session.setActive(false, options: [.notifyOthersOnDeactivation])
      sessionActive = false
    }
  }
}
