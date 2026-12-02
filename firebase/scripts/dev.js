// One command for local development (ELE-88). Run: bash -ic 'cd firebase && npm run dev'
//
// Starts the Auth + Firestore emulators for demo-zmen (JVM heap capped), seeds
// the test user (ELE-79) once they answer, and stays in the foreground.
// Ctrl+C / SIGTERM stops the emulators. EMULATOR ONLY, never production.
//
// Data persists (ELE-124): the emulators export to firebase/emulator-data on a
// clean stop (Ctrl+C) and import it on the next start, so a changed name, age
// and address survive. `npm run dev -- --fresh` deletes that folder first.
// Closing the terminal or killing the process hard skips the export.
//
// It refuses to start when one of the emulator ports is already taken, so it
// never seeds an emulator it did not start (use `npm run seed` for that).
'use strict';

const fs = require('node:fs');
const net = require('node:net');
const path = require('node:path');
const { spawn } = require('node:child_process');

const PROJECT_ID = 'demo-zmen';
const PORTS = { auth: 9099, firestore: 8080, ui: 4000 };
const READY_PORTS = [PORTS.auth, PORTS.firestore];
const HEAP_OPTION = '-Xmx512m';
const READY_TIMEOUT_MS = 90000;
// Firebase exports the data before it exits; SIGKILL would lose it.
const KILL_AFTER_MS = 60000;
const DATA_DIR = path.join(__dirname, '..', 'emulator-data');
const EXPORT_METADATA = 'firebase-export-metadata.json';

function portOpen(port, host = '127.0.0.1') {
  return new Promise((resolve) => {
    const s = net.connect({ host, port });
    s.once('connect', () => (s.destroy(), resolve(true)));
    s.once('error', () => resolve(false));
  });
}

// Returns the ports from `ports` that already accept connections.
async function busyPorts(ports, isOpen = portOpen) {
  const open = await Promise.all(ports.map((p) => isOpen(p)));
  return ports.filter((_, i) => open[i]);
}

// Resolves when every port answers, rejects after `timeoutMs`.
async function waitForPorts(
  ports,
  { isOpen = portOpen, timeoutMs = READY_TIMEOUT_MS, intervalMs = 500, signal } = {},
) {
  const deadline = Date.now() + timeoutMs;
  for (;;) {
    if (signal && signal.aborted) throw new Error('Wait cancelled');
    if ((await busyPorts(ports, isOpen)).length === ports.length) return;
    if (Date.now() > deadline) throw new Error(`Emulators not ready after ${timeoutMs / 1000}s`);
    await new Promise((r) => setTimeout(r, intervalMs));
  }
}

function emulatorEnv(env = process.env) {
  const opts = [env.JAVA_TOOL_OPTIONS, HEAP_OPTION].filter(Boolean).join(' ');
  return { ...env, JAVA_TOOL_OPTIONS: opts };
}

// Everything with side effects is injectable so the tests need no emulator.
async function run({
  spawnFn = spawn,
  seedFn = () => require('../seed/seed-test-user').seed(require('../seed/seed-test-user').guard()),
  isOpen = portOpen,
  waitOptions = {},
  log = console.log,
  err = console.error,
  killAfterMs = KILL_AFTER_MS,
  fresh = process.argv.includes('--fresh'),
  dataDir = DATA_DIR,
  existsFn = fs.existsSync,
  rmFn = (p) => fs.rmSync(p, { recursive: true, force: true }),
} = {}) {
  const busy = await busyPorts(Object.values(PORTS), isOpen);
  if (busy.length > 0) {
    err(
      `Port(s) ${busy.join(', ')} already in use. Stop the running emulator first; ` +
        'to seed one that is already running use `npm run seed`.',
    );
    return 1;
  }

  if (fresh) {
    rmFn(dataDir);
    log('--fresh: saved emulator data deleted, starting empty.');
  }
  // Import only a complete export; an empty or half-written folder would make firebase fail.
  const importData = !fresh && existsFn(path.join(dataDir, EXPORT_METADATA));
  const args = ['emulators:start', '--project', PROJECT_ID, '--only', 'auth,firestore'];
  if (importData) args.push('--import', dataDir);
  args.push('--export-on-exit', dataDir);
  // Own process group: Ctrl+C reaches only this script, which forwards exactly one
  // signal. A second signal within firebase would skip its export.
  const child = spawnFn('firebase', args, { stdio: 'inherit', env: emulatorEnv(), detached: true });
  let exited = false;
  const exitCode = new Promise((resolve) => {
    child.once('error', (e) => (err(`Could not start firebase: ${e.message}`), exited = true, resolve(1)));
    child.once('exit', (code, signal) => (exited = true, resolve(code === null ? (signal ? 0 : 1) : code)));
  });

  let stopping = false;
  const stop = (signal = 'SIGTERM') => {
    if (exited || stopping) return;
    stopping = true;
    child.kill(signal);
    const t = setTimeout(() => !exited && child.kill('SIGKILL'), killAfterMs);
    t.unref();
  };
  const onSigint = () => stop('SIGINT');
  const onSigterm = () => stop('SIGTERM');
  process.on('SIGINT', onSigint);
  process.on('SIGTERM', onSigterm);

  const waiting = new AbortController();
  try {
    await Promise.race([
      waitForPorts(READY_PORTS, { isOpen, signal: waiting.signal, ...waitOptions }),
      exitCode.then((c) => {
        throw new Error(`Emulator exited before it was ready (code ${c})`);
      }),
    ]);
    const { created, existing } = await seedFn();
    log(`Seeded tester: ${created} created, ${existing} already present. Emulators running, Ctrl+C to stop.`);
  } catch (e) {
    err(e.message);
    stop('SIGTERM');
    await exitCode;
    return 1;
  } finally {
    waiting.abort();
    process.off('SIGINT', onSigint);
    process.off('SIGTERM', onSigterm);
  }

  // Signals during the long-running phase also stop the child.
  process.on('SIGINT', onSigint);
  process.on('SIGTERM', onSigterm);
  return exitCode;
}

if (require.main === module) {
  run().then((code) => process.exit(code));
}

module.exports = { busyPorts, waitForPorts, emulatorEnv, run, PORTS, DATA_DIR, KILL_AFTER_MS };
