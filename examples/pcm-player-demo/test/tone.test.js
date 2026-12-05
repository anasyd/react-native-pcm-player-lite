const assert = require('node:assert/strict');
const { test } = require('node:test');
const { SAMPLE_RATE, createToneChunks } = require('../tone');

test('tone uses 40 ms chunks of 24 kHz mono signed little-endian PCM16', () => {
  const chunks = createToneChunks();
  assert.equal(SAMPLE_RATE, 24000);
  assert.equal(chunks.length, 20);
  for (const chunk of chunks) {
    assert.ok(chunk instanceof Uint8Array);
    assert.equal(chunk.length, 1920);
  }

  const pcm = Buffer.concat(chunks);
  assert.equal(pcm.readInt16LE(0), 0);
  assert.equal(pcm.readInt16LE(pcm.length - 2), 0);
  assert.equal(pcm.readInt16LE(150 * 2), -8192);
  assert.equal(pcm.readInt16LE(450 * 2), 8192);
  assert.deepEqual(pcm, Buffer.concat(createToneChunks()));
});

test('the waveform has 352 cycles over 800 ms and stays within quarter scale', () => {
  const pcm = Buffer.concat(createToneChunks());
  let risingCrossings = 0;
  let previous = 0;

  for (let offset = 0; offset < pcm.length; offset += 2) {
    const sample = pcm.readInt16LE(offset);
    assert.ok(Math.abs(sample) <= 8192);
    if (previous <= 0 && sample > 0) risingCrossings += 1;
    previous = sample;
  }

  assert.equal(risingCrossings, 352);
});
