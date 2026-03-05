import Foundation
import AVFoundation
import React // <- This imports RCTPromiseResolveBlock / RCTPromiseRejectBlock

@objc(PcmPlayer)
class PcmPlayer: NSObject {

  private let engine = AVAudioEngine()
  private let player = AVAudioPlayerNode()
  private var fmt: AVAudioFormat?
  private var isStarted = false

  @objc(start:withResolver:withRejecter:)
  func start(options: NSDictionary,
             resolve: RCTPromiseResolveBlock,
             reject: RCTPromiseRejectBlock) {
    if isStarted {
      resolve(NSNull()) // avoid 'nil requires a contextual type'
      return
    }
    let sr = options["sampleRate"] as? Double ?? 24000.0

    let categoryStr = options["iosCategory"] as? String ?? "playback"
    let categoryMap: [String: AVAudioSession.Category] = [
      "playback": .playback,
      "playAndRecord": .playAndRecord,
      "record": .record,
      "ambient": .ambient,
      "soloAmbient": .soloAmbient,
      "multiRoute": .multiRoute
    ]
    let category = categoryMap[categoryStr] ?? .playback

    let defaultOpts = AVAudioSession.CategoryOptions.duckOthers.rawValue
    let optionsInt = (options["iosCategoryOptions"] as? NSNumber)?.uintValue ?? defaultOpts
    let categoryOptions = AVAudioSession.CategoryOptions(rawValue: optionsInt)

    do {
      try AVAudioSession.sharedInstance().setCategory(category, options: categoryOptions)
      try AVAudioSession.sharedInstance().setActive(true)
    } catch {
      // don't fail hard on session issues; TTS still likely works
    }

    // Use float32 format; we’ll feed converted int16 -> float32
    fmt = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: sr, channels: 1, interleaved: true)

    engine.attach(player)
    engine.connect(player, to: engine.mainMixerNode, format: fmt)
    do {
      try engine.start()
      player.play()
      isStarted = true
      resolve(NSNull())
    } catch {
      reject("ERR_START", "Failed to start audio engine", error)
    }
  }

  @objc(enqueueBase64:)
  func enqueueBase64(_ b64: NSString) {
    guard isStarted, let fmt = fmt else { return }
    guard let data = Data(base64Encoded: b64 as String) else { return }

    // Convert Int16 LE -> Float32
    let count = data.count / 2
    var floats = [Float](repeating: 0, count: count)
    data.withUnsafeBytes { (ptr: UnsafeRawBufferPointer) in
      let int16s = ptr.bindMemory(to: Int16.self)
      for i in 0..<count {
        floats[i] = Float(int16s[i]) / 32768.0
      }
    }

    let frameCount = AVAudioFrameCount(count)
    guard let buffer = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frameCount) else { return }
    buffer.frameLength = frameCount
    let ch = buffer.floatChannelData![0]
    floats.withUnsafeBufferPointer { src in
      ch.assign(from: src.baseAddress!, count: count)
    }

    player.scheduleBuffer(buffer, completionHandler: nil)
  }

  @objc(interrupt:withRejecter:)
  func interrupt(resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    if isStarted {
      player.stop() // Flushes the AVAudioPlayerNode queue
      if engine.isRunning {
        player.play()
      }
    }
    resolve(NSNull())
  }

  @objc(stop:withRejecter:)
  func stop(resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    if !isStarted {
      resolve(NSNull())
      return
    }
    player.stop()
    engine.stop()
    isStarted = false
    resolve(NSNull())
  }

  @objc static func requiresMainQueueSetup() -> Bool { false }
}
