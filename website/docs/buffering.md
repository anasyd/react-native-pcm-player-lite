# Buffer and pace PCM chunks

Start with 20–40 ms of audio per chunk and adjust using playback on your target devices. Short chunks arrive more often and can expose gaps in delivery. Long chunks can increase the time audio spends waiting to play.

For signed 16-bit mono PCM, each sample occupies two bytes. At 24,000 Hz:

| Chunk duration | Samples | Raw bytes |
| --- | ---: | ---: |
| 10 ms | 240 | 480 |
| 20 ms | 480 | 960 |
| 40 ms | 960 | 1,920 |
| 60 ms | 1,440 | 2,880 |

Count decoded PCM bytes when computing duration. Base64 increases the amount of data sent over the wire.

## Handle uneven delivery

If arrival gaps cause stutter, collect a small amount of audio in your app before enqueuing it. For example, collect two 40 ms chunks, then forward them and continue feeding the player as new chunks arrive. Tune this initial buffer against the extra delay it introduces. If your producer generates audio faster than real time, pace delivery or implement flow control so the queue has room for new audio.

## Read the unreleased queue and events

The [unreleased API](api.md#unreleased-api) caps the player queue at 64 chunks. When the queue is full, the incoming chunk is rejected and queued audio stays in order. At 40 ms per chunk, 64 chunks represent 2.56 seconds of queued audio, which can be too much latency for an interactive app.

Use `getStatus().then(status => status.queueDepth)` to sample how many chunks are pending, including audio in flight. A status snapshot can change before the next enqueue, so leave headroom when pacing. On supported Android devices, use `underrun` to investigate gaps during active playback and `drained` to observe that queued audio ran out. The server must signal the end of an utterance separately when a temporary delivery gap is possible.

Version 0.1.3 offers no public status, flush, or event methods. Pace delivery at the producer or in your app.
