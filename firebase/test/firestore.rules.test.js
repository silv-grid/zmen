// Firestore security rules tests (ELE-25).
// Run: bash -ic 'cd firebase && npm test'  (Firebase emulator on localhost:8080)
'use strict';

const { describe, it, before, beforeEach, after } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  initializeTestEnvironment,
  assertSucceeds,
  assertFails,
} = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc, deleteDoc, deleteField, setLogLevel } = require('firebase/firestore');

// Expected PERMISSION_DENIED writes would otherwise flood the output.
setLogLevel('silent');

const PROJECT_ID = 'demo-zmen';
const [HOST, PORT] = (process.env.FIRESTORE_EMULATOR_HOST || 'localhost:8080').split(':');
const ALICE = 'alice';
const BOB = 'bob';

if (!['localhost', '127.0.0.1', '[::1]'].includes(HOST)) {
  throw new Error(`Refusing to run: Firestore host ${HOST} is not localhost`);
}

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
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

const verified = (uid) => env.authenticatedContext(uid, { email_verified: true }).firestore();
const unverified = (uid) => env.authenticatedContext(uid, { email_verified: false }).firestore();
const anon = () => env.unauthenticatedContext().firestore();

async function seed(paths) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const [p, data] of Object.entries(paths)) {
      await setDoc(doc(db, p), data);
    }
  });
}

const userDoc = (uid) => ({ uid, email: `${uid}@example.com`, displayName: uid });
const record = { result: 'Normal' };

const SEED = {
  [`users/${ALICE}`]: userDoc(ALICE),
  [`users/${ALICE}/pro_assessments/a1`]: record,
  [`users/${ALICE}/history/h1`]: record,
};

describe('owner reads own data, others cannot', () => {
  const paths = [
    `users/${ALICE}`,
    `users/${ALICE}/pro_assessments/a1`,
    `users/${ALICE}/history/h1`,
  ];

  for (const p of paths) {
    it(`owner can read ${p}`, async () => {
      await seed(SEED);
      await assertSucceeds(getDoc(doc(unverified(ALICE), p)));
    });

    it(`other user cannot read ${p}`, async () => {
      await seed(SEED);
      await assertFails(getDoc(doc(verified(BOB), p)));
    });

    it(`unauthenticated cannot read ${p}`, async () => {
      await seed(SEED);
      await assertFails(getDoc(doc(anon(), p)));
    });
  }
});

describe('create on assessments and history requires email_verified', () => {
  for (const col of ['pro_assessments', 'history']) {
    const p = `users/${ALICE}/${col}/new1`;

    it(`verified owner can create ${col}`, async () => {
      await assertSucceeds(setDoc(doc(verified(ALICE), p), record));
    });

    it(`unverified owner cannot create ${col}`, async () => {
      await assertFails(setDoc(doc(unverified(ALICE), p), record));
    });

    it(`verified other user cannot create ${col} under someone else`, async () => {
      await assertFails(setDoc(doc(verified(BOB), p), record));
    });

    it(`unauthenticated cannot create ${col}`, async () => {
      await assertFails(setDoc(doc(anon(), p), record));
    });
  }
});

describe('history entries carrying metric values (ELE-19)', () => {
  const p = `users/${ALICE}/history/new1`;
  const entry = {
    entryType: 'pro_assessment',
    result: 'Normal',
    sourceId: 'a1',
    phLevel: 7.2,
    spermConcentration: 61.0,
    viscosity: 45.0,
  };

  it('verified owner can create an entry with metrics', async () => {
    await assertSucceeds(setDoc(doc(verified(ALICE), p), entry));
  });

  it('verified owner can create an entry with a null viscosity', async () => {
    await assertSucceeds(setDoc(doc(verified(ALICE), p), { ...entry, viscosity: null }));
  });

  it('unverified owner cannot create an entry with metrics', async () => {
    await assertFails(setDoc(doc(unverified(ALICE), p), entry));
  });

  it('verified other user cannot create an entry with metrics', async () => {
    await assertFails(setDoc(doc(verified(BOB), p), entry));
  });

  it('verified owner cannot update the metrics of an existing entry', async () => {
    await seed({ ...SEED, [`users/${ALICE}/history/h2`]: entry });
    await assertFails(
      updateDoc(doc(verified(ALICE), `users/${ALICE}/history/h2`), { phLevel: 9 }),
    );
  });
});

describe('update and delete on assessments and history are denied', () => {
  for (const col of ['pro_assessments', 'history']) {
    const id = col === 'history' ? 'h1' : 'a1';
    const p = `users/${ALICE}/${col}/${id}`;

    it(`verified owner cannot update ${col}`, async () => {
      await seed(SEED);
      await assertFails(updateDoc(doc(verified(ALICE), p), { result: 'Abnormal' }));
    });

    it(`verified owner cannot overwrite ${col} with set`, async () => {
      await seed(SEED);
      await assertFails(setDoc(doc(verified(ALICE), p), { result: 'Abnormal' }));
    });

    it(`verified owner cannot delete ${col}`, async () => {
      await seed(SEED);
      await assertFails(deleteDoc(doc(verified(ALICE), p)));
    });

    it(`other user cannot update or delete ${col}`, async () => {
      await seed(SEED);
      const db = verified(BOB);
      await assertFails(updateDoc(doc(db, p), { result: 'Abnormal' }));
      await assertFails(deleteDoc(doc(db, p)));
    });
  }
});

