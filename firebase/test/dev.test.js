// Dev script test (ELE-88). Needs no emulator: ports and the child process are fakes.
'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const { EventEmitter } = require('node:events');
const { busyPorts, waitForPorts, emulatorEnv, run, PORTS, DATA_DIR, KILL_AFTER_MS } = require('../scripts/dev');

function fakeChild() {
  const c = new EventEmitter();
  c.signals = [];
  c.kill = (sig) => {
    c.signals.push(sig);
    if (sig === 'SIGTERM' || sig === 'SIGINT') setImmediate(() => c.emit('exit', 0, null));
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

  // ELE-124: emulator data survives a restart.
  describe('persistent emulator data', () => {
    const path = require('node:path');
    const meta = path.join(DATA_DIR, 'firebase-export-metadata.json');

    // Ports are closed until the fake child is spawned, then they answer.
    const start = ({ exists = [], fresh = false } = {}) => {
      const calls = [];
      const removed = [];
      const child = fakeChild();
      let up = false;
      const done = run({
        ...quiet,
        isOpen: async () => up,
        spawnFn: (cmd, args, opts) => (calls.push({ cmd, args, opts }), (up = true), child),
        seedFn: async () => ({ created: 0, existing: 0 }),
        existsFn: (p) => exists.includes(p),
        rmFn: (p) => removed.push(p),
        fresh,
        waitOptions: { intervalMs: 5 },
      });
      return { calls, removed, child, done };
    };
    const settle = () => new Promise((r) => setTimeout(r, 40));
    const finish = async (r) => (r.child.emit('exit', 0, null), r.done);

    it('exports on exit and does not import when no saved data exists', async () => {
      const r = start();
      await settle();
      const { args } = r.calls[0];
      assert.deepStrictEqual(args.slice(args.indexOf('--export-on-exit')), ['--export-on-exit', DATA_DIR]);
      assert.ok(!args.includes('--import'));
      assert.ok(args.includes('--only') && args.includes('demo-zmen'));
      await finish(r);
    });

    it('imports the saved data when its export metadata exists', async () => {
      const r = start({ exists: [meta] });
      await settle();
      const { args } = r.calls[0];
      assert.strictEqual(args[args.indexOf('--import') + 1], DATA_DIR);
      assert.strictEqual(args[args.indexOf('--export-on-exit') + 1], DATA_DIR);
      assert.deepStrictEqual(r.removed, []);
      await finish(r);
    });

    it('--fresh deletes the saved data first and imports nothing', async () => {
      const r = start({ exists: [meta, DATA_DIR], fresh: true });
      await settle();
      const { args } = r.calls[0];
      assert.deepStrictEqual(r.removed, [DATA_DIR]);
      assert.ok(!args.includes('--import'));
      assert.strictEqual(args[args.indexOf('--export-on-exit') + 1], DATA_DIR);
      await finish(r);
    });

    it('gives the child time to export and forwards Ctrl+C as SIGINT, once', async () => {
      assert.ok(KILL_AFTER_MS >= 30000, 'SIGKILL must not cut the export short');
      const r = start();
      await settle();
      assert.strictEqual(r.calls[0].opts.detached, true, 'own process group, so only dev.js forwards the signal');
      process.emit('SIGINT');
      process.emit('SIGINT');
      assert.strictEqual(await r.done, 0);
      assert.deepStrictEqual(r.child.signals, ['SIGINT']);
    });
  });
});
