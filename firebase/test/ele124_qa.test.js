// QA2 tests for ELE-124 (emulator data persists across `npm run dev`). Independent of Backend's cases.
// The dev script cases need no emulator. The seed cases need the emulator and SKIP when it is down.
'use strict';

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert');
const net = require('node:net');
const path = require('node:path');
const fs = require('node:fs');
const { EventEmitter } = require('node:events');
const { initializeTestEnvironment } = require('@firebase/rules-unit-testing');
const { setLogLevel } = require('firebase/firestore');
const { run, DATA_DIR, KILL_AFTER_MS } = require('../scripts/dev');
const { seed } = require('../seed/seed-test-user');
const { UID, ASSESSMENTS } = require('../seed/fixtures');

setLogLevel('silent');

const META = path.join(DATA_DIR, 'firebase-export-metadata.json');
const quiet = { log: () => {}, err: () => {} };
const settle = () => new Promise((r) => setTimeout(r, 40));

function fakeChild() {
  const c = new EventEmitter();
  c.signals = [];
  c.kill = (sig) => {
    c.signals.push(sig);
    if (sig === 'SIGTERM' || sig === 'SIGINT') setImmediate(() => c.emit('exit', 0, null));
  };
  return c;
}

function start({ exists = [], fresh = false } = {}) {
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
}

describe('ELE-124 dev script persistence (QA2)', () => {
  it('a data folder without export metadata is not imported (firebase would fail on it)', async () => {
    const r = start({ exists: [DATA_DIR] });
    await settle();
    assert.ok(!r.calls[0].args.includes('--import'));
    assert.strictEqual(r.calls[0].args[r.calls[0].args.indexOf('--export-on-exit') + 1], DATA_DIR);
    r.child.emit('exit', 0, null);
    await r.done;
  });

  it('metadata present: --import precedes --export-on-exit and both use the same folder', async () => {
    const r = start({ exists: [META] });
    await settle();
    const { args } = r.calls[0];
    assert.strictEqual(args[args.indexOf('--import') + 1], DATA_DIR);
    assert.strictEqual(args[args.indexOf('--export-on-exit') + 1], DATA_DIR);
    assert.ok(DATA_DIR.endsWith(path.join('firebase', 'emulator-data')));
    assert.ok(!args.includes('zmen-fc15b'));
    r.child.emit('exit', 0, null);
    await r.done;
  });

  it('--fresh with saved data: deletes only the data folder, then imports nothing', async () => {
    const r = start({ exists: [META], fresh: true });
    await settle();
    assert.deepStrictEqual(r.removed, [DATA_DIR]);
    assert.ok(!r.calls[0].args.includes('--import'));
    assert.ok(r.calls[0].args.includes('--export-on-exit'));
    r.child.emit('exit', 0, null);
    await r.done;
  });

  it('SIGTERM is forwarded as SIGTERM, exactly once, even if sent twice', async () => {
    const r = start();
    await settle();
    process.emit('SIGTERM');
    process.emit('SIGTERM');
    assert.strictEqual(await r.done, 0);
    assert.deepStrictEqual(r.child.signals, ['SIGTERM']);
  });

  it('SIGKILL escalation waits long enough for an export', () => {
    assert.ok(KILL_AFTER_MS >= 30000);
  });

  it('the child is spawned detached with the emulator-only project', async () => {
    const r = start();
    await settle();
    assert.strictEqual(r.calls[0].opts.detached, true);
    assert.strictEqual(r.calls[0].args[r.calls[0].args.indexOf('--project') + 1], 'demo-zmen');
    r.child.emit('exit', 0, null);
    await r.done;
  });
});

function hostPort(value, fallback) {
  return (value || fallback).split(':').pop();
}
const FIRESTORE_PORT = hostPort(process.env.FIRESTORE_EMULATOR_HOST, 'localhost:8080');
const AUTH_PORT = hostPort(process.env.FIREBASE_AUTH_EMULATOR_HOST, 'localhost:9099');

function portOpen(port) {
  return new Promise((resolve) => {
    const s = net.connect({ host: '127.0.0.1', port: Number(port) });
    s.once('connect', () => (s.destroy(), resolve(true)));
    s.once('error', () => resolve(false));
  });
}

describe('ELE-124 seed leaves an existing profile alone (QA2)', () => {
  let up;
  let env;
  const hosts = { firestore: `localhost:${FIRESTORE_PORT}`, auth: `localhost:${AUTH_PORT}` };
  const doc = `http://${hosts.firestore}/v1/projects/demo-zmen/databases/(default)/documents/users/${UID}`;
  const owner = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };

  before(async () => {
    up = (await portOpen(FIRESTORE_PORT)) && (await portOpen(AUTH_PORT));
    if (!up) return;
    env = await initializeTestEnvironment({
      projectId: 'demo-zmen',
      firestore: {
        host: 'localhost',
        port: Number(FIRESTORE_PORT),
        rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
      },
    });
  });
  after(async () => {
    if (env) {
      await env.clearFirestore();
      await env.cleanup();
    }
  });

  it('edited name, age, address and a deleted history entry survive a second seed', async (t) => {
    if (!up) return t.skip('emulator not reachable');
    await env.clearFirestore();

    const first = await seed(hosts);
    assert.strictEqual(first.created, 1 + 2 * ASSESSMENTS.length);

    const mask = ['displayName', 'age', 'address'].map((f) => `updateMask.fieldPaths=${f}`).join('&');
    const patch = await fetch(`${doc}?${mask}`, {
      method: 'PATCH',
      headers: owner,
      body: JSON.stringify({
        fields: { displayName: { stringValue: 'Edited Name' }, age: { integerValue: '41' }, address: { stringValue: '12 Edit Road' } },
      }),
    });
    assert.strictEqual(patch.status, 200);
    const gone = await fetch(`${doc}/history/seed-h-${ASSESSMENTS[0].n}`, { method: 'DELETE', headers: owner });
    assert.strictEqual(gone.status, 200);

    const second = await seed(hosts);
    assert.strictEqual(second.created, 0);

    const fields = (await (await fetch(doc, { headers: owner })).json()).fields;
    assert.strictEqual(fields.displayName.stringValue, 'Edited Name');
    assert.strictEqual(fields.age.integerValue, '41');
    assert.strictEqual(fields.address.stringValue, '12 Edit Road');
    const missing = await fetch(`${doc}/history/seed-h-${ASSESSMENTS[0].n}`, { headers: owner });
    assert.strictEqual(missing.status, 404, 'a deleted history entry must not be re-created');
  });

  it('a fresh Firestore with an existing Auth user still gets the full seed', async (t) => {
    if (!up) return t.skip('emulator not reachable');
    await env.clearFirestore();
    const r = await seed(hosts);
    assert.strictEqual(r.created, 1 + 2 * ASSESSMENTS.length);
    const fields = (await (await fetch(doc, { headers: owner })).json()).fields;
    assert.strictEqual(fields.displayName.stringValue, 'Test Patient');
  });
});
