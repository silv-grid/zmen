# ZMEN

Men's health screening app. Elective 3 — Mobile Development.

> **Screening support only. Not a diagnosis.**

Two flows: **ZMEN URO** (urinary symptom assessment + urine strip analysis) and
**ZMEN PRO** (semen analysis — pH, sperm concentration, viscosity → risk
classification), plus history, care content and an assistant.

## Stack

| Layer | Technology |
|---|---|
| App | Flutter |
| Auth · Database | Firebase (Spark — free, no card) |
| AI inference | Python FastAPI · TFLite · ONNX · OpenCV |
| Assistant | Gemini free tier, proxied server-side |

Everything is chosen to run at **zero cost with no credit card**. See
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §3 for what that rules out and why.

## Layout

```text
apps/mobile/          Flutter app — the deliverable
services/ai-server/   FastAPI inference service
firebase/             Firestore rules, indexes, emulator config
legacy/               The original Expo app, imported with history
docs/                 Architecture, schema, scoring, flows, roadmap
```

Both original repos were imported with `git subtree`, so `git log` contains
their full history.

## Start here

1. [`docs/SETUP.md`](docs/SETUP.md) — get it running
2. [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — how it fits together
3. [`docs/ROADMAP.md`](docs/ROADMAP.md) — what to build next

## Status

Phase 0 complete: monorepo, refactored AI server, design system, URO scoring
engine with tests, Firestore rules, docs. The Flutter app is a scaffold — flows
start at Phase 1.

**Known gap:** the URO strip analyser described in the legacy docs was never
built, and needs the physical kit's reference colour chart before it can be.
See [`docs/ROADMAP.md`](docs/ROADMAP.md) Phase 5.

## Verify

```bash
cd apps/mobile      && flutter analyze && flutter test
cd services/ai-server && python -m compileall app main.py
```
