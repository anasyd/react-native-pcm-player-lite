import { NativeEventEmitter, NativeModules, Platform } from 'react-native';

const BASE64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
const DEFAULT_SAMPLE_RATE = 24000;

let emitter;

function getNativePlayer() {
  const player = NativeModules.PcmPlayer;
  if (!player) {
    throw new Error(
      "The package 'react-native-pcm-player-lite' doesn't seem to be linked. Make sure: \n\n" +
      (Platform.OS === 'ios' ? "- You have run 'pod install'\n" : '') +
      '- You rebuilt the app after installing the package\n' +
      '- For Expo, use a development build and rebuild after installation. Expo Go does not include this module.\n',
    );
  }
  return player;
}

function encodeBase64(bytes) {
  const chunks = [];
  let chunk = '';
  for (let offset = 0; offset < bytes.length; offset += 3) {
    const first = bytes[offset];
    const second = bytes[offset + 1] ?? 0;
    const third = bytes[offset + 2] ?? 0;

    chunk += BASE64[first >> 2];
    chunk += BASE64[((first & 3) << 4) | (second >> 4)];
    chunk += offset + 1 < bytes.length ? BASE64[((second & 15) << 2) | (third >> 6)] : '=';
    chunk += offset + 2 < bytes.length ? BASE64[third & 63] : '=';

    if (chunk.length === 8192) {
      chunks.push(chunk);
      chunk = '';
    }
  }
  chunks.push(chunk);
  return chunks.join('');
}

/** Start playback at a sample rate in Hz, or with mono playback options. */
export function start(config = DEFAULT_SAMPLE_RATE) {
  const player = getNativePlayer();
  let sampleRate = config;
  let interruptionPolicy = 'preserve';
  if (config !== null && typeof config === 'object') {
    const { sampleRate: rate = DEFAULT_SAMPLE_RATE, channels = 1 } = config;
    if (channels !== 1) {
      return Promise.reject(new RangeError('Only mono PCM is supported. Set channels to 1.'));
    }
    interruptionPolicy = config.interruptionPolicy === undefined ? 'preserve' : config.interruptionPolicy;
    if (!['preserve', 'discard'].includes(interruptionPolicy)) {
      return Promise.reject(new RangeError('interruptionPolicy must be preserve or discard.'));
    }
    sampleRate = rate;
  }
  if (!Number.isInteger(sampleRate) || sampleRate < 8000 || sampleRate > 96000) {
    return Promise.reject(new RangeError('sampleRate must be an integer from 8000 to 96000 Hz.'));
  }
  return player.start(sampleRate, interruptionPolicy);
}

/** Enqueue base64-encoded 16-bit little-endian PCM (mono). */
export function enqueueBase64(base64Chunk) {
  getNativePlayer().enqueueBase64(base64Chunk);
}

/** Enqueue the visible bytes of a PCM chunk or forward a base64 string. */
export function enqueue(chunk) {
  if (typeof chunk === 'string') {
    enqueueBase64(chunk);
    return;
  }
  const bytes = chunk instanceof ArrayBuffer ? new Uint8Array(chunk) : chunk;
  if (!(bytes instanceof Uint8Array)) {
    throw new TypeError('Expected a base64 string, Uint8Array, or ArrayBuffer.');
  }
  enqueueBase64(encodeBase64(bytes));
}

/** Stop playback and release audio resources. */
export function stop() {
  return getNativePlayer().stop();
}

/** Discard queued audio. */
export function flush() {
  return getNativePlayer().flush();
}

/** Read the native playback state and queue depth. */
export function getStatus() {
  return getNativePlayer().getStatus();
}

/** Subscribe to playback events. Call remove() on the returned subscription. */
export function addListener(listener) {
  const player = getNativePlayer();
  emitter ??= new NativeEventEmitter(player);
  return emitter.addListener('PcmPlayerEvent', listener);
}

export default { start, enqueueBase64, enqueue, stop, flush, getStatus, addListener };
