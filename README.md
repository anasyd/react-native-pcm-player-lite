# React Native PCM Player Lite

A lightweight, high-performance React Native module for playing raw 16-bit PCM audio chunks (base64 encoded) across iOS and Android. 

Designed specifically for AI-generated voice streams, TTS applications, and realtime audio pipelines requiring extremely low latency and hardware Audio Echo Cancellation (AEC) support.

> **Note:** This `1.0.0+` library is a significant re-work and fork of the original [`react-native-pcm-player-lite`](https://www.npmjs.com/package/react-native-pcm-player-lite) package (Source repo: [anasyd/react-native-pcm-player-lite](https://github.com/anasyd/react-native-pcm-player-lite)). It expands upon the original foundation with complete runtime configuration and acoustic echo cancellation support.
> Forked & Maintained by **David Mizrahi**.
> Current repository: [david-opsguru/react-native-pcm-player-lite](https://github.com/david-opsguru/react-native-pcm-player-lite)

## Features

- **Cross-Platform:** Supports iOS (Swift, `AVAudioEngine`) and Android (Kotlin, `AudioTrack`).
- **Realtime Streaming:** Enqueue base64 chunks of PCM data seamlessly.
- **Barge-in Support:** Ability to instantly interrupt and flush the audio queue.
- **Hardware AEC:** Supports `USAGE_VOICE_COMMUNICATION` routing on Android and `.playAndRecord` sessions on iOS for world-class Acoustic Echo Cancellation.
- **Highly Configurable:** Pass custom native configurations directly from JavaScript to tweak sample rates, buffer sizes, categories, and more.

## Installation

### 1. Install the package
Inside your React Native project, add the library using your preferred package manager:

```bash
npm install react-native-pcm-player-lite
# or
yarn add react-native-pcm-player-lite
```

### 2. Link native dependencies

**For iOS:**
Navigate to your `ios` directory and install the required CocoaPods:

```bash
cd ios && pod install && cd ..
```

**For Android:**
The package will be autolinked. Rebuild your project to ensure the Kotlin module is compiled.

```bash
npx react-native run-android
```

## Usage

### Basic Example

```javascript
import React, { useEffect } from 'react';
import { View, Button } from 'react-native';
import PcmPlayer from 'react-native-pcm-player-lite';

export default function App() {
  
  useEffect(() => {
    // 1. Initialize the player with a sample rate
    PcmPlayer.start({ sampleRate: 24000 });
    
    return () => {
      // 4. Cleanup when the component unmounts
      PcmPlayer.stop();
    };
  }, []);

  const playChunk = () => {
    // 2. Obtain a base64 encoded 16-bit PCM chunk from your server/WebSocket
    const base64AudioChunk = "UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=";
    
    // 3. Enqueue it for instant playback
    PcmPlayer.enqueueBase64(base64AudioChunk);
  };

  const interruptAudio = () => {
    // Stop the current playback instantly and flush the queue
    PcmPlayer.interrupt();
  }

  return (
    <View style={{ flex: 1, justifyContent: 'center', alignItems: 'center' }}>
      <Button title="Play Chunk" onPress={playChunk} />
      <Button title="Interrupt Audio" onPress={interruptAudio} color="red" />
    </View>
  );
}
```

## API Reference

### `start(options: StartOptions | number): Promise<void>`
Initializes the audio track/engine and prepares it to receive PCM data.

If you pass a `number`, it will be treated as the `sampleRate`. However, you can pass an `options` object for complete native control.

#### `StartOptions` Object:

| Property | Type | Default | Description |
|---|---|---|---|
| `sampleRate` | `number` | `24000` | The sample rate of the incoming PCM chunks. |
| **Android Only** | | | |
| `streamType` | `number` | `AudioManager.STREAM_MUSIC` | Legacy stream type representation. |
| `channelConfig` | `number` | `AudioFormat.CHANNEL_OUT_MONO` | Number of channels. |
| `audioFormat` | `number` | `AudioFormat.ENCODING_PCM_16BIT` | Encoding format. |
| `bufferSizeInBytes` | `number` | `AudioTrack.getMinBufferSize() * 2` | Size of the AudioTrack buffer. |
| `mode` | `number` | `AudioTrack.MODE_STREAM` | `MODE_STREAM` for streaming chunks, or `MODE_STATIC`. |
| `audioAttributesUsage` | `number` | `USAGE_VOICE_COMMUNICATION` | Configure routing to enable hardware AEC. |
| `audioAttributesContentType` | `number` | `CONTENT_TYPE_SPEECH` | Content type representation. |
| `audioSessionId` | `number` | `AUDIO_SESSION_ID_GENERATE` | Specific audio session. |
| `pollTimeoutMs` | `number` | `50` | How long the internal queue polling thread waits (ms). |
| **iOS Only** | | | |
| `iosCategory` | `string` | `'playback'` | `AVAudioSession` category (`'playback'`, `'playAndRecord'`, etc). |
| `iosCategoryOptions` | `number` | `2` (`duckOthers`) | `AVAudioSession` category options as a bitwise integer. |

---

### `enqueueBase64(base64Chunk: string): void`
Feeds a base64 encoded string of 16-bit LE PCM data (mono) into the native playback queue. For the best low-latency performance, keep chunks between **10ms - 60ms** of audio.

---

### `interrupt(): Promise<void>`
Instantly halts playback, clears the unplayed audio buffers from the native queue, and prepares the player to receive *new* chunks immediately. 
*Does not release the audio session, meaning hardware hardware AEC contexts remain converged.*

---

### `stop(): Promise<void>`
Signals the player to stop, flushes the queue, destroys the daemon threads, and completely releases the `AudioTrack`/`AVAudioEngine` resources. Call this when you are entirely finished with the player.
