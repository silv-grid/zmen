// Seed script test (ELE-79). Needs the emulator (auth 9099, firestore 8080);
// the data checks SKIP when it is down. The refusal check always runs.
'use strict';

const { describe, it, before, after } = require('node:test');
const assert = require('node:assert');
const net = require('node:net');
const path = require('node:path');
const fs = require('node:fs');
const { spawnSync } = require('node:child_process');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const { doc, getDoc, getDocs, setDoc, deleteDoc, collection, setLogLevel } = require('firebase/firestore');
const { UID, ASSESSMENTS } = require('../seed/fixtures');

setLogLevel('silent');

const pick = (o, keys) => Object.fromEntries(keys.map((k) => [k, o[k]]));

const SCRIPT = path.join(__dirname, '..', 'seed', 'seed-test-user.js');

function portOpen(port) {
  return new Promise((resolve) => {
    const s = net.connect({ host: '127.0.0.1', port });
    s.once('connect', () => (s.destroy(), resolve(true)));
    s.once('error', () => resolve(false));
  });
}

const PRELOAD = path.join(__dirname, 'no-network-preload.js');

function hostPort(value, fallback) {
  return Number((value || fallback).split(':').pop());
}
const FIRESTORE_PORT = hostPort(process.env.FIRESTORE_EMULATOR_HOST, 'localhost:8080');
const AUTH_PORT = hostPort(process.env.FIREBASE_AUTH_EMULATOR_HOST, 'localhost:9099');

function runSeed(env = {}, { noNetwork = false } = {}) {
  const args = noNetwork ? ['--require', PRELOAD, SCRIPT] : [SCRIPT];
  return spawnSync('node', args, { env: { ...process.env, ...env }, encoding: 'utf8', timeout: 20000 });
}

describe('seed script refuses non-emulator targets', () => {
  const bad = [
    'localhost:8080@example.com',
    'user:pw@localhost:8080',
    'localhost:8080/evil',
    'localhost.example.com:8080',
    '127.0.0.1.nip.io:8080',
    'localhost:8080#x',
    'localhost:abc',
  ];
  for (const key of ['FIRESTORE_EMULATOR_HOST', 'FIREBASE_AUTH_EMULATOR_HOST']) {
    for (const value of bad) {
      it(`refuses ${key}=${value} before any network call`, () => {
        const r = runSeed({ [key]: value }, { noNetwork: true });
        assert.strictEqual(r.status, 1, r.stdout + r.stderr);
        assert.match(r.stderr, /Refusing/);
        assert.doesNotMatch(r.stderr, /NETWORK-ATTEMPT/);
      });
    }
  }

  it('rejects a non-local Firestore host', () => {
    const r = runSeed({ FIRESTORE_EMULATOR_HOST: 'example.com:8080' });
    assert.notStrictEqual(r.status, 0);
    assert.match(r.stderr, /Refusing/);
  });
  it('rejects a non-local Auth host', () => {
    const r = runSeed({ FIREBASE_AUTH_EMULATOR_HOST: 'auth.example.com:9099' });
    assert.notStrictEqual(r.status, 0);
    assert.match(r.stderr, /Refusing/);
  });
  it('rejects another project', () => {
    const r = runSeed({ GCLOUD_PROJECT: 'zmen-fc15b' });
    assert.notStrictEqual(r.status, 0);
    assert.match(r.stderr, /Refusing/);
  });
});

