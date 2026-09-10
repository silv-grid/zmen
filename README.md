# ZMEN

Men's fertility screening app. Elective 3 — Mobile Development.

> **Screening support only. Not a diagnosis.**

**ZMEN PRO**: semen analysis — pH strip scan, sperm concentration scan,
manual viscosity entry → AI risk classification (Normal / BPH), with
WHO-referenced per-metric status. This build focuses on that one flow — see
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §1 for why.

## Stack

| Layer | Technology |
|---|---|
| App | Flutter, no accounts, no local persistence |
| AI inference | Python FastAPI · TFLite · ONNX · OpenCV |

Runs at **zero cost with no credit card**. See
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §3.

## Layout

```text
apps/mobile/          Flutter app — the deliverable
services/ai-server/   FastAPI inference service
legacy/               The original Expo app, imported with history
docs/                 Architecture, scoring, flow, setup, roadmap
```

The original two non-empty repos (`Zmen-Mobile`, `Zmen-Backend-Server`) were
imported via `git subtree`, so `git log` contains their full history. A third
repo, `Zmen_Backend`, was empty — it never became code, only documentation,
preserved at `docs/legacy-backend-core-spec.md`.

## Start here

1. [`docs/SETUP.md`](docs/SETUP.md) — get it running
2. [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — how it fits together and why URO/Care/History/Chat are out of scope
3. [`docs/USER_FLOWS.md`](docs/USER_FLOWS.md) — the PRO screen flow
4. [`docs/SCORING.md`](docs/SCORING.md) — every threshold and reference range, and what's unvalidated

## Status

Four PRO screens, working end to end against the refactored AI server: real
camera capture, real network calls, real WHO reference ranges — replacing the
legacy prototype's mocked camera and invented scoring math.

## Verify

```bash
cd apps/mobile        && flutter analyze && flutter test
cd services/ai-server && python -m compileall app main.py
```