describe('users document', () => {
  it('owner can create own user doc, even unverified', async () => {
    await assertSucceeds(setDoc(doc(unverified(ALICE), `users/${ALICE}`), userDoc(ALICE)));
  });

  it('other user cannot create someone else\'s user doc', async () => {
    await assertFails(setDoc(doc(verified(BOB), `users/${ALICE}`), userDoc(ALICE)));
  });

  it('owner can update fields while keeping uid', async () => {
    await seed(SEED);
    await assertSucceeds(updateDoc(doc(verified(ALICE), `users/${ALICE}`), { displayName: 'New' }));
  });

  it('owner cannot change uid', async () => {
    await seed(SEED);
    await assertFails(updateDoc(doc(verified(ALICE), `users/${ALICE}`), { uid: BOB }));
  });

  it('owner cannot remove uid by overwriting without it', async () => {
    await seed(SEED);
    await assertFails(setDoc(doc(verified(ALICE), `users/${ALICE}`), { email: 'x@example.com' }));
  });

  it('other user cannot update the doc', async () => {
    await seed(SEED);
    await assertFails(updateDoc(doc(verified(BOB), `users/${ALICE}`), { displayName: 'Hax' }));
  });

  it('owner cannot delete own user doc', async () => {
    await seed(SEED);
    await assertFails(deleteDoc(doc(verified(ALICE), `users/${ALICE}`)));
  });

  it('other user cannot delete the doc', async () => {
    await seed(SEED);
    await assertFails(deleteDoc(doc(verified(BOB), `users/${ALICE}`)));
  });

  // ELE-75 (fixes F-11 in docs/qa-findings.md): create requires data.uid to
  // match the auth uid.
  it('owner cannot create own doc with a mismatched uid field (ELE-75)', async () => {
    await assertFails(setDoc(doc(verified(ALICE), `users/${ALICE}`), userDoc(BOB)));
    await assertFails(setDoc(doc(unverified(ALICE), `users/${ALICE}`), userDoc(BOB)));
  });

  it('owner cannot create own doc with no uid field (ELE-75)', async () => {
    await assertFails(setDoc(doc(verified(ALICE), `users/${ALICE}`), { email: 'x@example.com' }));
    await assertFails(setDoc(doc(unverified(ALICE), `users/${ALICE}`), {}));
  });

  it('owner can create own doc with a matching uid field (ELE-75)', async () => {
    await assertSucceeds(setDoc(doc(verified(ALICE), `users/${ALICE}`), userDoc(ALICE)));
  });
});

describe('any other path is denied', () => {
  const others = [
    `users/${ALICE}/other/x`,
    `users/${ALICE}/pro_assessments/a1/sub/s1`,
    'care_content/c1',
    'chat_messages/m1',
    'uro_assessments/u1',
    'misc/x',
  ];

  for (const p of others) {
    it(`owner cannot read or write ${p}`, async () => {
      await seed({ ...SEED, [p]: { v: 1 } });
      const db = verified(ALICE);
      await assertFails(getDoc(doc(db, p)));
      await assertFails(setDoc(doc(db, p), { v: 2 }));
      await assertFails(deleteDoc(doc(db, p)));
    });

    it(`unauthenticated cannot read or write ${p}`, async () => {
      await seed({ ...SEED, [p]: { v: 1 } });
      const db = anon();
      await assertFails(getDoc(doc(db, p)));
      await assertFails(setDoc(doc(db, p), { v: 2 }));
    });
  }
});

describe('users avatarId (ELE-116)', () => {
  const ref = (db) => doc(db, `users/${ALICE}`);
  const ALL_IDS = Array.from({ length: 12 }, (_, i) => `char-${String(i + 1).padStart(2, '0')}`);

  it('owner can set every allow-listed avatarId', async () => {
    await seed(SEED);
    for (const id of ALL_IDS) {
      await assertSucceeds(updateDoc(ref(verified(ALICE)), { avatarId: id }));
    }
  });

  it('owner can create own doc with a valid avatarId', async () => {
    await assertSucceeds(setDoc(ref(unverified(ALICE)), { ...userDoc(ALICE), avatarId: 'char-05' }));
  });

  it('owner cannot create own doc with an invalid avatarId', async () => {
    await assertFails(setDoc(ref(unverified(ALICE)), { ...userDoc(ALICE), avatarId: 'nope' }));
  });

  for (const [label, value] of [
    ['an unknown id', 'char-13'],
    ['char-00', 'char-00'],
    ['an empty string', ''],
    ['a number', 1],
    ['null', null],
    ['a list', ['char-01']],
  ]) {
    it(`owner cannot set avatarId to ${label}`, async () => {
      await seed(SEED);
      await assertFails(updateDoc(ref(verified(ALICE)), { avatarId: value }));
    });
  }

  it('owner can clear avatarId by deleting the field', async () => {
    await seed({ ...SEED, [`users/${ALICE}`]: { ...userDoc(ALICE), avatarId: 'char-01' } });
    await assertSucceeds(updateDoc(ref(verified(ALICE)), { avatarId: deleteField() }));
  });

  it('owner can change avatarId together with displayName, age, address in one write', async () => {
    await seed(SEED);
    await assertSucceeds(
      updateDoc(ref(verified(ALICE)), {
        displayName: 'New Name',
        age: '30',
        address: 'Manila',
        avatarId: 'char-07',
        updatedAt: new Date(),
      }),
    );
  });

  it('an invalid avatarId rejects the whole combined write', async () => {
    await seed(SEED);
    await assertFails(
      updateDoc(ref(verified(ALICE)), { displayName: 'New Name', age: '30', avatarId: 'bad' }),
    );
  });

  it('a doc without avatarId (old data) can still be updated', async () => {
    await seed(SEED);
    await assertSucceeds(updateDoc(ref(verified(ALICE)), { address: 'Cebu' }));
  });

  it('other user cannot set avatarId on someone else', async () => {
    await seed(SEED);
    await assertFails(updateDoc(ref(verified(BOB)), { avatarId: 'char-01' }));
  });
});
