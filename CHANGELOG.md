# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

*Note: This version has been significantly re-worked and forked from the original [`react-native-pcm-player-lite`](https://www.npmjs.com/package/react-native-pcm-player-lite) package (Source repo: [anasyd/react-native-pcm-player-lite](https://github.com/anasyd/react-native-pcm-player-lite)).*
*Forked & Maintained by **David Mizrahi**.*
*Current repository: [david-opsguru/react-native-pcm-player-lite](https://github.com/david-opsguru/react-native-pcm-player-lite)*

## [1.0.0] - 2026-03-05

### Added
- **Barge-in Support:** Added the `interrupt()` method across Android, iOS, and JavaScript to allow instant clearing of the playback queue without tearing down native resources, preserving hardware Acoustic Echo Cancellation (AEC) states.
- **Native Configuration from JS:** The `start()` method now accepts a `StartOptions` configuration object in addition to just a sample rate number.
- **Android Configurations:**
  - `streamType`: Configure the `AudioManager` legacy stream type.
  - `channelConfig`: Configure the `AudioFormat` channel mask.
  - `audioFormat`: Configure the `AudioFormat` encoding.
  - `bufferSizeInBytes`: Explicitly set the internal `AudioTrack` buffer size.
  - `mode`: Set the `AudioTrack` mode.
  - `audioAttributesUsage`: Configure `AudioAttributes` usage (defaults to `USAGE_VOICE_COMMUNICATION` for AEC).
  - `audioAttributesContentType`: Configure `AudioAttributes` content type.
  - `audioSessionId`: Set the `AudioManager` session ID.
  - `pollTimeoutMs`: Configure the daemon thread polling interval for the audio chunk queue.
- **iOS Configurations:**
  - `iosCategory`: Set the `AVAudioSession` category (e.g., `'playAndRecord'`, `'playback'`).
  - `iosCategoryOptions`: Configure `AVAudioSession` category options (e.g., `duckOthers`, `mixWithOthers`).
- **Enhanced Android Implementation:** Re-wrote the internal Android `PcmPlayerModule.kt` implementation to utilize modern `AudioAttributes` for guaranteed AEC support and implemented a safer, non-blocking polling mechanism for the audio daemon thread.
- **TypeScript Support:** Added extensive JSDoc strings and comprehensive TypeScript definitions (`index.d.ts`) for all incoming options and parameters.
- **Documentation:** Added a comprehensive `README.md` containing installation instructions, configuration references, and usage examples.

### Changed
- The default export format in `index.js` was updated to include the new `interrupt()` method.
- Upgraded the internal Android `AudioTrack` initialization to prefer `AudioAttributes` builders rather than the legacy stream constructors.
