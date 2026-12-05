const assert = require('node:assert/strict');
const { test } = require('node:test');
const { createPlayback } = require('../playback');
const { createToneChunks } = require('../tone');

function recordPlayer() {
  const calls = [];
  const busy = [];
  const player = {
    start: async (rate) => calls.push(['start', rate]),
    enqueue: (bytes) => calls.push(bytes),
    stop: async () => calls.push('stop'),
    flush: async () => calls.push('flush'),
  };
  const controller = createPlayback(player, (value) => busy.push(value));
  return { calls, busy, player, controller };
}

test('controls enqueue the fixture, discard the queue, stop and replay in order', async () => {
  const { controller, calls, busy } = recordPlayer();
  await controller.run('Start');
  await controller.run('Flush');
  await controller.run('Stop');
  await controller.run('Restart');
  assert.deepEqual(calls, [
    ['start', 24000], ...createToneChunks(),
    'flush', 'stop', 'stop', ['start', 24000], ...createToneChunks(),
  ]);
  assert.deepEqual(busy, [true, false, true, false, true, false, true, false]);
});

test('commands cannot overlap and disposal stops playback without queuing late audio', async () => {
  const { controller, player, calls, busy } = recordPlayer();
  const started = Promise.withResolvers();
  player.start = () => started.promise;
  const starting = controller.run('Start');
  await controller.run('Flush');
  const disposing = controller.dispose();
  started.resolve();
  await Promise.all([starting, disposing]);
  await controller.run('Restart');
  assert.deepEqual(calls, ['stop']);
  assert.deepEqual(busy, [true]);
});

test('a failed start surfaces its error and never enqueues audio', async () => {
  const { controller, player, calls, busy } = recordPlayer();
  player.start = async () => { throw new Error('Start failed'); };
  await assert.rejects(controller.run('Start'), /Start failed/);
  assert.deepEqual(calls, []);
  assert.deepEqual(busy, [true, false]);
  await controller.run('Stop');
  assert.deepEqual(calls, ['stop']);
});
