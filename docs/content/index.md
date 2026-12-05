---
slug: /
sidebar_label: Overview
---

# PCM Player Lite

Play a stream of signed 16-bit little-endian PCM in a React Native app. Each chunk contains raw mono samples at the sample rate you pass to the player. If your source delivers WAV, MP3, or Opus, decode it to raw PCM before sending it to the player.

1. [Install the package](installation.md) and rebuild the native app.
2. [Play a test tone](first-playback.md) to check playback without a server.
3. [Connect a WebSocket stream](recipes/websocket.md) when your server can send PCM chunks.

The npm release is **0.1.3**. The [API reference](api.md) labels the expanded API as **unreleased**. If you use Expo, follow the [development build guide](expo.md).
