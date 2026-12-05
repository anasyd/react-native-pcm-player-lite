package com.pcmplayer

import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.util.Base64
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.modules.core.DeviceEventManagerModule
import java.nio.ByteBuffer

class PcmPlayerModule(reactContext: ReactApplicationContext) :
  ReactContextBaseJavaModule(reactContext) {

  private val playback = PcmPlayback(
    createOutput = ::createOutput,
    decode = { Base64.decode(it, Base64.DEFAULT) },
    emit = ::emitEvent
  )

  override fun getName() = "PcmPlayer"

  @ReactMethod
  fun start(sampleRate: Double, promise: Promise) =
    resolve(promise, "ERR_START") {
      playback.start(sampleRate)
      null
    }

  @ReactMethod
  fun enqueueBase64(b64: String) = playback.enqueueBase64(b64)

  @ReactMethod
  fun stop(promise: Promise) = resolve(promise, "ERR_STOP") {
    playback.stop()
    null
  }

  @ReactMethod
  fun flush(promise: Promise) = resolve(promise, "ERR_FLUSH") {
    playback.flush()
    null
  }

  @ReactMethod
  fun getStatus(promise: Promise) = resolve(promise, "ERR_STATUS") {
    val status = playback.status()
    Arguments.createMap().apply {
      putString("state", status.state)
      putInt("queueDepth", status.queueDepth)
    }
  }

  @ReactMethod
  fun addListener(eventName: String) = Unit

  @ReactMethod
  fun removeListeners(count: Double) = Unit

  override fun invalidate() {
    try {
      playback.invalidate()
    } finally {
      super.invalidate()
    }
  }

  private fun emitEvent(type: String, message: String?) {
    val context = reactApplicationContext
    if (!context.hasActiveReactInstance()) return
    val payload = Arguments.createMap().apply {
      putString("type", type)
      if (message != null) putString("message", message)
    }
    context.getJSModule(DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
      .emit("PcmPlayerEvent", payload)
  }

  private inline fun resolve(promise: Promise, code: String, action: () -> Any?) {
    try {
      promise.resolve(action())
    } catch (failure: Exception) {
      promise.reject(code, failure)
    }
  }

  private fun createOutput(rate: Int): PcmOutput {
    val minimum = AudioTrack.getMinBufferSize(
      rate, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT
    )
    check(minimum > 0) { "Unsupported AudioTrack format ($minimum)" }
    val track = AudioTrack(
      AudioManager.STREAM_MUSIC,
      rate,
      AudioFormat.CHANNEL_OUT_MONO,
      AudioFormat.ENCODING_PCM_16BIT,
      minimum * 2,
      AudioTrack.MODE_STREAM
    )
    if (track.state != AudioTrack.STATE_INITIALIZED) {
      track.release()
      error("Could not initialize AudioTrack")
    }
    return AudioTrackOutput(track, minimum * 2)
  }
}

private class AudioTrackOutput(
  private val track: AudioTrack,
  private val bufferBytes: Int
) : PcmOutput {
  private var needsPriming = Build.VERSION.SDK_INT < Build.VERSION_CODES.S
  private val silence by lazy { ByteBuffer.allocate(bufferBytes) }

  override fun play() {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) track.setStartThresholdInFrames(1)
    track.play()
  }

  override fun write(buffer: ByteBuffer): Int =
    track.write(buffer, buffer.remaining(), AudioTrack.WRITE_NON_BLOCKING)

  // Older Android versions can wait for a full buffer before rendering the first frame.
  // Pad only the initial short burst, and keep padding outside PCM chunk boundaries.
  override fun finishPriming(): Int {
    if (!needsPriming) return 0
    if (track.playbackHeadPosition != 0) {
      needsPriming = false
      return 0
    }
    silence.clear()
    val count = write(silence)
    check(count >= 0 && count % 2 == 0) { "AudioTrack priming failed ($count)" }
    needsPriming = count == bufferBytes
    return count / 2
  }

  override fun playbackHead(): Int = track.playbackHeadPosition

  override fun underrunCount(): Int? =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) track.underrunCount else null

  override fun flush() {
    track.pause()
    track.flush()
    needsPriming = Build.VERSION.SDK_INT < Build.VERSION_CODES.S
    play()
  }

  override fun release() {
    try {
      track.pause()
      track.flush()
    } finally {
      track.release()
    }
  }
}
