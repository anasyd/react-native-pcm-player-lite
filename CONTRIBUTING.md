# Contributing

Use Node.js 24 and npm to match CI. From the repository root, run:

```sh
npm ci
npm test
npm run typecheck
npm pack --dry-run
```

The package tests stub the React Native bridge, so the root install only needs the development tools. The demo installs React Native for the native builds. Review the package contents when changing files that ship to npm.

## Build the documentation

```sh
cd docs
npm ci
npm run build
```

Run `npm start` from `docs/` to preview changes locally.

## Verify native playback

Follow the [demo setup](examples/pcm-player-demo/README.md) to build an Expo development client. Android requires Java 17 and the Android SDK. Use Xcode and CocoaPods on macOS 26 to match the iOS CI environment.

Run `sh tests/ios/run.sh` from the repository root to test iOS playback logic. After generating the Android demo project, run `./gradlew :react-native-pcm-player-lite:testDebugUnitTest` from `examples/pcm-player-demo/android/` to test Android playback logic.

On each platform, start the player, play the built-in tone through completion, then verify that stopping and restarting allows you to play it again. Exercise flush while audio is queued and confirm playback can resume with a fresh tone. CI compiles the Android debug app and iOS simulator app. Use a device to verify audible output and OS audio interruptions.

## Submit changes

Describe the behavior change and include the checks you ran. For a bug report, include the React Native version, platform and OS version, and a minimal reproduction. Add user-facing changes under **Unreleased** in [CHANGELOG.md](CHANGELOG.md).
