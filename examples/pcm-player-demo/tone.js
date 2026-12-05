const SAMPLE_RATE = 24000;
const CHUNK_MS = 40;

// 800 ms at 440 Hz, with a short fade to avoid clicks at the boundaries.
function createToneChunks() {
  const framesPerChunk = SAMPLE_RATE * CHUNK_MS / 1000;
  const totalFrames = SAMPLE_RATE * 0.8;
  const fadeFrames = SAMPLE_RATE * 0.005;
  const chunks = [];

  for (let offset = 0; offset < totalFrames; offset += framesPerChunk) {
    const bytes = new Uint8Array(framesPerChunk * 2);
    const view = new DataView(bytes.buffer);

    for (let frame = 0; frame < framesPerChunk; frame += 1) {
      const index = offset + frame;
      const envelope = Math.min(index, totalFrames - 1 - index, fadeFrames) / fadeFrames;
      const sample = Math.sin(2 * Math.PI * 440 * index / SAMPLE_RATE);
      view.setInt16(frame * 2, Math.round(sample * envelope * 0.25 * 32767), true);
    }

    chunks.push(bytes);
  }

  return chunks;
}

module.exports = { SAMPLE_RATE, createToneChunks };
