# Setup

## Prerequisites

| Tool | Version | Notes |
|---|---|---|
| Flutter | 3.x stable | `flutter doctor` should be clean for Android |
| Python | **3.11** | Not 3.12+. TensorFlow 2.18 has no wheels above 3.11 |
| Node.js | 18+ | Only for the Firebase CLI and the rules tests. Installed with nvm in native WSL |
| Firebase CLI | latest | `npm i -g firebase-tools` |
| Java | 21 | Only for the Firebase Emulator Suite |
| FlutterFire CLI | latest | `dart pub global activate flutterfire_cli` |

`npm`, `firebase` and `ANDROID_HOME` are set up in `~/.bashrc`, so they resolve
only in interactive shells.
From a script or a non-interactive shell, run them as `bash -ic '<command>'`.

> Your machine's Python 3.14 **cannot install TensorFlow**. Install 3.11
> alongside it and point the AI server's venv at that.

## 1. Firebase project (Spark plan — free, no card)

1. Create a project at <https://console.firebase.google.com>.
2. **Stay on the Spark plan.** Nothing here needs Blaze.
3. Enable **Authentication → Email/Password**.
4. Create a **Firestore database** in production mode.
5. Register an Android app; package name `health.zmen.zmen_mobile`.

Then wire the app up:

```bash
cd apps/mobile
flutterfire configure --platforms=android
```

This writes `android/app/google-services.json` (gitignored; you can also just
place the file there). Every teammate generates their own.
To run a debug or profile build on a phone against the dev project `zmen-live` (never production), follow [Real Firebase on a phone](REAL_FIREBASE.md).

`flutter pub get`, `flutter analyze` and `flutter test` need nothing from this
step. Building or running on a device or emulator does: the
`com.google.gms.google-services` Gradle plugin is applied in
`android/app/build.gradle.kts`, so a missing `google-services.json` fails the
Gradle build, even in emulator mode. Without it in a running app,
`Firebase.initializeApp` fails and the app shows "Firebase not connected".

Deploy the rules and indexes:

```bash
cd firebase
firebase deploy --only firestore:rules,firestore:indexes
```

## 2. AI server, locally

```bash
cd services/ai-server
py -3.11 -m venv .venv
source .venv/Scripts/activate      # Git Bash on Windows
pip install -r requirements.txt
cp .env.example .env               # set API_KEY to a long random string
python main.py
```

Docs at <http://127.0.0.1:8000/docs>, health at `/health`.

For a phone on another network, set `ENABLE_NGROK=true` and supply
`NGROK_AUTH_TOKEN` in `.env`.

### The API key

Every `/zmen-pro/*` route requires an `X-API-Key` header matching `API_KEY`
in `.env`. There are no per-user accounts on the AI server side — auth for
the app itself is Firebase Auth; this key is abuse prevention for the public
free-tier host, not authentication (`docs/ARCHITECTURE.md` §5).

To bypass while testing with curl: set `REQUIRE_API_KEY=false` in `.env`.
**Never deploy with that false.**

## 3. Deploying the AI server free (Hugging Face Spaces)

1. Create a Space → SDK **Docker** → hardware **CPU basic (free)**.
2. Push `services/ai-server/` to it. The `Dockerfile` is already there and
   targets `python:3.11-slim` on port 7860.
3. Add `API_KEY` as a **Repository secret**.
4. Note the Space URL for the Flutter app's `AI_SERVER_URL`.

## 4. Flutter app

```bash
cd apps/mobile
flutter pub get
flutter run \
  --dart-define=AI_SERVER_URL=https://your-space.hf.space \
  --dart-define=AI_SERVER_API_KEY=<the same API_KEY as the server>
```

`AI_SERVER_URL` is read at build time (`String.fromEnvironment`), so changing
it needs a new build, not a restart.
A release build must point at an `https://` URL, because the app sends test
photos to it.
No code enforces that, so check it when building a release.

Against a local server instead of a Space:

```bash
flutter run \
  --dart-define=AI_SERVER_URL=http://10.0.2.2:8000 \
  --dart-define=AI_SERVER_API_KEY=<your local API_KEY>
```

(`10.0.2.2` is the Android emulator's alias for the host machine's
`localhost`; use your LAN IP for a physical device.)
### Map and facility data: no keys

