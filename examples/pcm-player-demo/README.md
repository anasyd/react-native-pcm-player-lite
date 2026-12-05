# PCM Player Demo

This Expo development build plays a generated 440 Hz tone at 24 kHz. The fixture is 800 ms of mono signed PCM16 little-endian audio, sent as 40 ms `Uint8Array` chunks. Playback uses no audio files or streaming service.

## Run locally

Use Node.js 22 or newer and install Xcode with an iOS simulator and CocoaPods for iOS, or Android Studio with an emulator and JDK 17 for Android. The demo uses Expo SDK 54 with the legacy React Native architecture for the native player.

Use a checkout that includes the player API and its iOS or Android implementation for your target platform. The demo requires `enqueue`, `flush`, `getStatus`, and `addListener` in addition to `start` and `stop`. The app links the package at the repository root via `file:../..`. Install from this directory with npm's default symlink behavior.

```sh
cd examples/pcm-player-demo
npm ci
npm run ios       # iOS Simulator
# or
npm run android   # Android emulator or connected device
```

These commands generate the native projects, build the development client, and start Metro. Use the installed **PCM Player Demo** app. Expo Go does not contain this native module. For subsequent sessions with the development client already installed, run `npm start`. Rebuild the development client after changes to native code.

## Try the controls

| Control | Expected behavior |
| --- | --- |
| Start | Starts the player at 24 kHz and queues the tone. |
| Flush | Discards queued audio. Tap it while the tone plays to hear the tone cut short. |
| Stop | Stops playback and releases native audio resources. |
| Restart | Stops the current session, starts a fresh one, and queues the tone again. |

The app displays the native player state and queue depth, and shows the latest 20 events from the player. Queue depth is sampled four times per second and refreshed on player events, so very short transitions may pass between reads.

Run the fixture and playback control tests with `npm test`. The tests run in Node.js and use a fake player to verify the command sequence.
