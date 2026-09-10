# ZMEN Architecture

> Screening support only. Not a diagnosis. Every result surface in the app must
> carry that disclaimer.

## 1. Scope

This build is deliberately narrow: **ZMEN PRO only** — the male fertility
screening flow (pH strip scan → semen scan → viscosity → risk classification).
That is the one part of the original product with real, working AI behind it.

The original three repositories, and what came of each:

| Repo | State when imported | What happened to it |
|---|---|---|
| `Zmen-Mobile` | Expo/React Native, 23 screens across URO/PRO/Care/History/Chat, **all data mocked** | PRO screens rebuilt in Flutter with real network calls. Everything else dropped |
| `Zmen-Backend-Server` | FastAPI AI server: pH + sperm count + ONNX classifier. Real, working | Kept and refactored |
| `Zmen_Backend` | **Empty repo — zero commits.** Core API existed only as a 1,471-line spec | Dropped along with it. There was no database, no auth, no history to port — Firebase never entered this build |

URO, Care content, History, Chatbot and user accounts are **out of scope**.
They existed in the original only as unwired UI or as documentation for a
backend that was never written. Building them now would mean building an app
around features with no working AI or data behind them.

## 2. Stack

```text
┌────────────────────────────┐
│  Flutter app (apps/mobile)  │
│  4 screens, no accounts     │
└──────────────┬──────────────┘
               │ HTTPS + shared API key header
               ▼
┌──────────────────────────────────┐
│  ZMEN AI Server                  │
│  (services/ai-server, FastAPI)   │
│  • TFLite sperm detector         │
│  • OpenCV/SciPy pH bands         │
│  • ONNX random forest classifier │
└──────────────────────────────────┘
```

No backend, no database, no accounts. The app is a client for one inference
service. State lives only for the duration of the PRO flow (in memory,
screen to screen) and is discarded when it finishes — there is nowhere to
persist a result even if you wanted to, since there is no Firestore. If a
History feature returns later, it needs a data layer added deliberately, not
inherited from this build.

## 3. Zero-cost constraint

No credit card, ever. That is why there is no Firebase Blaze, no Cloud
Functions, no Cloud Run in this design — all three require a card even though
their free tiers would cover this workload.

| Need | Choice | Why it is free |
|---|---|---|
| AI inference host | **Hugging Face Spaces**, free CPU | No card. Sleeps when idle, wakes on request |
| Dev tunnel | **ngrok free** | Already used by the original server |

### Scan images are never stored

There is no Firestore and no Cloud Storage. Images go from the phone straight
to the AI server in memory; the server decodes from bytes and never writes to
disk. Only the derived numbers (pH value, concentration, classification) ever
leave the AI server, and they go back to the phone, not to any database.

### What the free tier costs you

- **Cold starts.** A sleeping Space loading TensorFlow takes ~30-60s to answer
  its first request. The app calls `GET /health` when the pH scan screen opens
  so it wakes while the user positions the strip.
- No accounts means no rate limiting per user — see the API key note below.

## 4. Repository layout

```text
zmen/
├── apps/mobile/          Flutter app (the deliverable) — PRO flow only
├── services/ai-server/   FastAPI inference service
├── legacy/               Imported originals, kept for reference
│   └── mobile-react-native/
└── docs/
    ├── ARCHITECTURE.md            this file
    ├── SCORING.md                 every scoring/reference rule, validation status
    ├── USER_FLOWS.md              the PRO screen flow
    ├── SETUP.md                   getting it running
    ├── ROADMAP.md                 phased build plan
    ├── legacy-ai-server-spec.md   original AI docs (908 lines, URO+PRO)
    └── legacy-backend-core-spec.md original core docs (1471 lines, never built)
```

`legacy/` is reference material only — the design system and the four PRO
screens were ported from it. Delete it once nothing in `apps/mobile` still
needs the visual reference.

## 5. Boundaries

**The app owns** presentation, camera capture, calling the AI server, and
showing the result. It holds no persistent state.

**The AI server owns** inference only. It checks a shared API key (see below),
runs a model, returns a result, and remembers nothing between requests.

### Why a shared API key instead of Firebase Auth

There are no user accounts, so there is nothing to authenticate *as*. But the
server is a public URL on a free host, and open inference endpoints get
scraped or abused. `API_KEY` is a single secret compiled into the Flutter
build and sent as an `X-API-Key` header — abuse prevention, not
authentication. Anyone who decompiles the app has the key; that is an accepted
limitation of a free, accountless demo, not a security boundary for real
patient data. If this app ever handles real users, that changes everything
about this document.

## 6. Known gaps inherited from the original

1. **The URO strip analyser does not exist** and is out of scope for this
   build entirely — see §1.
2. **Motility and image-derived viscosity are unimplemented** in the original
   and stay that way. Viscosity is entered by hand.
3. **The pH threshold tree is uncalibrated magic numbers**, preserved as-is
   from the original `pHLevel.py`. See `docs/SCORING.md`.
4. **The concentration formula has an inherited bug** — see `docs/SCORING.md` §2.
