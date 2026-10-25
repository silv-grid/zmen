// QA2 rules tests for ELE-116 (users/{uid}.avatarId). Independent of Backend's cases.
'use strict';

const { describe, it, before, beforeEach, after } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, setDoc, updateDoc, deleteField, setLogLevel } = require('firebase/firestore');

setLogLevel('silent');

const [HOST, PORT] = (process.env.FIRESTORE_EMULATOR_HOST || 'localhost:8080').split(':');
if (!['localhost', '127.0.0.1', '[::1]'].includes(HOST)) {
  throw new Error(`Refusing to run: Firestore host ${HOST} is not localhost`);
}

const ALICE = 'alice';
const BOB = 'bob';
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-zmen',
    firestore: {
      host: HOST,
      port: Number(PORT),
      rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
    },
  });
});

after(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
});

const as = (uid) => env.authenticatedContext(uid, { email_verified: true }).firestore();
const ref = (db, uid = ALICE) => doc(db, `users/${uid}`);
const base = (uid) => ({ uid, email: `${uid}@example.com`, displayName: uid });

async function seedUser(extra = {}) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(ref(ctx.firestore()), { ...base(ALICE), ...extra });
  });
}

describe('ELE-116 QA2: avatarId rules', () => {
  for (const bad of ['char-13', 'char-0', 'char-001', 'CHAR-01', 'Char-01', ' char-01', 'char-01 ', 'char_01', 'char-1', 'char-99', 'x'.repeat(5000)]) {
    it(`update denies ${JSON.stringify(bad.length > 40 ? bad.slice(0, 10) + '...' : bad)}`, async () => {
      await seedUser();
      await assertFails(updateDoc(ref(as(ALICE)), { avatarId: bad }));
    });
  }

  for (const [label, bad] of [['true', true], ['a map', { id: 'char-01' }], ['a float', 1.5], ['null', null]]) {
    it(`update denies ${label}`, async () => {
      await seedUser();
      await assertFails(updateDoc(ref(as(ALICE)), { avatarId: bad }));
    });
  }

  it('update denies a bad id when the doc already has a valid avatar, and keeps the old value', async () => {
    await seedUser({ avatarId: 'char-02' });
    await assertFails(updateDoc(ref(as(ALICE)), { avatarId: 'char-13' }));
    await env.withSecurityRulesDisabled(async (ctx) => {
      const { getDoc } = require('firebase/firestore');
      const snap = await getDoc(ref(ctx.firestore()));
      if (snap.data().avatarId !== 'char-02') throw new Error('avatar changed');
    });
  });

  it('update leaving an existing valid avatar untouched succeeds', async () => {
    await seedUser({ avatarId: 'char-12' });
    await assertSucceeds(updateDoc(ref(as(ALICE)), { address: 'Cebu' }));
  });

  it('update can switch between two valid avatars', async () => {
    await seedUser({ avatarId: 'char-01' });
    await assertSucceeds(updateDoc(ref(as(ALICE)), { avatarId: 'char-12' }));
  });

  it('deleting the field on a doc that has no avatar succeeds', async () => {
    await seedUser();
    await assertSucceeds(updateDoc(ref(as(ALICE)), { avatarId: deleteField(), displayName: 'A' }));
  });

  it('a doc holding a legacy invalid avatar cannot be updated until fixed or cleared', async () => {
    await seedUser({ avatarId: 'legacy' });
    await assertFails(updateDoc(ref(as(ALICE)), { address: 'Cebu' }));
    await assertSucceeds(updateDoc(ref(as(ALICE)), { avatarId: deleteField() }));
  });

  it('create with every valid id succeeds', async () => {
    for (let i = 1; i <= 12; i++) {
      const uid = `u${i}`;
      const id = `char-${String(i).padStart(2, '0')}`;
      await assertSucceeds(setDoc(ref(as(uid), uid), { ...base(uid), avatarId: id }));
    }
  });

  for (const bad of ['char-13', 'CHAR-01', '', null, 7]) {
    it(`create denies ${JSON.stringify(bad)}`, async () => {
      await assertFails(setDoc(ref(as(ALICE)), { ...base(ALICE), avatarId: bad }));
    });
  }

  it('create without avatar still succeeds', async () => {
    await assertSucceeds(setDoc(ref(as(ALICE)), base(ALICE)));
  });

  it('non-owner cannot clear or set the avatar, even with a valid id', async () => {
    await seedUser({ avatarId: 'char-03' });
    await assertFails(updateDoc(ref(as(BOB)), { avatarId: deleteField() }));
    await assertFails(updateDoc(ref(as(BOB)), { avatarId: 'char-04' }));
  });

  it('unauthenticated cannot set the avatar', async () => {
    await seedUser();
    await assertFails(updateDoc(ref(env.unauthenticatedContext().firestore()), { avatarId: 'char-01' }));
  });

  it('owner still cannot change uid alongside a valid avatar', async () => {
    await seedUser();
    await assertFails(updateDoc(ref(as(ALICE)), { uid: 'mallory', avatarId: 'char-01' }));
  });
});
