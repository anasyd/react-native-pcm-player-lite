# Troubleshoot playback

## The native module fails to link

Confirm you rebuilt the app after installing the package. For iOS, run `pod install` in the app's `ios` directory before rebuilding. In an Expo app, open your [development build](expo.md).

## The player starts but you hear silence

1. Run the [test tone](first-playback.md) to check the player independently of your server.
2. Verify that your server sends signed 16-bit little-endian mono PCM without a container header. If you use base64, decode a sample chunk and check for a nonempty, even byte count.
3. Await `start()` before enqueueing any audio. Pass the stream's actual sample rate to `start`.
4. Check the device volume and output route. If you call `stop()` as soon as the last message arrives, move that call after playback finishes.

## Audio sounds too fast, too slow, or distorted

Compare the producer's sample rate with the value passed to `start`. Check mono channel layout, sample width, and byte order. Use a PCM converter at the source if any of these differ from the expected format.

## Audio stutters or falls behind

Start with [20–40 ms chunks](buffering.md) and check arrival timing for long gaps or bursts. On the unreleased API, check `queueDepth` for backlog and, on supported Android devices, subscribe to `underrun` to investigate gaps. If the queue fills, reduce the burst size or pace the producer.

## A method is missing

Check the package source installed in your app and compare it with the [versioned API reference](api.md). The published 0.1.3 package exposes only `start`, `enqueueBase64`, and `stop`. Rebuild after installing a checkout with the expanded API.
