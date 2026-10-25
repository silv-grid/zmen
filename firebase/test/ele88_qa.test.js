// QA2 checks for ELE-88 (scripts/dev.js). Needs no emulator: ports, seed and the child are fakes.
'use strict';

const { describe, it } = require('node:test');
const assert = require('node:assert');
const { EventEmitter } = require('node:events');
const { busyPorts, waitForPorts, emulatorEnv, run, PORTS, DATA_DIR } = require('../scripts/dev');

function fakeChild({ exitOnTerm = true } = {}) {
  const c = new EventEmitter();
  c.signals = [];
  c.kill = (sig) => {
    c.signals.push(sig);
    if ((sig === 'SIGTERM' || sig === 'SIGINT') && exitOnTerm) setImmediate(() => c.emit('exit', null, 'SIGTERM'));
    if (sig === 'SIGKILL') setImmediate(() => c.emit('exit', null, 'SIGKILL'));
  };
  return c;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const quiet = { log: () => {}, err: () => {} };

describe('ELE-88 dev script (QA2)', () => {
  it('lists every busy port in the refusal message and does nothing else', async () => {
    const errors = [];
    let spawned = false;
    let seeded = false;
    const code = await run({
      isOpen: async (p) => p === PORTS.auth || p === PORTS.ui,
      spawnFn: () => ((spawned = true), fakeChild()),
      seedFn: async () => ((seeded = true), { created: 0, existing: 0 }),
      log: () => {},
      err: (m) => errors.push(m),
    });
    assert.strictEqual(code, 1);
    assert.strictEqual(spawned, false);
    assert.strictEqual(seeded, false);
    const msg = errors.join('\n');
    assert.match(msg, /9099/);
    assert.match(msg, /4000/);
    assert.doesNotMatch(msg, /8080/);
  });

  it('checks the auth, firestore and UI ports', () => {
    assert.deepStrictEqual(
      Object.values(PORTS).sort((a, b) => a - b),
      [4000, 8080, 9099],
    );
  });

  it('spawns firebase for demo-zmen only, auth and firestore, with the heap cap', async () => {
    let call;
    const child = fakeChild();
    const done = run({
      ...quiet,
      isOpen: async () => false,
      existsFn: () => false,
      spawnFn: (cmd, args, opts) => ((call = { cmd, args, opts }), child),
      waitOptions: { intervalMs: 5 },
    });
    await sleep(15);
    child.emit('exit', 1, null);
    await done;
    assert.strictEqual(call.cmd, 'firebase');
    assert.deepStrictEqual(call.args, [
      'emulators:start', '--project', 'demo-zmen', '--only', 'auth,firestore', '--export-on-exit', DATA_DIR,
    ]);
    assert.match(call.opts.env.JAVA_TOOL_OPTIONS, /-Xmx512m/);
    assert.ok(!call.args.includes('zmen-fc15b'));
  });

  it('seeds only after BOTH ports answer', async () => {
    const child = fakeChild();
    const open = new Set();
    let seeded = 0;
    const done = run({
      ...quiet,
      isOpen: async (p) => open.has(p),
      spawnFn: () => child,
      seedFn: async () => (seeded++, { created: 1, existing: 0 }),
      waitOptions: { intervalMs: 5 },
    });
    await sleep(15);
    open.add(PORTS.auth);
    await sleep(30);
    assert.strictEqual(seeded, 0, 'auth only is not enough');
    open.add(PORTS.firestore);
    await sleep(30);
    assert.strictEqual(seeded, 1);
    child.emit('exit', 0, null);
    await done;
  });

  it('a seed failure terminates the child, reports the error and returns non-zero', async () => {
    const child = fakeChild();
    const errors = [];
    const started = { v: false };
    const code = await run({
      log: () => {},
      err: (m) => errors.push(m),
      isOpen: async () => started.v,
      spawnFn: () => ((started.v = true), child),
      seedFn: async () => {
        throw new Error('seed blew up');
      },
      waitOptions: { intervalMs: 5 },
    });
    assert.strictEqual(code, 1);
    assert.deepStrictEqual(child.signals, ['SIGTERM']);
    assert.match(errors.join('\n'), /seed blew up/);
  });

  it('a readiness timeout terminates the child and returns non-zero', async () => {
    const child = fakeChild();
    const errors = [];
    const code = await run({
      log: () => {},
      err: (m) => errors.push(m),
      isOpen: async () => false,
      spawnFn: () => child,
      waitOptions: { intervalMs: 5, timeoutMs: 40 },
    });
    assert.strictEqual(code, 1);
    assert.deepStrictEqual(child.signals, ['SIGTERM']);
    assert.match(errors.join('\n'), /not ready/);
  });

  it('forwards SIGINT to the child while running and exits with its code', async () => {
    const child = fakeChild();
    const before = process.listenerCount('SIGINT');
    const spawnedFlag2 = { v: false };
    const done = run({
      ...quiet,
      isOpen: async () => spawnedFlag2.v,
      spawnFn: () => ((spawnedFlag2.v = true), child),
      seedFn: async () => ({ created: 13, existing: 0 }),
      waitOptions: { intervalMs: 5 },
    });
    await sleep(40);
    process.emit('SIGINT');
    assert.strictEqual(await done, 0);
    assert.deepStrictEqual(child.signals, ['SIGINT']);
    // handlers are left installed by design during the run phase; remove what run added
    for (const l of process.listeners('SIGINT').slice(before)) process.off('SIGINT', l);
    for (const l of process.listeners('SIGTERM')) if (l.name === 'onSigterm' || l.name === 'onSigint') process.off('SIGTERM', l);
  });

  it('escalates to SIGKILL when the child ignores SIGTERM', async () => {
    const child = fakeChild({ exitOnTerm: false });
    const flag = { v: false };
    const before = process.listenerCount('SIGTERM');
    const done = run({
      ...quiet,
      isOpen: async () => flag.v,
      spawnFn: () => ((flag.v = true), child),
      seedFn: async () => ({ created: 0, existing: 13 }),
      waitOptions: { intervalMs: 5 },
      killAfterMs: 30,
    });
    await sleep(40);
    process.emit('SIGTERM');
    await sleep(80);
    assert.deepStrictEqual(child.signals, ['SIGTERM', 'SIGKILL']);
    await done;
    for (const l of process.listeners('SIGTERM').slice(before)) process.off('SIGTERM', l);
    for (const l of process.listeners('SIGINT')) if (l.name === 'onSigterm' || l.name === 'onSigint') process.off('SIGINT', l);
  });

  it('reports a firebase spawn error and returns 1 without seeding', async () => {
    const child = fakeChild();
    let seeded = false;
    const errors = [];
    const done = run({
      log: () => {},
      err: (m) => errors.push(m),
      isOpen: async () => false,
      spawnFn: () => child,
      seedFn: async () => ((seeded = true), {}),
      waitOptions: { intervalMs: 5 },
    });
    await sleep(10);
    child.emit('error', new Error('ENOENT'));
    assert.strictEqual(await done, 1);
    assert.strictEqual(seeded, false);
    assert.match(errors.join('\n'), /ENOENT/);
  });

  it('emulatorEnv keeps an existing JAVA_TOOL_OPTIONS, adds the cap and does not mutate the input', () => {
    const input = { JAVA_TOOL_OPTIONS: '-Dfoo=bar', PATH: '/x' };
    const out = emulatorEnv(input);
    assert.strictEqual(out.JAVA_TOOL_OPTIONS, '-Dfoo=bar -Xmx512m');
    assert.strictEqual(out.PATH, '/x');
    assert.strictEqual(input.JAVA_TOOL_OPTIONS, '-Dfoo=bar');
    assert.strictEqual(emulatorEnv({}).JAVA_TOOL_OPTIONS, '-Xmx512m');
  });

  it('busyPorts keeps order and waitForPorts honours an abort signal', async () => {
    assert.deepStrictEqual(await busyPorts([3, 1, 2], async () => true), [3, 1, 2]);
    assert.deepStrictEqual(await busyPorts([], async () => true), []);
    const ac = new AbortController();
    ac.abort();
    await assert.rejects(waitForPorts([1], { isOpen: async () => false, signal: ac.signal }), /cancelled/);
  });
});
