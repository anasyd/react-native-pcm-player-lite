export interface PcmPlayerStartOptions {
  sampleRate?: number;
  channels?: 1;
  interruptionPolicy?: 'preserve' | 'discard';
}

export interface PcmPlayerStatus {
  state: 'interrupted' | 'stopped' | 'playing' | 'idle';
  queueDepth: number;
}

export interface PcmPlayerEvent {
  type: 'started' | 'interrupted' | 'drained' | 'underrun' | 'error';
  message?: string;
}

export interface PcmPlayerSubscription {
  remove(): void;
}

/** Start mono playback at an integer rate from 8000 to 96000 Hz. Defaults to 24000 Hz. */
export function start(config?: number | PcmPlayerStartOptions): Promise<void>;
/** Enqueue a base64-encoded 16-bit little-endian PCM chunk (mono). */
export function enqueueBase64(base64Chunk: string): void;
/** Enqueue raw PCM bytes or a base64-encoded PCM chunk. */
export function enqueue(chunk: string | Uint8Array | ArrayBuffer): void;
/** Stop playback and release audio resources. */
export function stop(): Promise<void>;
/** Discard queued audio. */
export function flush(): Promise<void>;
/** Read the native playback state and queue depth. */
export function getStatus(): Promise<PcmPlayerStatus>;
/** Subscribe to playback events. */
export function addListener(listener: (event: PcmPlayerEvent) => void): PcmPlayerSubscription;

declare const pcmPlayer: {
  start: typeof start;
  enqueueBase64: typeof enqueueBase64;
  enqueue: typeof enqueue;
  stop: typeof stop;
  flush: typeof flush;
  getStatus: typeof getStatus;
  addListener: typeof addListener;
};
export default pcmPlayer;
