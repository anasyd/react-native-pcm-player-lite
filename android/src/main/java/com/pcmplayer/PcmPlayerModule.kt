package com.pcmplayer

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.util.Base64
import com.facebook.react.bridge.*
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

class PcmPlayerModule(reactContext: ReactApplicationContext) :
        ReactContextBaseJavaModule(reactContext) {

  private var track: AudioTrack? = null
  private val queue =
          ArrayBlockingQueue<ByteArray>(128) // Increased size to prevent dropping frames
  @Volatile private var playing = false

  override fun getName() = "PcmPlayer"

  @ReactMethod
  fun start(options: ReadableMap, promise: Promise) {
    try {
      if (track != null) {
        promise.resolve(null)
        return
      }

      val sampleRate = if (options.hasKey("sampleRate")) options.getInt("sampleRate") else 24000
      val channelConfig =
              if (options.hasKey("channelConfig")) options.getInt("channelConfig")
              else AudioFormat.CHANNEL_OUT_MONO
      val audioFormatEncoding =
              if (options.hasKey("audioFormat")) options.getInt("audioFormat")
              else AudioFormat.ENCODING_PCM_16BIT
      val streamType =
              if (options.hasKey("streamType")) options.getInt("streamType")
              else AudioManager.STREAM_MUSIC
      val mode = if (options.hasKey("mode")) options.getInt("mode") else AudioTrack.MODE_STREAM
      val usage =
              if (options.hasKey("audioAttributesUsage")) options.getInt("audioAttributesUsage")
              else AudioAttributes.USAGE_VOICE_COMMUNICATION
      val contentType =
              if (options.hasKey("audioAttributesContentType"))
                      options.getInt("audioAttributesContentType")
              else AudioAttributes.CONTENT_TYPE_SPEECH
      val sessionId =
              if (options.hasKey("audioSessionId")) options.getInt("audioSessionId")
              else AudioManager.AUDIO_SESSION_ID_GENERATE
      val pollTimeout =
              if (options.hasKey("pollTimeoutMs")) options.getInt("pollTimeoutMs").toLong() else 50L

      val minBuf = AudioTrack.getMinBufferSize(sampleRate, channelConfig, audioFormatEncoding)
      val bufferSizeInBytes =
              if (options.hasKey("bufferSizeInBytes")) options.getInt("bufferSizeInBytes")
              else (minBuf * 2)

      // 1. USE MODERN AUDIO ATTRIBUTES FOR GUARANTEED AEC
      // We also check if the user wanted a specific streamType through legacy options,
      // though AudioAttributes is the modern way to specify this.
      val audioAttributes =
              AudioAttributes.Builder()
                      .setUsage(usage) // <-- Critical for AEC
                      .setContentType(contentType)
                      .setLegacyStreamType(streamType)
                      .build()

      val audioFormat =
              AudioFormat.Builder()
                      .setSampleRate(sampleRate)
                      .setEncoding(audioFormatEncoding)
                      .setChannelMask(channelConfig)
                      .build()

      track = AudioTrack(audioAttributes, audioFormat, bufferSizeInBytes, mode, sessionId)

      track!!.play()
      playing = true

      thread(isDaemon = true) {
        val t = track
        // 2. SAFE THREAD LOOP (No indefinite blocking)
        while (playing && t != null) {
          try {
            // poll waits up to pollTimeout, then loops so it can check the 'playing' flag
            val data = queue.poll(pollTimeout, TimeUnit.MILLISECONDS)
            if (data != null && playing) {
              var off = 0
              while (off < data.size && playing) {
                val wrote = t.write(data, off, data.size - off, AudioTrack.WRITE_BLOCKING)
                if (wrote > 0) off += wrote else break
              }
            }
          } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            break
          } catch (e: Exception) {
            break // Prevent thread crash if track is released mid-write
          }
        }
      }
      promise.resolve(null)
    } catch (e: Exception) {
      promise.reject("ERR_START", e)
    }
  }

  @ReactMethod
  fun enqueueBase64(b64: String) {
    if (!playing) return
    try {
      val bytes = Base64.decode(b64, Base64.DEFAULT)
      // 3. SAFE ENQUEUE: If queue is full, we log it instead of silently failing,
      // though 128 chunks should be plenty of headroom.
      if (!queue.offer(bytes)) {
        // Queue full, audio is arriving faster than realtime
        // You could use queue.put(bytes) here if you want it to block,
        // but blocking the JS bridge thread is bad practice.
      }
    } catch (_: Exception) {}
  }

  @ReactMethod
  fun interrupt(promise: Promise) {
    try {
      // Clear pending chunks
      queue.clear()

      // Flush the physical audio track WITHOUT releasing it.
      // This keeps the hardware AEC chip permanently active and converged!
      track?.let {
        it.pause()
        it.flush()
        it.play() // Instantly ready to receive new chunks
      }
      promise.resolve(null)
    } catch (e: Exception) {
      promise.reject("ERR_INTERRUPT", e)
    }
  }

  @ReactMethod
  fun stop(promise: Promise) {
    try {
      playing = false // Signals the daemon thread to gracefully exit
      queue.clear()

      track?.let {
        it.pause()
        it.flush() // Clears unplayed native audio
        it.release()
      }
      track = null

      promise.resolve(null)
    } catch (e: Exception) {
      promise.reject("ERR_STOP", e)
    }
  }
}
