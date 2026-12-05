# Interrupt and replace an utterance

When a user cancels a response or starts speaking over it, stop the producer from sending stale audio and clear any audio waiting in the player. This example uses the [unreleased API](../api.md#unreleased-api). It assumes your app assigns a unique ID to each utterance and receives that ID alongside every audio chunk.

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
