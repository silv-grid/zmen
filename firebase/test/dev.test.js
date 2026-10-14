// Dev script test (ELE-88). Needs no emulator: ports and the child process are fakes.
'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const { EventEmitter } = require('node:events');
const { busyPorts, waitForPorts, emulatorEnv, run, PORTS } = require('../scripts/dev');

function fakeChild() {
  const c = new EventEmitter();
  c.signals = [];
  c.kill = (sig) => {
    c.signals.push(sig);
    if (sig === 'SIGTERM') setImmediate(() => c.emit('exit', 0, null));
  };
  return c;
}

const quiet = { log: () => {}, err: () => {} };

describe('dev script', () => {
  it('busyPorts returns only the ports that answer', async () => {
    const busy = await busyPorts([1, 2, 3], async (p) => p === 2);
    assert.deepStrictEqual(busy, [2]);
  });

  it('refuses to start and never seeds when a port is in use', async () => {
    let spawned = false;
    let seeded = false;
    const errors = [];
    const code = await run({
      isOpen: async (p) => p === PORTS.firestore,
      spawnFn: () => ((spawned = true), fakeChild()),
      seedFn: async () => ((seeded = true), { created: 0, existing: 0 }),
      log: () => {},
      err: (m) => errors.push(m),
    });
    assert.strictEqual(code, 1);
    assert.strictEqual(spawned, false);
    assert.strictEqual(seeded, false);
    assert.match(errors.join('\n'), /8080/);
  });

  it('seeds once the emulator ports answer and exits with the child code', async () => {
    const child = fakeChild();
    let up = false;
    let seeded = 0;
    const done = run({
      ...quiet,
      isOpen: async () => up,
      spawnFn: () => child,
      seedFn: async () => (seeded++, { created: 13, existing: 0 }),
      waitOptions: { intervalMs: 5 },
    });
    await new Promise((r) => setTimeout(r, 20));
    assert.strictEqual(seeded, 0);
    up = true;
    await new Promise((r) => setTimeout(r, 30));
    assert.strictEqual(seeded, 1);
    child.emit('exit', 3, null);
    assert.strictEqual(await done, 3);
  });

  it('stops the child and fails when seeding fails', async () => {
    const child = fakeChild();
    let up = false;
    const done = run({
      ...quiet,
      isOpen: async () => up,
      spawnFn: () => ((up = false), child),
      seedFn: async () => {
        throw new Error('boom');
      },
      waitOptions: { intervalMs: 5 },
    });
    await new Promise((r) => setTimeout(r, 10));
    up = true;
    assert.strictEqual(await done, 1);
    assert.deepStrictEqual(child.signals, ['SIGTERM']);
  });

  it('fails when the emulator exits before it is ready', async () => {
    const child = fakeChild();
    let seeded = false;
    const done = run({
      ...quiet,
      isOpen: async () => false,
      spawnFn: () => child,
      seedFn: async () => ((seeded = true), {}),
      waitOptions: { intervalMs: 5 },
    });
    await new Promise((r) => setTimeout(r, 10));
    child.emit('exit', 1, null);
    assert.strictEqual(await done, 1);
    assert.strictEqual(seeded, false);
  });

  it('waitForPorts times out', async () => {
    await assert.rejects(
      waitForPorts([1], { isOpen: async () => false, timeoutMs: 20, intervalMs: 5 }),
      /not ready/,
    );
  });

  it('emulatorEnv caps the heap and keeps existing options', () => {
    assert.strictEqual(emulatorEnv({}).JAVA_TOOL_OPTIONS, '-Xmx512m');
    assert.strictEqual(emulatorEnv({ JAVA_TOOL_OPTIONS: '-Dx=1' }).JAVA_TOOL_OPTIONS, '-Dx=1 -Xmx512m');
  });
});
