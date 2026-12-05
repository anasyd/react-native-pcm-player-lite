# Interrupt and replace an utterance

When a user cancels a response or starts speaking over it, stop the producer from sending stale audio and clear any audio waiting in the player. This example uses the [0.2.0 API](../api.md#playback-api). It assumes your app assigns a unique ID to each utterance and receives that ID alongside every audio chunk.

```ts
import PCM from 'react-native-pcm-player-lite';

export async function createUtterancePlayer() {
  await PCM.start({sampleRate: 24000, channels: 1});
  let activeUtterance: string | undefined;
  let pendingFlush = Promise.resolve();

  return {
    async selectUtterance(utteranceId?: string) {
      activeUtterance = undefined;
      const flush = pendingFlush.catch(() => {}).then(() => PCM.flush());
      pendingFlush = flush;
      await flush;

      // A newer selection can arrive while the native queue is clearing.
      if (pendingFlush === flush) {
        activeUtterance = utteranceId;
      }
    },
    enqueue(utteranceId: string, audioBase64: string) {
      if (utteranceId === activeUtterance) {
        PCM.enqueueBase64(audioBase64);
      }
    },
  };
}
```

1. Call `selectUtterance()` when the user interrupts. Send your protocol's cancellation message to the producer so it stops generating the old utterance.
2. Before requesting a replacement stream, await `selectUtterance(newUtteranceId)`. Route incoming audio through `enqueue`. Chunks from canceled utterances can still arrive in transit and are discarded.
3. When leaving the playback screen, stop accepting messages, await any pending selection, and call `await PCM.stop()`.

With version 0.1.3, gate incoming messages the same way and use `await PCM.stop()` to interrupt playback. Before requesting new chunks, start the player again with the replacement stream's sample rate.

## Phone calls and background playback

Choose how both platforms handle temporary interruptions when starting playback:

```ts
await PCM.start({sampleRate: 24000, interruptionPolicy: 'preserve'});
```

- `preserve` (default) keeps pending chunks in order and accepts new chunks up to the usual 64-chunk limit. Pause your producer on `interrupted` if every word matters. Android pauses its audio track in place. iOS reconstructs playback from the oldest unfinished chunk, so part of that chunk can repeat.
- `discard` clears pending audio and drops chunks arriving during the interruption. Use it for streams that need to stay live.

Playback emits `started` on recovery. Android resumes when transient audio focus returns. Permanent focus loss ends the session and requires an explicit start. iOS waits for the system’s resume hint. If it is withheld, explicitly start at the same sample rate and policy to resume. Call `flush()` to clear buffered speech or `stop()` to cancel recovery.

To keep playing when the user switches apps on iOS, enable the Audio background mode in the host app and keep the audio producer alive. For Expo development builds, include `"UIBackgroundModes": ["audio"]` in `expo.ios.infoPlist` and rebuild. On Android the host app must provide a media playback foreground service for sustained background playback. This package renders incoming PCM. A two-way voice agent also needs microphone capture, microphone permission, a compatible audio session and a connection that continues delivering audio in the background.
