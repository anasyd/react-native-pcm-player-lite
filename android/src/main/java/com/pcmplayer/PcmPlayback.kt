package com.pcmplayer

import java.nio.ByteBuffer
import java.util.ArrayDeque
import kotlin.concurrent.thread

internal interface PcmOutput {
  fun pause()
  fun play()
  fun write(buffer: ByteBuffer): Int
  fun finishPriming(): Int = 0
  fun playbackHead(): Int
  fun underrunCount(): Int?
  fun flush()
  fun release()
}

internal data class PcmStatus(val state: String, val queueDepth: Int)

internal class PcmPlayback(
  private val createOutput: (Int) -> PcmOutput,
  private val decode: (String) -> ByteArray,
  private val emit: (String, String?) -> Unit
) {
  private class Chunk(val buffer: ByteBuffer) {
    var endFrame: Long? = null
  }

  private class Session(val output: PcmOutput, var preserve: Boolean) {
    var interrupted = false
    val pending = ArrayDeque<Chunk>()
    val unwritten = ArrayDeque<Chunk>()
    lateinit var worker: Thread
    var submittedFrames = 0L
    var renderedFrames = 0L
    var lastHead = 0L
    var underruns: Int? = null
    var reportedUnderrun = false
    var burstStartFrame = 0L
  }

  private val lock = Object()
  private var session: Session? = null
  private var invalidated = false

  @Synchronized
  fun start(rate: Double, preserve: Boolean = true) {
    require(rate in 8000.0..96000.0 && rate == rate.toInt().toDouble()) {
      "Sample rate must be an integer between 8000 and 96000"
    }
    synchronized(lock) {
      check(!invalidated) { "Playback module has been invalidated" }
      session?.let { it.preserve = preserve; return }
      val current = Session(createOutput(rate.toInt()), preserve)
      try {
        current.output.play()
        current.underruns = current.output.underrunCount()
        session = current
        current.worker = thread(name = "PcmPlayer", isDaemon = true) { runWorker(current) }
        emit("started", null)
      } catch (failure: Exception) {
        close(current, failure)
        throw failure
      }
    }
  }

  fun enqueueBase64(encoded: String) {
    val bytes = try {
      val normalized = encoded.filterNot { it == ' ' || it == '\n' || it == '\r' || it == '\t' }
      if (normalized.isEmpty()) return
      require(normalized.matches(BASE64) && normalized.length % 4 != 1 &&
        ('=' !in normalized || normalized.length % 4 == 0))
      decode(normalized).also { require(it.size % 2 == 0) }
    } catch (_: IllegalArgumentException) {
      synchronized(lock) { emit("error", "Expected base64-encoded 16-bit PCM") }
      return
    }
    if (bytes.isEmpty()) return
    synchronized(lock) {
      val current = session
      if (current == null) {
        emit("error", "Playback has not started")
        return
      }
      if (current.interrupted && !current.preserve) return
      if (current.pending.size == MAX_PENDING) {
        emit("error", "Playback queue is full")
        return
      }
      if (current.pending.isEmpty()) {
        current.burstStartFrame = current.submittedFrames
      }
      val chunk = Chunk(ByteBuffer.wrap(bytes))
      current.pending.addLast(chunk)
      current.unwritten.addLast(chunk)
      lock.notifyAll()
    }
  }

  fun status(): PcmStatus = synchronized(lock) {
    val depth = session?.pending?.size
    PcmStatus(if (session?.interrupted == true) "interrupted" else when (depth) {
      null -> "stopped"
      0 -> "idle"
      else -> "playing"
    }, depth ?: 0)
  }

  @Synchronized
  fun stop() {
    val current: Session
    val failure: Exception?
    synchronized(lock) {
      current = session ?: return
      failure = close(current)
    }
    joinWorker(current.worker)
    if (failure != null) throw failure
  }

  @Synchronized
  fun invalidate() {
    synchronized(lock) { invalidated = true }
    stop()
  }

  @Synchronized
  fun flush() {
    var failedSession: Session? = null
    var failure: Exception? = null
    synchronized(lock) {
      val current = session ?: return
      try {
        clearQueue(current)
      } catch (error: Exception) {
        failedSession = current
        failure = close(current, error)
      }
    }
    failedSession?.let { joinWorker(it.worker) }
    failure?.let { throw it }
  }

  private fun clearQueue(current: Session) {
    current.output.flush()
    if (!current.interrupted) current.output.play()
    current.pending.clear()
    current.unwritten.clear()
    current.submittedFrames = 0
    current.renderedFrames = 0
    current.lastHead = 0
    current.underruns = current.output.underrunCount()
    current.reportedUnderrun = false
    current.burstStartFrame = 0
  }

  @Synchronized
  fun focusChanged(output: PcmOutput, gained: Boolean, permanent: Boolean) {
    val current = synchronized(lock) { session } ?: return
    if (current.output !== output) return
    if (permanent) {
      stop()
      emit("error", "Audio focus lost. Start playback again to continue.")
      return
    }
    synchronized(lock) {
      if (session !== current || current.interrupted == !gained) return
      try {
        current.interrupted = !gained
        if (gained) {
          current.output.play()
          lock.notifyAll()
        } else {
          current.output.pause()
          if (!current.preserve) clearQueue(current)
        }
        emit(if (gained) "started" else "interrupted", null)
      } catch (failure: Exception) {
        if (session === current) close(current, failure)
        emit("error", failure.message)
      }
    }
  }

  private fun runWorker(current: Session) {
    while (true) {
      synchronized(lock) {
        if (session !== current) return
        try {
          if (current.interrupted || current.pending.isEmpty()) {
            lock.wait()
          } else {
            updateProgress(current)
            val wrote = write(current)
            if (!wrote && current.pending.isNotEmpty()) lock.wait(POLL_MS)
          }
        } catch (failure: Exception) {
          close(current, failure)
          emit("error", failure.message ?: "Audio playback failed")
        }
      }
    }
  }

  private fun updateProgress(current: Session) {
    val head = current.output.playbackHead().toLong() and HEAD_MASK
    current.renderedFrames += (head - current.lastHead) and HEAD_MASK
    current.lastHead = head

    val underruns = current.output.underrunCount()
    val previousUnderruns = current.underruns
    if (!current.reportedUnderrun && current.submittedFrames > current.burstStartFrame &&
      underruns != null && previousUnderruns != null && underruns > previousUnderruns
    ) {
      current.reportedUnderrun = true
      emit("underrun", null)
    }
    current.underruns = underruns

    while (true) {
      val endFrame = current.pending.peekFirst()?.endFrame ?: return
      if (endFrame > current.renderedFrames) return
      current.pending.removeFirst()
      if (current.pending.isEmpty()) {
        current.reportedUnderrun = false
        emit("drained", null)
      }
    }
  }

  private fun write(current: Session): Boolean {
    val chunk = current.unwritten.peekFirst()
    if (chunk == null) {
      if (current.pending.isEmpty()) return false
      val paddingFrames = current.output.finishPriming()
      current.submittedFrames += paddingFrames
      return paddingFrames > 0
    }
    val remaining = chunk.buffer.remaining()
    val count = current.output.write(chunk.buffer)
    check(count in 0..remaining && count % 2 == 0) { "AudioTrack write failed ($count)" }
    current.submittedFrames += count / 2
    if (!chunk.buffer.hasRemaining()) {
      chunk.endFrame = current.submittedFrames
      current.unwritten.removeFirst()
    }
    return count > 0
  }

  // Called with lock held so no write can race with output release.
  private fun close(current: Session, failure: Exception? = null): Exception? {
    session = null
    current.pending.clear()
    current.unwritten.clear()
    lock.notifyAll()
    return try {
      current.output.release()
      failure
    } catch (releaseError: Exception) {
      if (failure == null) releaseError else failure.apply { addSuppressed(releaseError) }
    }
  }

  private fun joinWorker(worker: Thread) {
    var interrupted = false
    while (worker.isAlive) {
      try {
        worker.join()
      } catch (_: InterruptedException) {
        interrupted = true
      }
    }
    if (interrupted) Thread.currentThread().interrupt()
  }

  private companion object {
    const val MAX_PENDING = 64
    const val POLL_MS = 5L
    const val HEAD_MASK = 0xffffffffL
    val BASE64 = Regex("[A-Za-z0-9+/]+={0,2}")
  }
}
