# Build an Expo development client

Use a development build to include the player's native code in your Expo app. Expo Go ships with a fixed set of native modules, so it cannot load this package. If you need help setting up local native tooling, see the [Expo development build guide](https://docs.expo.dev/develop/development-builds/introduction/).

1. From your Expo app directory, install the development client and the released player:

   ```bash
   npx expo install expo-dev-client
   npm install react-native-pcm-player-lite@0.1.3
   ```

   For unreleased features, [install a local tarball](installation.md#install-an-unreleased-checkout) in place of the npm release.

2. Build and run the app for your target platform:

   ```bash
   npx expo run:android
   ```

   On macOS with Xcode set up for local iOS builds, run:

   ```bash
   npx expo run:ios
   ```

   Expo generates native project files on the first local build if they are absent.

3. For later JavaScript-only sessions, start Metro and open the installed development build:

   ```bash
   npx expo start --dev-client
   ```

Rebuild the development client after changing the native package. Use the [test tone](first-playback.md) to check the rebuilt app.
