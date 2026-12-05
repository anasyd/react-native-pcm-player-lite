import Foundation
import XCTest
@testable import PcmPlaybackCore


private enum TestError: Error {
  case startFailed
  case scheduleFailed
}

private final class Renderer: PcmRendering {
  var starts: [Double] = []
  var chunks: [Data] = []
  var completions: [() -> Void] = []
  var failure: ((String) -> Void)?
  var flushed = 0
  var stopped = 0
  var failStart = false
  var scheduleError: Error?

  func start(sampleRate: Double, onFailure: @escaping (String) -> Void) throws {
    starts.append(sampleRate)
    failure = onFailure
    if failStart { throw TestError.startFailed }
  }

  func schedule(_ data: Data, playedBack: @escaping () -> Void) throws {
    if let scheduleError = scheduleError { throw scheduleError }
    chunks.append(data)
    completions.append(playedBack)
  }

  func flush() {
    flushed += 1
    completions.forEach { $0() }
  }

  func stop() {
    stopped += 1
    completions.forEach { $0() }
  }
}

private final class Harness {
  var renderers: [Renderer] = []
  var events: [(String, String?)] = []
  var failStart = false
  lazy var playback = PcmPlayback { [unowned self] in
    let renderer = Renderer()
    renderer.failStart = self.failStart
    self.renderers.append(renderer)
    return renderer
  }

  init() {
    playback.emit = { [weak self] in self?.events.append(($0, $1)) }
  }

  var eventTypes: [String] { playback.sync { events.map { $0.0 } } }

  func start(_ rate: NSNumber = 24000) throws {
    try playback.sync { try playback.start(rate) }
  }

  func enqueue(_ chunk: String = "AAA=") {
    playback.sync { playback.enqueue(chunk) }
  }

  func assertStatus(_ state: String, _ depth: Int, file: StaticString = #filePath, line: UInt = #line) {
    let status = playback.sync { playback.status }
    XCTAssertEqual(status["state"] as? String, state, file: file, line: line)
    XCTAssertEqual(status["queueDepth"] as? Int, depth, file: file, line: line)
  }
}

final class PcmPlaybackTests: XCTestCase {
  func testInterruptionResumesOnlyWithPermissionAndWithoutExplicitStop() throws {
    for (allowed, stop) in [(true, false), (false, false), (true, true)] {
      let h = Harness()
      try h.start(16000)
      h.enqueue()
      h.playback.sync {
        h.playback.interruptionBegan()
        h.playback.interruptionBegan()
        h.playback.enqueue("AAA=")
        if stop { h.playback.stop() }
        h.playback.interruptionEnded(shouldResume: allowed)
        h.playback.interruptionEnded(shouldResume: allowed)
      }
      let resumed = allowed && !stop
      h.assertStatus(stop ? "stopped" : resumed ? "playing" : "interrupted", stop ? 0 : 2)
      XCTAssertEqual(h.renderers.count, resumed ? 2 : 1)
      XCTAssertEqual(h.renderers.last?.starts, [16000])
    }
  }

  func testQueuePolicyRetainsOrderOrDiscardsDuringInterruption() throws {
    for preserve in [true, false] {
      let h = Harness()
      try h.playback.sync { try h.playback.start(24000, preserve: preserve) }
      h.enqueue("AQA=")
      h.playback.sync { h.playback.interruptionBegan() }
      h.enqueue("AgA=")
      h.playback.sync { h.playback.interruptionEnded(shouldResume: true) }
      XCTAssertEqual(h.renderers.last?.chunks, preserve ? [Data([1, 0]), Data([2, 0])] : [])
    }
  }

  func testLifecycleAndRateValidation() throws {
    let harness = Harness()
    harness.assertStatus("stopped", 0)
    harness.playback.sync {
      harness.playback.flush()
      harness.playback.stop()
    }
    for rate: NSNumber in [7999, 96001, 24000.5, true, NSNumber(value: Double.nan),
                            NSNumber(value: Double.infinity)] {
      XCTAssertThrowsError(try harness.start(rate))
    }
    XCTAssertTrue(harness.renderers.isEmpty)
    try harness.start(8000)
    try harness.start(8000)
    harness.assertStatus("idle", 0)
    harness.enqueue()
    XCTAssertThrowsError(try harness.start(7999))
    harness.assertStatus("playing", 1)
    try harness.start(96000)
    harness.assertStatus("idle", 0)
    XCTAssertEqual(harness.renderers.map(\.starts), [[8000], [96000]])
    XCTAssertEqual(harness.renderers.map(\.stopped), [1, 0])
    harness.playback.sync {
      harness.playback.stop()
      harness.playback.stop()
    }
    harness.assertStatus("stopped", 0)
    try harness.start(96000)
    harness.assertStatus("idle", 0)
    XCTAssertEqual(harness.renderers.map(\.stopped), [1, 1, 0])
    XCTAssertEqual(harness.eventTypes, ["started", "started", "started"])
  }

  func testValidationAndScheduleFailure() throws {
    let harness = Harness()
    harness.enqueue("")
    harness.enqueue()
    XCTAssertEqual(harness.eventTypes, ["error"])
    try harness.start()
    harness.enqueue("")
    harness.enqueue("@@")
    harness.enqueue("AA==")
    let renderer = harness.renderers[0]
    renderer.scheduleError = TestError.scheduleFailed
    harness.enqueue()
    harness.assertStatus("idle", 0)
    XCTAssertTrue(renderer.chunks.isEmpty)
    XCTAssertEqual(harness.eventTypes, ["error", "started", "error", "error", "error"])
    renderer.scheduleError = nil
    harness.enqueue("AID/fw==")
    XCTAssertEqual(renderer.chunks, [Data([0, 128, 255, 127])])
    harness.assertStatus("playing", 1)
  }

