# Play your first PCM audio

Play a generated 440 Hz tone in your app to check the native installation and PCM format without a network connection. This tutorial works with npm version 0.1.3 and the unreleased checkout.

1. [Install the package and rebuild](installation.md).
2. Save this component as `App.tsx` in a test app, or render it from an existing screen.

   ```tsx
   import {useState} from 'react';
   import {Button, View} from 'react-native';
   import PCM from 'react-native-pcm-player-lite';

   const sampleRate = 24000;
   const alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

   function encodeBase64(bytes: Uint8Array): string {
     let encoded = '';
     for (let offset = 0; offset < bytes.length; offset += 3) {
       const first = bytes[offset];
       const second = bytes[offset + 1] ?? 0;
       const third = bytes[offset + 2] ?? 0;
       encoded += alphabet[first >> 2];
       encoded += alphabet[((first & 3) << 4) | (second >> 4)];
       encoded += offset + 1 < bytes.length
         ? alphabet[((second & 15) << 2) | (third >> 6)]
         : '=';
       encoded += offset + 2 < bytes.length ? alphabet[third & 63] : '=';
     }
     return encoded;
   }

   function makeToneChunk(firstSample: number): string {
     const bytes = new Uint8Array(960 * 2);
     const pcm = new DataView(bytes.buffer);
     for (let index = 0; index < 960; index++) {
       const time = (firstSample + index) / sampleRate;
       pcm.setInt16(index * 2, Math.round(4000 * Math.sin(2 * Math.PI * 440 * time)), true);
     }
     return encodeBase64(bytes);
   }

   export default function App() {
     const [busy, setBusy] = useState(false);
     const [started, setStarted] = useState(false);

     async function playTone() {
       setBusy(true);
       try {
         if (!started) {
           await PCM.start(sampleRate);
           setStarted(true);
         }
         // Ten 40 ms chunks make a 400 ms tone.
         for (let chunk = 0; chunk < 10; chunk++) {
           PCM.enqueueBase64(makeToneChunk(chunk * 960));
         }
       } catch (error) {
         console.error('PCM playback failed', error);
       } finally {
         setBusy(false);
       }
     }

     async function stopPlayback() {
       setBusy(true);
       try {
         await PCM.stop();
         setStarted(false);
       } catch (error) {
         console.error('PCM stop failed', error);
       } finally {
         setBusy(false);
       }
     }

     return (
       <View style={{flex: 1, justifyContent: 'center'}}>
         <Button title="Play test tone" onPress={playTone} disabled={busy} />
         <Button title="Stop" onPress={stopPlayback} disabled={busy || !started} />
       </View>
     );
   }
   ```

3. Open the rebuilt app and tap **Play test tone**. You should hear a short tone. Tap **Stop** to release the player after playback.

If you hear silence, see [troubleshooting](troubleshooting.md#the-player-starts-but-you-hear-silence). For a standalone offline demo, look for `examples/pcm-player-demo` in a checkout that includes the unreleased demo.
