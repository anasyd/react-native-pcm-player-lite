# API reference

Both versions accept signed 16-bit little-endian mono PCM. Each chunk must contain whole samples, so its decoded byte length is divisible by two. Use the same sample rate for all chunks in a playback session.

```ts
import PCM from 'react-native-pcm-player-lite';
```

## Legacy API (0.1.3)

| Method | Returns | Behavior |
| --- | --- | --- |
| `start(sampleRate?: number)` | `Promise<void>` | Starts the player. Defaults to 24,000 Hz. Await before sending chunks. |
| `enqueueBase64(chunk: string)` | `void` | Sends a base64 string containing raw PCM bytes. |
| `stop()` | `Promise<void>` | Stops playback and releases resources. Use after the audio finishes, or to cut playback short. |

## Playback API

These methods require version 0.2.0. All sample rates are in Hz.

| Method | Returns | Behavior |
| --- | --- | --- |
| `start(options?: number \| {sampleRate?: number; channels?: 1; interruptionPolicy?: 'preserve' \| 'discard'})` | `Promise<void>` | Starts the player. Both `start(24000)` and `start({sampleRate: 24000, channels: 1})` select 24,000 Hz mono. Defaults to 24,000 Hz. Use an integer from 8,000 through 96,000 Hz. Only one channel is supported. |
| `enqueueBase64(chunk: string)` | `void` | Sends a base64 string containing raw PCM bytes. |
| `enqueue(chunk: string \| Uint8Array \| ArrayBuffer)` | `void` | Sends a base64 string or raw PCM bytes. |
| `flush()` | `Promise<void>` | Clears pending audio while keeping the player started. |
| `stop()` | `Promise<void>` | Stops playback and releases resources. |
| `getStatus()` | `Promise<PcmPlayerStatus>` | Reads the current state and queued chunk count. |
| `addListener(listener: (event: PcmPlayerEvent) => void)` | `PcmPlayerSubscription` with `remove()` | Receives player events until you remove the subscription. |

The queue holds up to 64 chunks and rejects the newest incoming chunk when full. See [buffering](buffering.md) for pacing.

### Status

```ts
type PcmPlayerStatus = {
  state: 'interrupted' | 'stopped' | 'idle' | 'playing';
  queueDepth: number;
};
```

`stopped` means the player is stopped, `idle` means it is started and waiting for audio, and `playing` means playback is active. `queueDepth` includes all pending chunks, including those submitted to the audio device and still playing.

### Events

```ts
type PcmPlayerEvent = {
  type: 'started' | 'interrupted' | 'drained' | 'underrun' | 'error';
  message?: string;
};
```

| Type | Meaning |
| --- | --- |
| `started` | The player started. |
| `drained` | The last pending chunk finished playing. |
| `interrupted` | Temporary audio focus or session interruption. The selected policy controls the queue. Listen for `started` before feeding new audio. |
| `underrun` | Android detected starvation through its native underrun counter, where available. iOS emits only `drained` when its queue empties. |
| `error` | The player reported an error. Read `message` when provided. |

```ts
const subscription = PCM.addListener(event => {
  if (event.type === 'error') {
    console.error(event.message ?? 'PCM playback error');
  }
});
// When playback monitoring ends:
subscription.remove();
```