  func testCapacityRejectsNewestUntilCompletionFreesASlot() throws {
    let harness = Harness()
    try harness.start()
    let renderer = harness.renderers[0]
    for value in 0..<64 {
      harness.enqueue(Data([UInt8(value), 0]).base64EncodedString())
    }
    harness.enqueue("")
    harness.enqueue("QAA=")
    harness.assertStatus("playing", 64)
    XCTAssertEqual(renderer.chunks, (0..<64).map { Data([UInt8($0), 0]) })
    XCTAssertEqual(harness.eventTypes, ["started", "error"])
    renderer.completions[0]()
    harness.assertStatus("playing", 63)
    harness.enqueue("QQA=")
    harness.assertStatus("playing", 64)
    XCTAssertEqual(renderer.chunks.last, Data([65, 0]))
  }

  func testConcurrentEnqueuesRespectCapacity() throws {
    let harness = Harness()
    try harness.start()
    DispatchQueue.concurrentPerform(iterations: 96) { _ in harness.enqueue() }
    harness.assertStatus("playing", 64)
    XCTAssertEqual(harness.renderers[0].chunks.count, 64)
    XCTAssertEqual(harness.eventTypes, ["started"] + Array(repeating: "error", count: 32))
  }

  func testDrainsOnceAfterAllPlaybackCallbacksAndCanDrainAgain() throws {
    let harness = Harness()
    try harness.start()
    harness.enqueue()
    harness.enqueue()
    let renderer = harness.renderers[0]
    renderer.completions[1]()
    renderer.completions[1]()
    harness.assertStatus("playing", 1)
    XCTAssertEqual(harness.eventTypes, ["started"])
    renderer.completions[0]()
    harness.assertStatus("idle", 0)
    XCTAssertEqual(harness.eventTypes, ["started", "drained"])
    harness.enqueue()
    renderer.completions[2]()
    harness.assertStatus("idle", 0)
    XCTAssertEqual(harness.eventTypes, ["started", "drained", "drained"])
  }

  func testFlushDiscardsOldCallbacksWhileKeepingSessionUsable() throws {
    let harness = Harness()
    try harness.start()
    harness.enqueue()
    let renderer = harness.renderers[0]
    harness.playback.sync {
      harness.playback.flush()
      harness.assertStatus("idle", 0)
      harness.enqueue()
    }
    renderer.completions[0]()
    harness.assertStatus("playing", 1)
    XCTAssertEqual(renderer.flushed, 1)
    XCTAssertEqual(renderer.stopped, 0)
    XCTAssertEqual(harness.eventTypes, ["started"])
    renderer.completions[1]()
    harness.assertStatus("idle", 0)
    XCTAssertEqual(harness.eventTypes, ["started", "drained"])
  }

  func testStartFailureCleansUpAndCanRetry() throws {
    let harness = Harness()
    harness.failStart = true
    XCTAssertThrowsError(try harness.start())
    harness.assertStatus("stopped", 0)
    XCTAssertEqual(harness.renderers[0].stopped, 1)
    XCTAssertTrue(harness.eventTypes.isEmpty)
    harness.failStart = false
    try harness.start()
    harness.assertStatus("idle", 0)
  }

  func testInterruptionStopsPlaybackAndOldSessionCannotAffectRestart() throws {
    let harness = Harness()
    try harness.start()
    harness.enqueue()
    let interrupted = harness.renderers[0]
    interrupted.failure?("Interrupted")
    harness.assertStatus("stopped", 0)
    XCTAssertEqual(interrupted.stopped, 1)
    XCTAssertEqual(harness.eventTypes, ["started", "error"])

    try harness.start()
    harness.enqueue()
    interrupted.failure?("Late error")
    interrupted.completions[0]()
    harness.assertStatus("playing", 1)
    XCTAssertEqual(harness.eventTypes, ["started", "error", "started"])
    harness.renderers[1].completions[0]()
    harness.assertStatus("idle", 0)
    XCTAssertEqual(harness.eventTypes, ["started", "error", "started", "drained"])
  }

  func testEngineStopsBeforeCallNotificationPreservesBothChunks() throws {
    let h = Harness()
    try h.start()
    h.enqueue("AQA=")
    h.renderers[0].scheduleError = PcmPlaybackError.engineStopped
    h.enqueue("AgA=")
    h.playback.sync { h.playback.interruptionBegan() }
    h.assertStatus("interrupted", 2)
    h.playback.sync { h.playback.interruptionEnded(shouldResume: true) }
    h.assertStatus("playing", 2)
    XCTAssertEqual(h.renderers[1].chunks, [Data([1, 0]), Data([2, 0])])
    XCTAssertEqual(h.eventTypes, ["started", "interrupted", "started"])
  }

  func testDeinitReleasesActiveRenderer() throws {
    let renderer = Renderer()
    var playback: PcmPlayback? = PcmPlayback { renderer }
    try playback?.sync { try playback?.start(24000) }
    playback = nil
    XCTAssertEqual(renderer.stopped, 1)
  }
}
