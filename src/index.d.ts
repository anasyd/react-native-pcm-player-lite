declare module 'react-native-pcm-player-lite' {
  export interface StartOptions {
    sampleRate?: number;
    /** Android only: AudioManager stream type, e.g. AudioManager.STREAM_MUSIC */
    streamType?: number;
    /** Android only: AudioFormat channel mask, e.g. AudioFormat.CHANNEL_OUT_MONO */
    channelConfig?: number;
    /** Android only: AudioFormat encoding, e.g. AudioFormat.ENCODING_PCM_16BIT */
    audioFormat?: number;
    /** Android only: Buffer size in bytes. Defaults to AudioTrack.getMinBufferSize() * 2 */
    bufferSizeInBytes?: number;
    /** Android only: AudioTrack mode, e.g. AudioTrack.MODE_STREAM */
    mode?: number;
    /** Android only: AudioAttributes usage, e.g. AudioAttributes.USAGE_VOICE_COMMUNICATION. Defaults to USAGE_VOICE_COMMUNICATION */
    audioAttributesUsage?: number;
    /** Android only: AudioAttributes content type, e.g. AudioAttributes.CONTENT_TYPE_SPEECH. Defaults to CONTENT_TYPE_SPEECH */
    audioAttributesContentType?: number;
    /** Android only: AudioManager session ID, e.g. AudioManager.AUDIO_SESSION_ID_GENERATE. Defaults to AUDIO_SESSION_ID_GENERATE */
    audioSessionId?: number;
    /** Android only: Queue polling timeout in milliseconds. Defaults to 50ms */
    pollTimeoutMs?: number;
    /** iOS only: AVAudioSession category. Defaults to 'playback' */
    iosCategory?: 'playback' | 'playAndRecord' | 'record' | 'ambient' | 'soloAmbient' | 'multiRoute';
    /** iOS only: AVAudioSession category options (bitwise UInt). Defaults to 2 (duckOthers) */
    iosCategoryOptions?: number;
  }

  /** Start the native PCM player. */
  export function start(options?: StartOptions | number): Promise<void>;
  /** Enqueue a base64-encoded 16-bit LE PCM chunk (mono). */
  export function enqueueBase64(base64Chunk: string): void;
  /** Interrupt playback and flush the queue without releasing the audio track. */
  export function interrupt(): Promise<void>;

  /** Stop and release resources. */
  export function stop(): Promise<void>;
  const _default: { start: typeof start; enqueueBase64: typeof enqueueBase64; interrupt: typeof interrupt; stop: typeof stop };
  export default _default;
}
