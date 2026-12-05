package com.pcmplayer

import java.nio.ByteBuffer
import java.util.Base64
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import org.junit.After
import org.junit.Assert.*
import org.junit.Test

class PcmPlaybackTest {
  private class Output : PcmOutput {
    @Volatile var head = 0
    @Volatile var underruns: Int? = null
    @Volatile var writable = false
    @Volatile var failWrite = false
    var failPlay = false
    var failFlush = false
    var failRelease = false
    var releases = 0
    var paddingFrames = 0
    val paddingWrites = LinkedBlockingQueue<Int>()
    val writes = LinkedBlockingQueue<Int>()
    val workers = LinkedBlockingQueue<Thread>()

    override fun pause() = Unit

    override fun play() {
      check(!failPlay) { "play failed" }
    }

    override fun write(buffer: ByteBuffer): Int {
      workers.offer(Thread.currentThread())
      if (failWrite) return -6
      if (!writable) return 0
      // Write one frame at a time to exercise partial writes.
      val firstByte = buffer.get().toInt()
      buffer.get()
      writes.offer(firstByte)
      return 2
    }

    override fun finishPriming(): Int {
      val count = paddingFrames
      paddingFrames = 0
      if (count > 0) paddingWrites.offer(count)
      return count
    }

    override fun playbackHead() = head
    override fun underrunCount() = underruns

    override fun flush() {
      check(!failFlush) { "flush failed" }
      head = 0
    }

    override fun release() {
      releases++
      check(!failRelease) { "release failed" }
    }
  }

  private var output = Output()
  private val rates = mutableListOf<Int>()
  private val events = LinkedBlockingQueue<Pair<String, String?>>()
  private val player = PcmPlayback(
    createOutput = { rates.add(it); output },
    decode = { Base64.getDecoder().decode(it) },
    emit = { type, message -> events.offer(type to message) }
  )

  @Test
  fun transientFocusUsesSelectedQueuePolicy() {
    for (preserve in listOf(true, false)) {
      output = Output()
      player.start(24000.0, preserve)
      player.enqueueBase64(encoded(11))
      player.focusChanged(output, false, false)
      player.enqueueBase64(encoded(22))
      assertEquals(PcmStatus("interrupted", if (preserve) 2 else 0), player.status())
      output.writable = true
      player.focusChanged(output, true, false)
      if (preserve) {
        assertEquals(11, output.writes.poll(2, TimeUnit.SECONDS))
        assertEquals(22, output.writes.poll(2, TimeUnit.SECONDS))
      } else assertEquals(PcmStatus("idle", 0), player.status())
      player.stop()
    }
  }

  @After
  fun cleanup() = player.stop()

  @Test
  fun validatesRateAndReleasesAfterFailedPlay() {
    for (rate in listOf(7999.0, 96001.0, 24000.5, Double.NaN, Double.POSITIVE_INFINITY)) {
      assertThrows(IllegalArgumentException::class.java) { player.start(rate) }
    }
    assertTrue(rates.isEmpty())

    output.failPlay = true
    assertThrows(IllegalStateException::class.java) { player.start(8000.0) }
    assertEquals(1, output.releases)
    assertEquals(PcmStatus("stopped", 0), player.status())
    assertNull(events.poll())
    output = Output()
    start(96000.0)
    assertEquals(listOf(8000, 96000), rates)
  }

  @Test
  fun repeatedStartStopJoinsWorkersAndAllowsRestart() {
    assertEquals(PcmStatus("stopped", 0), player.status())
    player.flush()
    player.stop()
    repeat(3) {
      output = Output()
      start()
      player.start(48000.0)
      player.enqueueBase64(encoded(1))
      val worker = output.workers.poll(2, TimeUnit.SECONDS)!!
      assertTrue(worker.isAlive)
      player.stop()
      player.stop()
      assertFalse(worker.isAlive)
      assertEquals(1, output.releases)
      assertEquals(PcmStatus("stopped", 0), player.status())
      assertNull(events.poll())
    }
    assertEquals(listOf(24000, 24000, 24000), rates)
  }

  @Test
  fun rejectsMalformedAndOddLengthPcmAndIgnoresEmptyInput() {
    player.enqueueBase64("")
    assertNull(events.poll())
    player.enqueueBase64(encoded(1))
    expectEvent("error")
    start()
    for (invalid in listOf("AA#A", "A", "AAA==", "AA==", "===", "AAAAA")) {
      player.enqueueBase64(invalid)
      expectEvent("error")
    }
    player.enqueueBase64(" \t\r\n")
    assertEquals(PcmStatus("idle", 0), player.status())
    assertNull(events.poll())
  }

  @Test
  fun rejectsNewestWhen64ChunksArePendingIncludingSubmittedAudio() {
    start()
    output.writable = true
    player.enqueueBase64(encoded(0))
    assertEquals(0, output.writes.poll(2, TimeUnit.SECONDS))
    output.writable = false
    for (frame in 1..64) player.enqueueBase64(encoded(frame))
    expectEvent("error")
    assertEquals(PcmStatus("playing", 64), player.status())
    output.writable = true
    for (frame in 1..63) assertEquals(frame, output.writes.poll(2, TimeUnit.SECONDS))
    assertNull(output.writes.poll(30, TimeUnit.MILLISECONDS))
    output.head = 64
    expectEvent("drained")
    assertEquals(PcmStatus("idle", 0), player.status())
  }