Find a Hospital and Call a Doctor need no API key and no account.
The map is `flutter_map` drawing OpenStreetMap raster tiles from
`https://tile.openstreetmap.org`.
Facility data comes from the public Overpass API
(`https://overpass-api.de/api/interpreter`), queried live and never stored.
Both are keyless.
Respect the OSM tile usage policy: the app sends the user agent
`health.zmen.zmen_mobile` and shows the "© OpenStreetMap contributors"
attribution.
Details: `docs/contracts/hospitals.md`.

### Permissions

The app requests: **camera** (PRO scans), **location** (Find a Hospital and
Call a Doctor), **internet** (all network calls).
Android declares `INTERNET`, `CAMERA`, `ACCESS_FINE_LOCATION` and
`ACCESS_COARSE_LOCATION` in `android/app/src/main/AndroidManifest.xml`.
The target platform is Android only.
The iOS usage strings (`NSCameraUsageDescription`,
`NSPhotoLibraryUsageDescription`, `NSLocationWhenInUseUsageDescription` in
`ios/Runner/Info.plist`) are still there, but no iOS build has been run.
Location is optional: without it the app still works, see
`docs/USER_FLOWS.md` Flow 4.

## Verifying

```bash
cd apps/mobile         && flutter analyze && flutter test
cd services/ai-server  && python -m pytest
```

A fresh clone analyzes and tests without `lib/firebase_options.dart` or
`google-services.json`.
`firebase_options.dart` is gitignored and the app never imports it, because
Firebase starts from the native Android config.

`scripts/verify.sh` (from the repo root) is the single pass/fail command.
It runs `flutter analyze`, `flutter test`, the rules tests in `firebase/test`
and the integration tests, and prints PASS, FAIL or SKIP for each step.
The rules and integration steps are SKIPped when the emulator is not running.
A SKIP is a warning, not a pass.
It exits 1 when any step FAILs.

Render the screen PNGs used to review layout without a device:

```bash
cd apps/mobile
flutter test test/screens_golden_test.dart --update-goldens --run-skipped
# writes test/goldens/*.png
```

### What runs without TensorFlow

`pytest` passes on any Python 3.11+, including versions TensorFlow does not
support: the pH pipeline and the ONNX classifier are exercised for real, and
the TFLite detector is covered only for its failure path. Models load lazily,
so the server starts and `/health` answers even when one cannot load —
reporting which, and why:

```json
{"status": "degraded",
 "models": {"sperm_detector": "... No module named 'tensorflow'",
            "risk_classifier": "ready"}}
```

A route whose model is missing returns **503**, not 500 — the request was
fine, the dependency is not.

### Why a lightweight TFLite runtime is not enough

`ai-edge-litert` and `tflite-runtime` install on any modern Python and look
like a way around TensorFlow's 3.11 ceiling. They are not:
`sperm_detect_version1.tflite` was converted with **Select TensorFlow ops**, so
loading it under a builtin-only interpreter fails at the first node:

```
Select TensorFlow op(s), included in the given model, is(are) not supported by
this interpreter ... Node number 0 (FlexTensorListReserve) failed to prepare.
```

Running the detector needs the Flex delegate, which means full TensorFlow and
therefore Python 3.11. The Dockerfile already targets `python:3.11-slim`, so
the Hugging Face Space is unaffected — this only bites when running the server
on a newer local Python. The same applies to any future on-device port: an
Android build would need `org.tensorflow:tensorflow-lite-select-tf-ops`.

## Firebase emulator

All development and test work runs against the Emulator Suite (Auth 9099,
Firestore 8080, UI 4000), never against the production project `zmen-fc15b`.
It needs Java 21 and the native WSL `firebase` CLI. In a non-interactive shell
run the CLI as `bash -ic '<command>'`, because `firebase` and `npm` are only on
the PATH of interactive shells.

**Always pass a `demo-` project ID.** The Firebase CLI keeps `demo-*` projects
fully offline, so nothing can reach `zmen-fc15b`.

```bash
cd firebase
JAVA_TOOL_OPTIONS=-Xmx512m firebase emulators:start --project demo-zmen --only auth,firestore
```

`JAVA_TOOL_OPTIONS=-Xmx512m` caps the JVM heap, which matters on a 7 GB WSL
machine.
Ports come from `firebase/firebase.json`: Auth 9099, Firestore 8080, UI 4000.

For a one-shot run that always shuts the emulators down (tests, CI):

