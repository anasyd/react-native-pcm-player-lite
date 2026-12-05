# Changelog

## 0.2.0

- Choose how iOS and Android handle temporary audio interruptions with `interruptionPolicy`. The default `preserve` keeps queued chunks for playback when audio resumes. Use `discard` to clear queued audio and drop chunks arriving during the interruption.
- Listen for `interrupted` to pause your producer and `started` to feed audio again. Calling `stop()` cancels automatic recovery.

- Enqueue binary PCM with `enqueue(Uint8Array | ArrayBuffer)`. Existing base64 calls still work.
- Use `flush()` to discard queued audio while keeping the session open, and `getStatus()` to read playback state and queue depth.
- Subscribe to start, drain, and error events. Android also reports underruns on supported devices.
- Pass an integer sample rate from 8,000 through 96,000 Hz to `start()`. Playback supports one channel.
- Pace producers to keep below the 64-chunk queue limit. A full queue rejects the incoming chunk and preserves queued audio.
- Exercise playback offline with the Expo tone demo and follow the new installation, buffering, and interruption guides.
- Add GitHub Actions checks for package tests, TypeScript declarations, documentation, and native playback tests and demo builds.
- Configure weekly Dependabot updates for npm packages and GitHub Actions.
- Document contributor checks and local playback verification.

## 0.1.3 (2025-08-08)

- Fix the iOS build by updating the native bridge and specifying the Swift version in the podspec.

## 0.1.2 (2025-08-08)

- Build the Android library with Java 17.

## 0.1.1 (2025-08-08)

- Fix Android build configuration.

## 0.1.0 (2025-08-07)

- Add streaming playback for base64-encoded mono PCM16 on Android and iOS.