  @Test
  fun waitsForEveryFrameToRenderBeforeDrainingAndDrainsAgainOnNextBurst() {
    output.writable = true
    start()
    repeat(2) { burst ->
      player.enqueueBase64(encoded(1, 2))
      assertEquals(1, output.writes.poll(2, TimeUnit.SECONDS))
      assertEquals(2, output.writes.poll(2, TimeUnit.SECONDS))
      output.head = burst * 2 + 1
      assertNull(events.poll(30, TimeUnit.MILLISECONDS))
      assertEquals(PcmStatus("playing", 1), player.status())
      output.head++
      expectEvent("drained")
      assertEquals(PcmStatus("idle", 0), player.status())
      assertNull(events.poll())
    }
  }

  @Test
  fun primingSilenceDoesNotDelayDrainButCountsTowardLaterChunkPositions() {
    output.writable = true
    output.paddingFrames = 3
    start()
    player.enqueueBase64(encoded(1))
    assertEquals(1, output.writes.poll(2, TimeUnit.SECONDS))
    assertEquals(3, output.paddingWrites.poll(2, TimeUnit.SECONDS))
    output.head = 1
    expectEvent("drained")
    player.enqueueBase64(encoded(2))
    assertEquals(2, output.writes.poll(2, TimeUnit.SECONDS))
    output.head = 4
    assertNull(events.poll(30, TimeUnit.MILLISECONDS))
    output.head = 5
    expectEvent("drained")
  }

  @Test
  fun invalidationReleasesAnIdleSessionAndPreventsRestart() {
    start()
    player.invalidate()
    assertEquals(PcmStatus("stopped", 0), player.status())
    assertEquals(1, output.releases)
    assertThrows(IllegalStateException::class.java) { player.start(24000.0) }
    assertNull(events.poll())
  }

  @Test
  fun flushDiscardsSubmittedAndUnwrittenAudioAndResetsPlaybackHead() {
    output.writable = true
    start()
    player.enqueueBase64(encoded(1, 2))
    assertEquals(1, output.writes.poll(2, TimeUnit.SECONDS))
    assertEquals(2, output.writes.poll(2, TimeUnit.SECONDS))
    output.head = 1
    output.writable = false
    player.enqueueBase64(encoded(3))
    player.flush()
    assertEquals(PcmStatus("idle", 0), player.status())
    assertNull(events.poll())
    output.writable = true
    player.enqueueBase64(encoded(4))
    assertEquals(4, output.writes.poll(2, TimeUnit.SECONDS))
    output.head = 1
    expectEvent("drained")
    assertNull(output.writes.poll())
  }

  @Test
  fun nativeUnderrunCounterProducesOneEventPerBurst() {
    output.writable = true
    output.underruns = 0
    start()
    player.enqueueBase64(encoded(1, 2))
    assertEquals(1, output.writes.poll(2, TimeUnit.SECONDS))
    assertEquals(2, output.writes.poll(2, TimeUnit.SECONDS))
    output.underruns = 1
    expectEvent("underrun")
    output.underruns = 2
    assertNull(events.poll(30, TimeUnit.MILLISECONDS))
    output.head = 2
    expectEvent("drained")
  }

  @Test
  fun writeFailureStopsAndReleasesOutputAndPermitsRestart() {
    start()
    output.failWrite = true
    player.enqueueBase64(encoded(1))
    expectEvent("error")
    assertEquals(PcmStatus("stopped", 0), player.status())
    assertEquals(1, output.releases)
    output = Output()
    start()
  }

  @Test
  fun flushFailureJoinsWorkerAndLeavesPlayerStoppedEvenIfReleaseFails() {
    start()
    player.enqueueBase64(encoded(1))
    val worker = output.workers.poll(2, TimeUnit.SECONDS)!!
    output.failFlush = true
    output.failRelease = true
    val error = assertThrows(IllegalStateException::class.java) { player.flush() }
    assertEquals("flush failed", error.message)
    assertEquals("release failed", error.suppressed.single().message)
    assertFalse(worker.isAlive)
    assertEquals(PcmStatus("stopped", 0), player.status())
    assertEquals(1, output.releases)
  }

  private fun start(rate: Double = 24000.0) {
    player.start(rate)
    expectEvent("started")
    assertEquals(PcmStatus("idle", 0), player.status())
  }

  private fun expectEvent(type: String) {
    val event = events.poll(2, TimeUnit.SECONDS) ?: error("Missing event: $type")
    assertEquals(type, event.first)
    if (type == "error") assertFalse(event.second.isNullOrBlank())
  }

  private fun encoded(vararg frames: Int): String =
    Base64.getEncoder().encodeToString(frames.flatMap { listOf(it.toByte(), 0.toByte()) }.toByteArray())
}
