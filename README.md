# ZMEN

Men's health screening app. Elective 3 — Mobile Development.

> **Screening support only. Not a diagnosis.**

**ZMEN PRO**: semen analysis — pH strip scan, sperm concentration scan,
manual viscosity entry → AI risk classification, with WHO-referenced
per-metric status. Around it: accounts, a synced history, settings, and a
live nearby-urologist/hospital finder. See
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §1 for what's in scope and why.

## Stack

| Layer | Technology |
|---|---|
| App | Flutter |
| Auth · Database | Firebase (Spark — free, no card) |
| AI inference | Python FastAPI · TFLite · ONNX · OpenCV |
| Nearby care | OpenStreetMap Overpass API (free, keyless) |

Runs at **zero cost with no credit card**. See
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §3.

## Layout

```text
apps/mobile/          Flutter app — the deliverable
services/ai-server/   FastAPI inference service
firebase/             Firestore rules, indexes, emulator config
legacy/               The original Expo app, imported with history
docs/                 Architecture, schema, scoring, flows, roadmap
```

The original two non-empty repos (`Zmen-Mobile`, `Zmen-Backend-Server`) were
imported via `git subtree`, so `git log` contains their full history. A third
repo, `Zmen_Backend`, was empty — it never became code, only documentation,
preserved at `docs/legacy-backend-core-spec.md`.

## Start here

1. [`docs/SETUP.md`](docs/SETUP.md) — get it running
2. [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — how it fits together
3. [`docs/USER_FLOWS.md`](docs/USER_FLOWS.md) — every screen, real vs. mocked in the legacy app
4. [`docs/ROADMAP.md`](docs/ROADMAP.md) — what's left

## Status

The app is rebuilt to match the team's FlutterFlow design: a five-slot
navigation bar (Home · History · Test · Maps · Settings), the three-phase test
flow, the ZMEN Analysis Report, history, account settings, help, and legal
pages. `flutter analyze` is clean and 26 tests pass; the AI server passes 51.

**The AI pipelines are verified working** — the pH reader and the ONNX
classifier are exercised end-to-end over HTTP in `services/ai-server/tests`.
The TFLite sperm detector cannot run locally because TensorFlow publishes no
wheels for Python 3.12+; the server reports it as degraded rather than
failing to start.

**Not yet wired to a real Firebase project** — `firebase_options.dart` is a
placeholder until `flutterfire configure` is run (`docs/SETUP.md` §1). Until
then the app still launches and runs the test flow; it just cannot sign in or
save results.

**Known gap:** the URO strip analyser described in the legacy docs was never
built and is out of scope for this build — see
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §1.

## Verify

```bash
cd apps/mobile        && flutter analyze && flutter test
cd services/ai-server && python -m pytest
```
