// Seeds one test user with fake history into the LOCAL Firebase emulator
// (ELE-79). Run: bash -ic 'cd firebase && npm run seed'
//
// EMULATOR ONLY: tester@zmen.test / zmen-test-123, project demo-zmen.
// Refuses any host that is not localhost and any other project.
// Idempotent: existing documents are never overwritten (history and
// assessments are append-only by firestore.rules), a conflict means "already
// seeded". Writes use the user's own ID token so the real rules apply.
// An existing test user with a profile document is left completely alone
// (ELE-124): with persisted emulator data the user's edits (name, age, address,
// avatar) and deleted history must survive a restart.
'use strict';

const { UID, EMAIL, PASSWORD, allDocs } = require('./fixtures');

const PROJECT_ID = 'demo-zmen';
const LOCAL_HOSTS = ['localhost', '127.0.0.1', '[::1]'];

// Returns "hostname:port" rebuilt from the parsed parts, never the raw value.
function parseLocalHost(name, value) {
  const refuse = () => new Error(`Refusing to run: ${name}=${value} is not a localhost emulator`);
  let url;
  try {
    url = new URL(`http://${value}`);
  } catch {
    throw refuse();
  }
  const ok =
    LOCAL_HOSTS.includes(url.hostname) &&
    url.username === '' &&
    url.password === '' &&
    url.pathname === '/' &&
    url.search === '' &&
    url.hash === '' &&
    /^\d+$/.test(url.port) &&
    !/[\/?#@\\]/.test(value);
  if (!ok) throw refuse();
  return `${url.hostname}:${url.port}`;
}

function guard(env = process.env) {
  for (const key of ['GCLOUD_PROJECT', 'GOOGLE_CLOUD_PROJECT']) {
    if (env[key] && env[key] !== PROJECT_ID) {
      throw new Error(`Refusing to run: ${key}=${env[key]}, only ${PROJECT_ID} is allowed`);
    }
  }
  const projectArg = process.argv.find((a) => a.startsWith('--project='));
  if (projectArg && projectArg.slice('--project='.length) !== PROJECT_ID) {
    throw new Error(`Refusing to run: only project ${PROJECT_ID} is allowed`);
  }
  return {
    firestore: parseLocalHost('FIRESTORE_EMULATOR_HOST', env.FIRESTORE_EMULATOR_HOST || 'localhost:8080'),
    auth: parseLocalHost('FIREBASE_AUTH_EMULATOR_HOST', env.FIREBASE_AUTH_EMULATOR_HOST || 'localhost:9099'),
  };
}

async function call(url, body, token) {
  const res = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token && { Authorization: `Bearer ${token}` }) },
    body: JSON.stringify(body),
  });
  return { status: res.status, json: await res.json().catch(() => ({})) };
}

// True when users/{UID} exists. The emulator's "owner" token bypasses the rules.
async function profileExists(firestoreHost) {
  const res = await fetch(
    `http://${firestoreHost}/v1/projects/${PROJECT_ID}/databases/(default)/documents/users/${UID}`,
    { headers: { Authorization: 'Bearer owner' } },
  );
  return res.status === 200;
}

// Returns an ID token, or null when the user and profile already exist.
async function ensureUser(authHost, firestoreHost) {
  const base = `http://${authHost}/identitytoolkit.googleapis.com/v1`;
  const key = '?key=fake-api-key';
  const created = await call(`${base}/accounts:signUp${key}`, {
    email: EMAIL,
    password: PASSWORD,
    localId: UID,
    displayName: 'Test Patient',
  }, 'owner'); // localId is only accepted with the emulator's admin token
  if (created.status !== 200) {
    const msg = created.json.error && created.json.error.message;
    if (!/EMAIL_EXISTS|DUPLICATE_LOCAL_ID/.test(msg || '')) {
      throw new Error(`Auth signUp failed: ${created.status} ${msg}`);
    }
    if (await profileExists(firestoreHost)) return null;
  }
  // The rules require email_verified to create history/assessments. The
  // emulator accepts the "owner" bearer token for admin calls.
  const verified = await call(`${base}/accounts:update${key}`, { localId: UID, emailVerified: true }, 'owner');
  if (verified.status !== 200) throw new Error(`Auth verify failed: ${verified.status}`);
  // Sign in after verifying so the ID token carries email_verified: true.
  const login = await call(`${base}/accounts:signInWithPassword${key}`, {
    email: EMAIL,
    password: PASSWORD,
    returnSecureToken: true,
  });
  if (login.status !== 200) throw new Error(`Auth signIn failed: ${login.status}`);
  return login.json.idToken;
}

function toValue(v) {
  if (v === null) return { nullValue: null };
  if (v instanceof Date) return { timestampValue: v.toISOString() };
  if (Array.isArray(v)) return { arrayValue: { values: v.map(toValue) } };
  if (typeof v === 'string') return { stringValue: v };
  if (typeof v === 'number') return Number.isInteger(v) ? { integerValue: String(v) } : { doubleValue: v };
  throw new Error(`Unsupported value: ${v}`);
}

// Creates the document; returns 'created' or 'exists'. Never overwrites.
async function createDoc(firestoreHost, token, path, data, doubles) {
  const slash = path.lastIndexOf('/');
  const parent = path.slice(0, slash);
  const id = path.slice(slash + 1);
  const fields = {};
  for (const [k, v] of Object.entries(data)) {
    fields[k] = doubles.has(k) && typeof v === 'number' ? { doubleValue: v } : toValue(v);
  }
  const url =
    `http://${firestoreHost}/v1/projects/${PROJECT_ID}/databases/(default)/documents/${parent}` +
    `?documentId=${encodeURIComponent(id)}`;
  const res = await call(url, { fields }, token);
  if (res.status === 200) return 'created';
  if (res.status === 409) return 'exists';
  throw new Error(`Write ${path} failed: ${res.status} ${JSON.stringify(res.json)}`);
}

// Metric fields are doubles even when whole (62.0), as the app writes them.
const DOUBLE_FIELDS = new Set(['phLevel', 'spermConcentration', 'viscosity']);

async function seed(hosts) {
  const token = await ensureUser(hosts.auth, hosts.firestore);
  if (token === null) return { created: 0, existing: allDocs().length };
  let created = 0;
  let existing = 0;
  for (const [path, data] of allDocs()) {
    const r = await createDoc(hosts.firestore, token, path, data, DOUBLE_FIELDS);
    if (r === 'created') created++;
    else existing++;
  }
  return { created, existing };
}

async function main() {
  const hosts = guard();
  const probe = await fetch(`http://${hosts.firestore}/`).catch(() => null);
  if (!probe) {
    console.error(`Firestore emulator not reachable on ${hosts.firestore}`);
    process.exit(2);
  }
  const { created, existing } = await seed(hosts);
  console.log(`Seeded ${EMAIL} (uid ${UID}): ${created} created, ${existing} already present.`);
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e.message);
    process.exit(1);
  });
}

module.exports = { guard, seed };
