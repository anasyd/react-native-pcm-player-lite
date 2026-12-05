const { SAMPLE_RATE, createToneChunks } = require('./tone');

function createPlayback(player, onBusyChange) {
  let pending;
  let disposed = false;
  let needsStop = false;

  async function stop() {
    await player.stop();
    needsStop = false;
  }

  async function playTone() {
    if (disposed) return;
    needsStop = true;
    await player.start(SAMPLE_RATE);

    for (const chunk of createToneChunks()) {
      if (disposed) break;
      await player.enqueue(chunk);
    }
  }

  const commands = {
    Start: playTone,
    Flush: () => player.flush(),
    Stop: stop,
    Restart: async () => {
      await stop();
      await playTone();
    },
  };

  return {
    async run(command) {
      if (disposed || pending) return;
      pending = Promise.resolve().then(commands[command]);
      onBusyChange(true);

      try {
        await pending;
      } finally {
        pending = undefined;
        if (!disposed) onBusyChange(false);
      }
    },

    async dispose() {
      disposed = true;
      try {
        await pending;
      } catch {
        // The caller of run() owns the command error.
      }
      if (needsStop) await stop();
    },
  };
}

module.exports = { createPlayback };
