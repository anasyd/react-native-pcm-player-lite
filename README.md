# react-native-pcm-player-lite

Play streaming signed 16-bit little-endian mono PCM in a React Native app. Provide raw samples at a fixed sample rate and send audio as it arrives.

## Quick start

1. Install the published package.

   ```sh
   npm install react-native-pcm-player-lite@0.1.3
   ```

2. Rebuild the native app. For iOS, run `pod install` in your app's `ios` directory first. For Expo, use a [development build](website/docs/expo.md).
3. Start playback before forwarding audio chunks. Call `stopPlayback()` after playback finishes or when the user cancels.

   ```ts
   import PCM from 'react-native-pcm-player-lite';

   async function startPlayback() {
     await PCM.start(24000);
   }

   function onAudioChunk(chunkBase64: string) {
     PCM.enqueueBase64(chunkBase64);
   }

   async function stopPlayback() {
     await PCM.stop();
   }
   ```

## Documentation

Read the [documentation overview](website/docs/index.md), [first-playback tutorial](website/docs/first-playback.md), or [API reference](website/docs/api.md). The docs distinguish the npm release from the unreleased checkout.

To run the Docusaurus site locally with Node.js 20 or later:

```sh
cd website
npm ci
npm start
```

Run `npm run build` from `website/` to build the static site into `website/build/`.

## Expo demo

The [PCM Player Demo](examples/pcm-player-demo/README.md) plays a generated tone offline and displays queue depth and playback events.

## License

MIT
