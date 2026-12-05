import Foundation
import React

@objc(PcmPlayer)
final class PcmPlayer: RCTEventEmitter {
  private let playback = PcmPlayback(makeRenderer: PcmAudioRenderer.init)

  override var methodQueue: DispatchQueue { playback.queue }

  override func supportedEvents() -> [String]! { ["PcmPlayerEvent"] }

  override func startObserving() {
    playback.sync {
      playback.emit = { [weak self] type, message in
        var body = ["type": type]
        body["message"] = message
        self?.sendEvent(withName: "PcmPlayerEvent", body: body)
      }
    }
  }

  override func stopObserving() {
    playback.sync { playback.emit = nil }
  }

  override func invalidate() {
    playback.sync {
      super.invalidate()
      playback.stop()
    }
  }

  @objc(start:withResolver:withRejecter:)
  func start(sampleRate: NSNumber, resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    playback.sync {
      do {
        try playback.start(sampleRate)
        resolve(nil)
      } catch PcmPlaybackError.invalidRate {
        reject("ERR_INVALID_RATE", PcmPlaybackError.invalidRate.localizedDescription, nil)
      } catch {
        reject("ERR_START", "Failed to start PCM playback", error)
      }
    }
  }

  @objc(enqueueBase64:)
  func enqueueBase64(_ base64: String) {
    playback.sync { playback.enqueue(base64) }
  }

  @objc(stop:withRejecter:)
  func stop(resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    playback.sync {
      playback.stop()
      resolve(nil)
    }
  }

  @objc(flush:withRejecter:)
  func flush(resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    playback.sync {
      playback.flush()
      resolve(nil)
    }
  }

  @objc(getStatus:withRejecter:)
  func getStatus(resolve: RCTPromiseResolveBlock, reject: RCTPromiseRejectBlock) {
    playback.sync { resolve(playback.status) }
  }

  @objc override static func requiresMainQueueSetup() -> Bool { false }
}
