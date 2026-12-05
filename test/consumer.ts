import player, {
  addListener,
  enqueue,
  enqueueBase64,
  flush,
  getStatus,
  start,
  stop,
  type PcmPlayerEvent,
  type PcmPlayerStartOptions,
  type PcmPlayerStatus,
  type PcmPlayerSubscription,
} from 'react-native-pcm-player-lite';

async function consume() {
  const options: PcmPlayerStartOptions = { sampleRate: 16000, channels: 1 };
  const starts: Promise<void>[] = [start(), start(24000), start(options), player.start({})];
  await Promise.all(starts);

  const encoded: void = enqueueBase64('AA==');
  player.enqueueBase64('AA==');
  enqueue('AA==');
  enqueue(new Uint8Array([0, 0]));
  player.enqueue(new ArrayBuffer(2));

  const status: PcmPlayerStatus = await getStatus();
  const state: 'interrupted' | 'stopped' | 'playing' | 'idle' = (await player.getStatus()).state;
  const depth: number = status.queueDepth;
  const listener = (event: PcmPlayerEvent) => {
    const type: 'started' | 'drained' | 'interrupted' | 'underrun' | 'error' = event.type;
    const message: string | undefined = event.message;
    return { type, message };
  };
  const subscription: PcmPlayerSubscription = addListener(listener);
  subscription.remove();
  player.addListener(listener).remove();
  await Promise.all<void>([flush(), stop(), player.flush(), player.stop()]);

  // @ts-expect-error The player only accepts mono.
  start({ channels: 2 });
  // @ts-expect-error Sample rates are numbers.
  player.start({ sampleRate: '24000' });
  // @ts-expect-error PCM must be base64 or bytes.
  enqueue([0, 0]);
  // @ts-expect-error Other typed arrays are outside the contract.
  player.enqueue(new Int16Array(2));
  // @ts-expect-error Base64 input must be a string.
  enqueueBase64(new Uint8Array(2));
  // @ts-expect-error The listener receives a playback event.
  addListener((event: number) => event);
  // @ts-expect-error The bridge has no paused state.
  const paused: PcmPlayerStatus = { state: 'paused', queueDepth: 0 };
  // @ts-expect-error The bridge has no stopped event.
  const stopped: PcmPlayerEvent = { type: 'stopped' };

  return { encoded, state, depth };
}
