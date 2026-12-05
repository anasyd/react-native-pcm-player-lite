# react-native-pcm-player-lite

Play streaming signed 16-bit little-endian mono PCM in a React Native app. Provide raw samples at a fixed sample rate and send audio as it arrives.

## Quick start

1. Install the published package.

   ```sh
   npm install react-native-pcm-player-lite
   ```

2. Rebuild the native app. For iOS, run `pod install` in your app's `ios` directory first. For Expo, use a [development build](docs/content/expo.md).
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

### Binary audio in 0.2.0

After starting the player, forward each chunk of mono PCM16 bytes. When the user interrupts, stop forwarding the old stream before clearing its queued audio.

```ts
function onBinaryChunk(bytes: Uint8Array) {
  PCM.enqueue(bytes);
}

async function discardQueuedAudio() {
  await PCM.flush();
}
```

## Documentation

Read the [documentation overview](docs/content/index.md), [first-playback tutorial](docs/content/first-playback.md), or [API reference](docs/content/api.md).

To run the Docusaurus site locally with Node.js 20 or later:

```sh
cd docs
npm ci
npm start
```

Run `npm run build` from `docs/` to build the static site into `docs/build/`.

## Expo demo

The [PCM Player Demo](examples/pcm-player-demo/README.md) plays a generated tone offline and displays queue depth and playback events.

## License

MIT