describe('seeded data', () => {
  let env;
  let up;

  before(async () => {
    up = (await portOpen(FIRESTORE_PORT)) && (await portOpen(AUTH_PORT));
    if (!up) return;
    env = await initializeTestEnvironment({
      projectId: 'demo-zmen',
      firestore: { host: 'localhost', port: FIRESTORE_PORT, rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') },
    });
  });
  after(async () => {
    if (env) await env.cleanup();
  });

  const count = async () => {
    let result;
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const h = await getDocs(collection(db, `users/${UID}/history`));
      const a = await getDocs(collection(db, `users/${UID}/pro_assessments`));
      result = { history: h.size, assessments: a.size };
    });
    return result;
  };

  it('seeds the documents, idempotently, matching the schema', async (t) => {
    if (!up) return t.skip('emulator not reachable');
    // Fresh state for this user's data (auth account is reused by the seed).
    await env.clearFirestore();

    const first = runSeed();
    assert.strictEqual(first.status, 0, first.stderr);
    const afterFirst = await count();
    assert.deepStrictEqual(afterFirst, { history: ASSESSMENTS.length, assessments: ASSESSMENTS.length });

    const second = runSeed();
    assert.strictEqual(second.status, 0, second.stderr);
    assert.match(second.stdout, /0 created/);
    assert.deepStrictEqual(await count(), afterFirst);

    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const user = (await getDoc(doc(db, `users/${UID}`))).data();
      assert.deepStrictEqual(Object.keys(user).sort(), ['createdAt', 'displayName', 'email', 'uid', 'updatedAt']);
      assert.strictEqual(user.uid, UID);

      const history = (await getDocs(collection(db, `users/${UID}/history`))).docs.map((d) => d.data());
      const assessments = new Map(
        (await getDocs(collection(db, `users/${UID}/pro_assessments`))).docs.map((d) => [d.id, d.data()]),
      );
      for (const h of history) {
        assert.deepStrictEqual(Object.keys(h).sort(), [
          'createdAt', 'entryType', 'phLevel', 'result', 'resultBadge', 'sourceCollection',
          'sourceId', 'spermConcentration', 'title', 'viscosity',
        ]);
        const a = assessments.get(h.sourceId);
        assert.ok(a, `history ${h.sourceId} has no assessment`);
        assert.deepStrictEqual(Object.keys(a).sort(), [
          'abnormalCount', 'abnormalParameters', 'assessmentType', 'classificationResult', 'createdAt',
          'phLevel', 'scoringVersion', 'spermConcentration', 'viscosity',
        ]);
        assert.strictEqual(a.phLevel, h.phLevel);
        assert.strictEqual(a.abnormalCount, a.abnormalParameters.length);
        assert.ok(['low', 'high'].includes(h.resultBadge));
      }
      assert.ok(history.some((h) => h.phLevel === 8.1), 'pH 8.1 outlier missing');
      assert.ok(history.some((h) => h.viscosity === null), 'skipped-viscosity entry missing');
      assert.ok(history.every((h) => h.createdAt.toDate() < new Date()));
    });

    // Number types are pinned over REST: the SDK hides integer vs double.
    const base = `http://localhost:${FIRESTORE_PORT}/v1/projects/demo-zmen/databases/(default)/documents/users/${UID}`;
    for (const sub of ['history', 'pro_assessments']) {
      const res = await fetch(`${base}/${sub}?pageSize=100`, { headers: { Authorization: 'Bearer owner' } });
      const { documents } = await res.json();
      assert.strictEqual(documents.length, ASSESSMENTS.length);
      for (const d of documents) {
        for (const f of ['phLevel', 'spermConcentration', 'viscosity']) {
          const v = d.fields[f];
          assert.ok(v.doubleValue !== undefined || v.nullValue !== undefined, `${sub}.${f} must be double or null: ${JSON.stringify(v)}`);
          assert.strictEqual(v.integerValue, undefined, `${sub}.${f} stored as integer`);
        }
        if (sub === 'pro_assessments') {
          assert.ok(d.fields.abnormalCount.integerValue !== undefined, 'abnormalCount must be integerValue');
        }
      }
    }

    const owner = env.authenticatedContext(UID, { email_verified: true }).firestore();
    await assertSucceeds(getDocs(collection(owner, `users/${UID}/history`)));
    const other = env.authenticatedContext('someone-else', { email_verified: true }).firestore();
    await assertFails(getDocs(collection(other, `users/${UID}/history`)));
  });

  // ELE-124: a restart with saved emulator data must not reset the profile.
  it('never overwrites an existing test user or profile', async (t) => {
    if (!up) return t.skip('emulator not reachable');
    await env.clearFirestore();
    const first = runSeed();
    assert.strictEqual(first.status, 0, first.stderr);

    const auth = `http://localhost:${AUTH_PORT}/identitytoolkit.googleapis.com/v1`;
    const post = async (url, body) =>
      (await fetch(url, { method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer owner' }, body: JSON.stringify(body) })).json();
    const lookup = async () => (await post(`${auth}/projects/demo-zmen/accounts:lookup`, { localId: [UID] })).users[0];

    // The user edits the profile and deletes one history entry.
    await post(`${auth}/accounts:update?key=fake-api-key`, { localId: UID, displayName: 'Changed Name' });
    let removed;
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      await setDoc(doc(db, `users/${UID}`), { displayName: 'Changed Name', age: 41, address: 'Somewhere 1', avatar: 'a.png' }, { merge: true });
      const h = await getDocs(collection(db, `users/${UID}/history`));
      removed = h.docs[0].ref.path;
      await deleteDoc(h.docs[0].ref);
    });
    const before = await count();

    const second = runSeed();
    assert.strictEqual(second.status, 0, second.stderr);
    assert.match(second.stdout, /0 created/);
    assert.strictEqual((await lookup()).displayName, 'Changed Name');
    assert.deepStrictEqual(await count(), before);
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      assert.deepStrictEqual(
        pick((await getDoc(doc(db, `users/${UID}`))).data(), ['displayName', 'age', 'address', 'avatar']),
        { displayName: 'Changed Name', age: 41, address: 'Somewhere 1', avatar: 'a.png' },
      );
      assert.strictEqual((await getDoc(doc(db, removed))).exists(), false, 'deleted history entry was re-created');
    });
  });
});
