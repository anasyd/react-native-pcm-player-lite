# Play PCM from a WebSocket

Use one text message per base64 PCM chunk. This example assumes the server sends 24,000 Hz mono PCM and sends the first chunk after receiving `ready`. The server must wait for that message before sending audio.

```ts
import PCM from 'react-native-pcm-player-lite';

export async function openPcmStream(url: string) {
  await PCM.start(24000);

  let socket: WebSocket;
  try {
    socket = new WebSocket(url);
  } catch (error) {
    await PCM.stop();
    throw error;
  }

  socket.onopen = () => socket.send('ready');

  socket.onmessage = ({data}) => {
    if (typeof data === 'string') {
      PCM.enqueueBase64(data);
    }
  };

  socket.onerror = error => console.error('PCM WebSocket error', error);

  return async function closePcmStream() {
    socket.onopen = null;
    socket.onmessage = null;
    socket.onerror = null;
    socket.close();
    await PCM.stop();
  };
}
```

Pass your server's `wss://` URL to `openPcmStream`. Call and await the returned cleanup function when the app leaves the player or the user cancels. If your server closes the connection after sending the final chunk, let queued audio finish before calling cleanup.

If the protocol also sends JSON control messages, parse and validate messages according to that protocol and pass only the audio field to the player. With the [unreleased API](../api.md#unreleased-api), you can set `socket.binaryType = 'arraybuffer'` and forward binary audio messages with `PCM.enqueue(data)` after checking that `data instanceof ArrayBuffer`.

If playback stutters when messages arrive in bursts, tune [buffering and pacing](../buffering.md).
