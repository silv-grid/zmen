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
const { doc, getDoc, getDocs, collection, setLogLevel } = require('firebase/firestore');
const { UID, ASSESSMENTS } = require('../seed/fixtures');

setLogLevel('silent');

const SCRIPT = path.join(__dirname, '..', 'seed', 'seed-test-user.js');

function portOpen(port) {
  return new Promise((resolve) => {
    const s = net.connect({ host: '127.0.0.1', port });
    s.once('connect', () => (s.destroy(), resolve(true)));
    s.once('error', () => resolve(false));
  });
}

function runSeed(env = {}) {
  return spawnSync('node', [SCRIPT], { env: { ...process.env, ...env }, encoding: 'utf8' });
}

describe('seed script refuses non-emulator targets', () => {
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
    up = (await portOpen(8080)) && (await portOpen(9099));
    if (!up) return;
    env = await initializeTestEnvironment({
      projectId: 'demo-zmen',
      firestore: { host: 'localhost', port: 8080, rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8') },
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

    const owner = env.authenticatedContext(UID, { email_verified: true }).firestore();
    await assertSucceeds(getDocs(collection(owner, `users/${UID}/history`)));
    const other = env.authenticatedContext('someone-else', { email_verified: true }).firestore();
    await assertFails(getDocs(collection(other, `users/${UID}/history`)));
  });
});
