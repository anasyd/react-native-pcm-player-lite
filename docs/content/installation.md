# Install PCM Player Lite

Install from your React Native app directory. If you use Expo, follow the [Expo development build guide](expo.md) for the native build step.

## Install the npm release

```bash
npm install react-native-pcm-player-lite@0.1.3
```

Version 0.1.3 exposes `start`, `enqueueBase64`, and `stop`. See the [released API](api.md#released-api-013).

## Install an unreleased checkout

To test the expanded API, use a checkout that contains the unreleased JavaScript and native changes. Pack that checkout from the repository root:

```bash
npm pack
```

Install the generated tarball from your app directory. If the checkout still declares version 0.1.3, the tarball has this name:

```bash
npm install /path/to/checkout/react-native-pcm-player-lite-0.1.3.tgz
```

Repack and reinstall after changing the checkout. The tarball's contents determine which API you have, even if its version matches the npm release.

## Rebuild the native app

On iOS, install pods from the app directory, then rebuild through your usual React Native build command or Xcode:

```bash
cd ios
pod install
```

On Android, rebuild through your usual React Native build command or Android Studio. Repeat the native build after switching between the npm release and a local tarball.

Continue with [first playback](first-playback.md).
