# ZMEN Architecture

> Screening support only. Not a diagnosis. Every result surface in the app must
> carry that disclaimer.

## 1. Why this shape

The original ZMEN was three separate repositories:

| Repo | State when imported |
|---|---|
| `Zmen-Mobile` | Expo/React Native. 23 screens, real design system, **all data mocked** |
| `Zmen-Backend-Server` | FastAPI AI server. pH + sperm count + ONNX classifier. Real, working |
| `Zmen_Backend` | Core API (FastAPI + MongoDB). **Empty repo — documentation only** |

This monorepo keeps all of it in one place with history intact (both non-empty
repos were imported via `git subtree`, so their original commits are in
`git log`). The core backend never existed as code, so there is nothing to port
there — only a specification, which is preserved in
`docs/legacy-backend-core-spec.md` and is the source of truth for the Firestore
schema and scoring rules.

## 2. Target stack

```text
┌──────────────────────────────────────────────┐
│  Flutter app  (apps/mobile)                  │
│  Riverpod · go_router · camera               │
└───────┬──────────────────────────┬───────────┘
        │                          │
        │ Firebase SDK             │ HTTPS + Firebase ID token
        ▼                          ▼
┌───────────────────────┐  ┌───────────────────────────────┐
│ Firebase (Spark/free) │  │ ZMEN AI Server                │
│ • Auth (email/pw)     │  │ (services/ai-server, FastAPI) │
│ • Firestore           │  │ • TFLite sperm detector       │
│   – assessments       │  │ • OpenCV/SciPy pH bands       │
│   – history timeline  │  │ • ONNX random forest          │
│   – care content      │  │ • Gemini chat proxy           │
└───────────────────────┘  └───────────────────────────────┘
```

**Firebase is the backend.** It replaces the entire MongoDB core server: Auth
replaces the JWT/bcrypt module, Firestore replaces the five collections, and
security rules replace the per-route ownership checks.

**The AI server stays Python** because the models cannot move. The TFLite
detector, the ONNX random forest and the OpenCV/SciPy colour pipelines have no
Dart or JavaScript equivalent, and rewriting them would invalidate the trained
artefacts. It is a stateless inference box: it holds no data and owns no users.

## 3. The zero-cost constraint

This project must cost nothing, including no credit card on file. That rules
out two things people normally reach for:

- **Cloud Functions and Cloud Run require the Blaze plan**, which requires a
  card even though the free tier would cover this workload. Not used.
- **Cloud Storage for Firebase requires Blaze** on projects created after
  October 2024. Not used.

What we use instead:

| Need | Choice | Why it is free |
|---|---|---|
| Auth + database | Firebase **Spark** plan | 50k reads/20k writes per day, no card |
| AI inference host | **Hugging Face Spaces**, free CPU | No card. Sleeps when idle, wakes on request |
| Chatbot LLM | **Gemini API free tier** (AI Studio key) | Rate-limited but free, no card |
| Dev tunnel | **ngrok free** | Already used by the original server |

### Scan images are never stored

Because there is no Cloud Storage, scan images go straight from the phone to the
AI server in memory, and only the *derived result* is written to Firestore. The
refactored services decode from bytes and never touch disk.

This started as a cost constraint and turned out to be the better design — the
legacy AI spec independently recommends "avoid storing raw medical images longer
than required".

### What the free tier actually costs you

Be honest about the trade-offs in your writeup:

- **Cold starts.** A sleeping Space loading TensorFlow takes roughly 30-60s to
  answer its first request. Call `GET /health` when the user opens a scan screen
  to wake it early, and show a warming state.
- **Gemini rate limits.** Free-tier requests per minute are low. Fine for a demo,
  not for a class of 40 hammering it at once.
- **Firestore daily quotas.** Ample here, but a runaway listener can burn them.

## 4. Repository layout

```text
zmen/
├── apps/mobile/          Flutter app (the deliverable)
├── services/ai-server/   FastAPI inference service
├── firebase/             Firestore rules, indexes, emulator config
├── legacy/               Imported originals, kept for reference
│   └── mobile-react-native/
└── docs/
    ├── ARCHITECTURE.md            this file
    ├── FIRESTORE_SCHEMA.md        collections, documents, indexes
    ├── SCORING.md                 every scoring rule, and what is unvalidated
    ├── USER_FLOWS.md              screen-by-screen flows
    ├── SETUP.md                   getting it running
    ├── ROADMAP.md                 phased build plan
    ├── legacy-ai-server-spec.md   original AI docs (908 lines)
    └── legacy-backend-core-spec.md original core docs (1471 lines)
```

`legacy/` is reference material, not a build target. Port from it, then delete
it once the Flutter app reaches parity.

## 5. Boundaries

**The app owns** presentation, questionnaire scoring (pure Dart, testable, no
network), Firestore reads and writes, and camera capture.

**Firebase owns** identity, persistence and access control. Ownership is
structural: everything lives under `/users/{uid}/…`, so a query cannot span
users even by mistake.

**The AI server owns** inference only. It verifies the caller's Firebase ID
token, runs a model, and returns a result. It never writes to Firestore — the
app does that, so there is exactly one writer and the security rules are the
only thing standing between a user and their data.

### Why questionnaire scoring lives in the app

The URO questionnaire score is deterministic arithmetic over six answers. Putting
it in Dart means it is unit-tested (`test/widget_test.dart`), works offline, and
costs no quota. The *model* inference cannot move, but this can, and should.

## 6. Known gaps inherited from the original

1. **The URO strip analyser does not exist.** The legacy AI spec describes a
   10-pad colorimetric pipeline in detail — LAB colour matching, per-pad
   confidence, UTI pattern flags — but there is no such code in the AI server.
   Only pH, sperm count and the classifier were ever built. This is the single
   largest piece of unbuilt work; see `docs/ROADMAP.md`.
2. **Questionnaire weights are unvalidated.** See `docs/SCORING.md`.
3. **Motility and image-derived viscosity are unimplemented.** Viscosity is
   entered by hand. The legacy spec lists both as desired but absent.
4. **The pH threshold tree is uncalibrated magic numbers.** It was tuned against
   one specific brand of litmus strip under unknown lighting.
