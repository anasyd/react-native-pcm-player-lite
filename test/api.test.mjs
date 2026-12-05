import assert from 'node:assert/strict';
import { createRequire, registerHooks } from 'node:module';
import { test } from 'node:test';
import { pathToFileURL } from 'node:url';

const NativeModules = {};
const Platform = { OS: 'ios' };
const emitterModules = [];
const subscriptions = new Set();

class NativeEventEmitter {
  constructor(module) {
    emitterModules.push(module);
  }

  addListener(eventName, listener) {
    const subscription = {
      eventName,
      listener,
      remove() {
        subscriptions.delete(subscription);
      },
    };
    subscriptions.add(subscription);
    return subscription;
  }
}

globalThis.pcmReactNativeMock = { NativeModules, Platform, NativeEventEmitter };
const mockUrl = 'data:text/javascript,' + encodeURIComponent(
  'export const { NativeModules, Platform, NativeEventEmitter } = globalThis.pcmReactNativeMock;',
);
registerHooks({
  resolve(specifier, context, nextResolve) {
    if (specifier === 'react-native') {
      return { url: mockUrl, shortCircuit: true };
    }
    return nextResolve(specifier, context);
  },
});

const entry = pathToFileURL(createRequire(import.meta.url).resolve('..'));
const api = await import(entry.href);
const names = ['start', 'enqueueBase64', 'enqueue', 'stop', 'flush', 'getStatus', 'addListener'];

test('package entry exports the same API by name and by default', () => {
  assert.deepEqual(Object.keys(api.default).sort(), [...names].sort());
  for (const name of names) {
    assert.equal(api.default[name], api[name]);
  }
});

test('unlinked package gives actionable errors on iOS and Android', () => {
  for (const platform of ['ios', 'android']) {
    Platform.OS = platform;
    for (const name of names) {
      assert.throws(() => api[name](''), error => {
        assert.match(error.message, /doesn't seem to be linked/);
        assert.match(error.message, /rebuilt the app/);
        assert.equal(error.message.includes('pod install'), platform === 'ios');
        return true;
      });
    }
  }
});

test('start accepts the existing numeric overload and mono options', async t => {
  const start = t.mock.fn(async () => {});
  NativeModules.PcmPlayer = { start };
  const cases = [
    [[], 24000],
    [[undefined], 24000],
    [[8000], 8000],
    [[96000], 96000],
    [[{}], 24000],
    [[{ channels: 1 }], 24000],
    [[{ sampleRate: 16000 }], 16000],
    [[{ sampleRate: 48000, channels: 1 }], 48000],
  ];
  for (const [args] of cases) {
    assert.equal(await api.start(...args), undefined);
  }
  assert.deepEqual(start.mock.calls.map(call => call.arguments), cases.map(([, rate]) => [rate, 'preserve']));
});

test('start rejects invalid rates and channel counts before bridging', async t => {
  const start = t.mock.fn();
  NativeModules.PcmPlayer = { start };
  for (const rate of [7999, 96001, 24000.5, NaN, Infinity, '24000', null]) {
    await assert.rejects(api.start(rate), { name: 'RangeError', message: /sampleRate/ });
  }
  await assert.rejects(api.start({ sampleRate: 0 }), /sampleRate/);
  await assert.rejects(api.start({ channels: 2 }), /channels/);
  await assert.rejects(api.start({ interruptionPolicy: null }), /interruptionPolicy/);
  assert.equal(start.mock.callCount(), 0);
  await api.start({ interruptionPolicy: 'discard' });
  assert.deepEqual(start.mock.calls[0].arguments, [24000, 'discard']);
});

test('native promise operations preserve results and failures', async t => {
  for (const [name, args] of [['start', [24000]], ['stop', []], ['flush', []], ['getStatus', []]]) {
    const result = name === 'getStatus' ? { state: 'idle', queueDepth: 0 } : undefined;
    const promise = Promise.resolve(result);
    const native = t.mock.fn(() => promise);
    NativeModules.PcmPlayer = { [name]: native };
    assert.equal(api[name](), promise);
    assert.equal(await promise, result);
    assert.deepEqual(native.mock.calls[0].arguments, name === 'start' ? [...args, 'preserve'] : args);
    const error = new Error('native failure');
    native.mock.mockImplementation(() => Promise.reject(error));
    await assert.rejects(api[name](), error);
  }
});

test('enqueue forwards base64 untouched for native validation', t => {
  const enqueueBase64 = t.mock.fn();
  NativeModules.PcmPlayer = { enqueueBase64 };
  for (const chunk of ['AA==', '', 'invalid base64', ' AQI=\n']) {
    assert.equal(api.enqueueBase64(chunk), undefined);
    assert.equal(api.enqueue(chunk), undefined);
  }
  assert.deepEqual(enqueueBase64.mock.calls.map(call => call.arguments[0]), [
    'AA==', 'AA==', '', '', 'invalid base64', 'invalid base64', ' AQI=\n', ' AQI=\n',
  ]);
});

test('enqueue encodes only the supplied bytes, including all padding lengths', t => {
  const enqueueBase64 = t.mock.fn();
  NativeModules.PcmPlayer = { enqueueBase64 };
  const bytes = Uint8Array.from({ length: 7000 }, (_, index) => index % 256);
  for (const chunk of [
    bytes.subarray(9, 9),
    bytes.subarray(253, 254),
    bytes.subarray(253, 255),
    bytes.subarray(253, 256),
    bytes.buffer,
    new ArrayBuffer(0),
  ]) {
    assert.equal(api.enqueue(chunk), undefined);
    assert.deepEqual(enqueueBase64.mock.calls.at(-1).arguments, [Buffer.from(chunk).toString('base64')]);
  }
  for (const value of [null, 5, [1, 2], new Uint16Array(2), new DataView(bytes.buffer)]) {
    assert.throws(() => api.enqueue(value), TypeError);
  }
  assert.equal(enqueueBase64.mock.callCount(), 6);
});

test('subscriptions reuse the native emitter, deliver all event types, and can be removed', t => {
  const player = {};
  NativeModules.PcmPlayer = player;
  const listener = t.mock.fn();
  const secondListener = t.mock.fn();
  const first = api.addListener(listener);
  const second = api.addListener(secondListener);
  assert.deepEqual(emitterModules, [player]);
  const events = [
    { type: 'started' },
    { type: 'drained' },
    { type: 'underrun' },
    { type: 'error', message: 'invalid PCM' },
    { type: 'error', message: 'queue overflow' },
  ];
  const emit = (eventName, event) => {
    for (const subscription of subscriptions) {
      if (subscription.eventName === eventName) subscription.listener(event);
    }
  };
  emit('other', {});
  for (const event of events) emit('PcmPlayerEvent', event);
  assert.deepEqual(listener.mock.calls.map(call => call.arguments[0]), events);
  assert.deepEqual(secondListener.mock.calls.map(call => call.arguments[0]), events);
  first.remove();
  emit('PcmPlayerEvent', events[0]);
  assert.equal(listener.mock.callCount(), events.length);
  assert.equal(secondListener.mock.callCount(), events.length + 1);
  second.remove();
  assert.equal(subscriptions.size, 0);
});