```bash
cd firebase
firebase emulators:exec --project demo-zmen --only auth,firestore "<command>"
```

`scripts/verify.sh` probes ports 8080 and 9099 on localhost and runs its
emulator steps only when both answer.
The rules tests alone: `cd firebase && npm test`.

### Seeded test user

The app has no fake data of its own. To see History, Home trends and reports
populated, start the emulator with one seeded test account:

```bash
cd firebase
npm run dev
```

`npm run dev` (`firebase/scripts/dev.js`) starts the Auth and Firestore
emulators for `demo-zmen` with the JVM heap capped, seeds the tester once they
answer, and stays in the foreground.
Ctrl+C (or SIGTERM) stops everything and saves the emulator data to
`firebase/emulator-data/` (gitignored); the next `npm run dev` imports it, so
profile edits (name, age, address, avatar), new accounts and new reports
survive a restart.
Stop it with Ctrl+C. Closing the terminal or killing the process hard skips the
save, and the changes since the last clean stop are lost.
The first start (no saved data) seeds the tester; later starts never overwrite
an existing tester or profile.
To start empty again, run `npm run dev -- --fresh` (deletes
`firebase/emulator-data/` first) or delete that folder.
It refuses to start when port 9099, 8080 or 4000 is already in use, and it
never seeds an emulator it did not start.
From a non-interactive shell use `bash -ic 'cd firebase && npm run dev'`.

To seed an emulator you started yourself, run `npm run seed`
(`firebase/seed/seed-test-user.js`; `bash -ic 'cd firebase && npm run seed'`
from a non-interactive shell).

Credentials (**emulator-only**, meaningless anywhere else):
`tester@zmen.test` / `zmen-test-123`, UID `seed-test-user`, email verified.

It creates the `/users/{uid}` profile, 6 `history` entries over about 5 weeks
(including a pH 8.1 outlier, one skipped viscosity, one BPH result) and the 6
matching `pro_assessments`. Documents use fixed IDs and are created through
the user's own ID token, so `firestore.rules` apply. Running it again is safe:
existing documents are never overwritten ("0 created, 13 already present").
The script refuses any host that is not localhost and any project other than
`demo-zmen`. If the tester and its profile already exist, the script changes
nothing (a renamed profile keeps its name). To start over, run
`npm run dev -- --fresh`, or clear the emulator data (Emulator UI).
Fixtures are in `firebase/seed/fixtures.js`.

### Pointing the app at the emulator

```bash
cd apps/mobile
# Android emulator (10.0.2.2 is the host's localhost)
flutter run --dart-define=USE_FIREBASE_EMULATOR=true

# Physical device: forward the ports over USB, then use localhost
adb reverse tcp:8080 tcp:8080
adb reverse tcp:9099 tcp:9099
flutter run --dart-define=USE_FIREBASE_EMULATOR=true \
  --dart-define=FIREBASE_EMULATOR_HOST=localhost
```

`FirebaseEmulatorConfig` (`lib/data/services/firebase_emulator.dart`) handles
the flag:

- A fresh clone analyzes and tests with no Firebase files. Running the app on
  Android still needs `android/app/google-services.json` (section 1) because
  the Gradle plugin requires it, even in emulator mode.
- In emulator mode the app starts Firebase with dummy `demo-zmen` options.
- Auth and Firestore are redirected to the emulator before any other Firebase
  call. `FirebaseStatus.ensureInitialised` runs first in `main()`.
- Release and profile builds ignore the flag.
- If the redirect fails, the app stays in the "Firebase not connected" state.
  It does not fall back to production.
- After a hot restart the Firestore instance may refuse new emulator settings.
  Do a full stop and run again.

### Native default app on Android

Debug builds do not auto-initialize Firebase natively: the debug manifest
removes `FirebaseInitProvider`, so emulator mode creates `[DEFAULT]` as
`demo-zmen` from Dart.
Emulator mode refuses to start if the default app is any other project, so it
can never read or write `zmen-fc15b`.
Check on a device with the flag set: the seeded history shows in the app, and
the emulator UI at <http://localhost:4000> shows the data under `demo-zmen`.

## Secrets — never commit

`firebase_options.dart` (if you generate one), `.env`, `google-services.json`, any `API_KEY` or
ngrok token. All covered by `.gitignore`; check `git status` before every
commit.
