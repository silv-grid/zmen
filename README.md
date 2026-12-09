# ZMEN

Men's prostate and fertility screening, built for Elective 3 — Mobile
Development.

ZMEN turns an at-home testing kit into a guided three-phase test: photograph a
pH strip, photograph a semen sample under a USB microscope, enter viscosity,
and get a risk classification from models running on a small inference server.

> **Screening support only. Not a diagnosis.** Results come from models that
> have not been clinically validated and should never replace a clinician.

---

## Contents

- [Recent changes](#recent-changes)
- [Every screen](#every-screen)
- [How a test works](#how-a-test-works)
- [Architecture](#architecture)
- [Built to cost nothing](#built-to-cost-nothing)
- [Repository layout](#repository-layout)
- [Getting it running](#getting-it-running)
- [Testing and verification](#testing-and-verification)
- [The models](#the-models)
- [Design system](#design-system)
- [Status and known limits](#status-and-known-limits)

---

## Every screen

All screenshots are rendered from the widget tests, so they cannot drift away
from the code. Regenerate them with:

```bash
cd apps/mobile
flutter test test/screens_golden_test.dart --update-goldens --run-skipped
```

### Getting in

| Sign in | Sign up | Verify email |
|:--:|:--:|:--:|
| <img src="docs/screenshots/login.png?v=2" width="230" alt="Sign in screen: ZMEN wordmark above email and password fields, a Log In button, and a Sign Up link"> | <img src="docs/screenshots/signup.png?v=2" width="230" alt="Sign up screen with username, email, password and confirm password fields"> | <img src="docs/screenshots/verify_email.png?v=2" width="230" alt="Verify your email screen with Open my email app, Resend email and Sign out options, and no waiting spinner"> |

Email verification is not cosmetic: the Firestore rules require a verified
address before any result can be written, so an unverified account genuinely
cannot complete a test.

The verify screen no longer shows a "Waiting for verification" spinner or
text. It now tells the user to open the link in their email, with resend and
sign-out actions (ELE-141).

### Home and history

| Home | History | A past report |
|:--:|:--:|:--:|
| <img src="docs/screenshots/shell_home.png?v=2" width="230" alt="Home screen with a greeting, a Start a Test Now card, a Previous Tests preview, and the five-slot navigation bar"> | <img src="docs/screenshots/history.png?v=2" width="230" alt="History screen grouped into Zmen Mobile App Results and Zmen Device Kit Results"> | <img src="docs/screenshots/result_normal.png?v=2" width="230" alt="ZMEN Analysis Report showing sperm count, viscosity, pH and a Normal diagnosis"> |

Home shows the four most recent results; History shows twenty. Tapping any row
reopens that test's full report, dated when it was taken. The device-kit
section shows its empty state rather than hiding, because no hardware sync
exists yet and pretending otherwise would be dishonest.

### The test

| Reminders | Phase one — pH | Phase two — semen |
|:--:|:--:|:--:|
| <img src="docs/screenshots/start_test.png?v=2" width="230" alt="Before You Begin: four pre-test protocol cards (abstinence window, clean collection, liquefaction time, lighting) and a confirm checkbox"> | <img src="docs/screenshots/ph_test.png?v=2" width="230" alt="Phase one pH testing with an explainer and a capture button"> | <img src="docs/screenshots/semen_test.png?v=2" width="230" alt="Phase two semen image processing with an explainer and a capture button"> |

| Phase three — viscosity | Normal result | BPH result |
|:--:|:--:|:--:|
| <img src="docs/screenshots/viscosity.png?v=2" width="230" alt="Phase three viscosity with a slider and a skip option"> | <img src="docs/screenshots/result_normal.png?v=2" width="230" alt="Report with a Normal diagnosis"> | <img src="docs/screenshots/result_bph.png?v=2" width="230" alt="Report with a BPH diagnosis and abnormal metrics"> |

### Care and settings

| Call a doctor | Find a hospital | Account settings |
|:--:|:--:|:--:|
| <img src="docs/screenshots/call_doctor.png?v=2" width="230" alt="Call a Doctor screen with call and find-a-hospital actions above a disclaimer"> | <img src="docs/screenshots/maps.png?v=2" width="230" alt="Nearby Care showing the location permission required state with a Try Again button"> | <img src="docs/screenshots/account.png?v=2" width="230" alt="Account Settings with a profile card and links to privacy, terms, help and log out"> |

| Edit profile | Help and guides | Privacy |
|:--:|:--:|:--:|
| <img src="docs/screenshots/edit_profile.png?v=2" width="230" alt="Edit Profile with username, age and address fields"> | <img src="docs/screenshots/help.png?v=2" width="230" alt="Help and Guides with a featured video and a tutorial list"> | <img src="docs/screenshots/privacy.png?v=2" width="230" alt="Privacy page describing what the app collects"> |

[Terms](docs/screenshots/terms.png) is in the same place.

The Maps shot above is the permission-refused state on purpose — it is the one
users actually hit when they decline the prompt, and the recovery path matters
more than a happy-path map.

---

## Recent changes

- **One-result trend cards (ELE-140):** a trend card with a single result shows
  a first-result note instead of a one-dot chart.
- **Verify email (ELE-141):** the waiting spinner and text are removed. See
  the screenshot above.
- **Firebase dev project (ELE-127):** `firebase.json` records `zmen-live` as the
  configured dev project.
- **Phone testing setup:** emulator phone config and a `connect-phone.ps1`
  script that copies the AI test images onto the device.
- **QA tests:** added for the Verify Email change and the trend-card note.

The screenshots above were regenerated from the current code. Trend cards have
no golden screenshot yet, so the one-result note is described here, not shown.

---

## How a test works

```text
Home ─ "Start a Test Now" ─┐          the flow is pushed over the shell, so a
                           │          stray tab tap cannot abandon it midway
                           ▼
  Reminders ──▶ pH ──▶ Semen ──▶ Viscosity ──▶ Saving ──▶ Report
                │        │          (optional)      │
                │        │                          └─ one atomic write:
                ▼        ▼                             the assessment and its
        POST /detect-ph  POST /sperm-count             history row together
                                    │
                                    ▼
                          POST /predict → Normal | BPH
```

| Phase | Input | How it is read |
|---|---|---|
| One | Litmus strip photo | OpenCV + SciPy: four band hues through a threshold tree |
| Two | Microscopy photo | TFLite object detector; detections become a concentration |
| Three | Slider, **optional** | Entered by hand — no model estimates viscosity |

All three feed an ONNX random forest returning `Normal` or `BPH`. The measured
values are *also* checked against WHO 2021 reference ranges independently of
the model, so a passing classification with an out-of-range value is still
visible. Full detail and validation status in [`docs/SCORING.md`](docs/SCORING.md).

Results carry forward between phases, so a failure at the viscosity step never
costs the two scans already taken. Skipping viscosity records it as blank
rather than zero — a stored `0` would be indistinguishable from a real reading
when the report is reopened later.

---

## Architecture

```text
┌─────────────────────────────┐
│  Flutter app                │   Home · History · Test · Maps · Settings
└───┬──────────┬───────────┬──┘
    │ Firebase │ HTTPS     │ HTTPS (no key)
    ▼          ▼           ▼
┌────────┐ ┌──────────┐ ┌──────────────┐
│Firebase│ │ZMEN AI   │ │OpenStreetMap │
│Spark   │ │server    │ │Overpass      │
│Auth +  │ │FastAPI   │ │hospitals and │
│results │ │TFLite,   │ │urologists    │
│        │ │ONNX, CV  │ │near you      │
└────────┘ └──────────┘ └──────────────┘
```

Three backends, each with one job:

- **Firebase** owns identity and the two collections that must persist. Every
  record lives under `/users/{uid}/…`, so ownership is structural — a query
  cannot span users even by mistake. Assessments are append-only.
- **The AI server** is stateless and never touches the database. The app is the
  only writer, which keeps the security rules the single thing standing
  between a user and their data.
- **Overpass** is queried live and stores nothing.

**Scan photos are never stored.** They reach the AI server in memory, are
analysed, and discarded; only the resulting numbers are saved. That began as a
cost constraint and turned out to be the better design for medical images.

More in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md),
[`docs/FIRESTORE_SCHEMA.md`](docs/FIRESTORE_SCHEMA.md) and
[`docs/USER_FLOWS.md`](docs/USER_FLOWS.md).

---

## Built to cost nothing

No credit card, anywhere.

| Need | Choice | Why it is free |
|---|---|---|
| Auth and data | Firebase **Spark** | 50k reads/day, no card. Blaze, Cloud Functions and Cloud Storage all need one and are unused |
| AI inference | Hugging Face Space, free CPU | No card. Sleeps when idle; the app wakes it on the pH screen |
| Nearby care | OpenStreetMap Overpass | Free and keyless. Google Places would need billing |
| Dev tunnel | ngrok free | Already used by the original server |

The trade-offs are real and documented: cold starts of 30–60s on a sleeping
Space, and Overpass coverage that varies by region.

---

## Repository layout

```text
apps/mobile/          Flutter app — the deliverable
  lib/core/           theme, motion tokens, shared widgets, the nav shell
  lib/data/           models, repositories, AI and Overpass clients
  lib/features/       auth, home, test, history, doctor, profile, help, legal
  test/               42 tests, plus the screenshot renders
services/ai-server/   FastAPI inference service, the model files, 51 tests
firebase/             Firestore rules, indexes, emulator config
legacy/               The original Expo app, imported with its history
docs/                 Architecture, scoring, flows, setup, roadmap, screenshots
```

Both original repositories were imported with `git subtree`, so their full
history is in `git log`. A third, `Zmen_Backend`, was empty — it never became
code, only a specification, preserved at
[`docs/legacy-backend-core-spec.md`](docs/legacy-backend-core-spec.md).

---

## Getting it running

Full instructions in [`docs/SETUP.md`](docs/SETUP.md). The short version:

### 1. AI server

Needs **Python 3.11** — TensorFlow publishes no wheels above it, and the
detector cannot run without full TensorFlow (see [The models](#the-models)).

```bash
cd services/ai-server
py -3.11 -m venv .venv && source .venv/Scripts/activate   # Git Bash on Windows
pip install -r requirements.txt
cp .env.example .env          # set API_KEY to a long random string
python main.py                # docs at http://127.0.0.1:8000/docs
```

### 2. Firebase (free Spark plan)

Create a project, enable **Email/Password** auth, create a Firestore database,
then:

```bash
cd apps/mobile && flutterfire configure --platforms=android    # writes android/app/google-services.json
cd ../../firebase && firebase deploy --only firestore:rules,firestore:indexes
```

`google-services.json` is gitignored, so everyone generates their own.
Analyze and test do not need it; running the app on Android does.

### 3. The app

```bash
cd apps/mobile && flutter pub get
flutter run --dart-define=AI_SERVER_URL=http://10.0.2.2:8000 \
            --dart-define=AI_SERVER_API_KEY=<the same key as the server>
```

`10.0.2.2` is the Android emulator's alias for your machine; use your LAN IP
for a physical device, or the Space URL once deployed.

**Permissions:** camera (scans), location (hospital finder), internet. Declared
in the Android manifest and in `ios/Runner/Info.plist` — iOS terminates an app
that requests a permission without a usage string.

---

## Testing and verification

```bash
cd apps/mobile        && flutter analyze && flutter test   # 42 tests
cd services/ai-server && python -m pytest                  # 51 tests
```

What the tests actually cover:

- **The pH reader and the ONNX classifier end-to-end over HTTP**, against
  generated strip images — these are real inference runs, not mocks.
- WHO reference boundaries, risk-tier mapping, and rebuilding a report from a
  stored assessment.
- Navigation: the five destinations, and that starting a test pushes over the
  shell rather than inside a tab.
- Button states, the reduced-motion path, and the phone-width frame.
- The TFLite detector is covered only for its failure path, for the reason
  below.

---

## The models

Both live in `services/ai-server/models/` and came from the original
`Zmen-Backend-Server` repository unchanged.

| File | Size | Role |
|---|---|---|
| `sperm_detect_version1.tflite` | 4.7 MB | Object detector; detections become a concentration |
| `random_forest_huawei.onnx` | 31 KB | Classifies `Normal` vs `BPH` from three features |

**The detector needs full TensorFlow.** A lightweight runtime such as
`ai-edge-litert` installs on any modern Python but refuses the model:

```
Node number 0 (FlexTensorListReserve) failed to prepare.
```

It was converted with **Select TensorFlow ops**, so it needs the Flex delegate
— and therefore Python 3.11. The Dockerfile already targets `python:3.11-slim`,
so a deployed Space is unaffected; this only bites when running the server on a
newer local Python. Any future on-device port would need
`org.tensorflow:tensorflow-lite-select-tf-ops`.

Models load lazily, so one missing artefact no longer takes the server down
with it. `/health` reports each model separately, and a route whose model is
unavailable returns **503**, not 500:

```json
{"status": "degraded",
 "models": {"sperm_detector": "... No module named 'tensorflow'",
            "risk_classifier": "ready"}}
```

---

## Design system

Ported from the team's FlutterFlow project, which is the visual source of
truth. Page-by-page mapping in [`docs/USER_FLOWS.md`](docs/USER_FLOWS.md).

- **Colour.** Brand navy `#080890` and periwinkle `#8F8FF0`. Text uses darkened
  `*OnLight` variants so every label clears WCAG AA — the raw periwinkle is
  2.8:1 as text and is reserved for fills and icons.
- **Type.** Roboto, pinned. Left unpinned it resolved to San Francisco on iOS
  and to whatever a browser offered on web, which changes the metrics the
  spacing was tuned against.
- **Motion.** Three moments only: the progress bar advancing between phases,
  a captured photo arriving, and the report's verdict settling in. All collapse
  to nothing under the system's Remove-animations setting, and the verdict is
  never gated behind an animation someone asked not to run.
- **Layout.** The design's frame is 393×852. On the web the app is capped at
  480pt and centred, so a desktop browser shows the phone layout rather than
  buttons stretched across a monitor.

---

## Status and known limits

Everything in the screenshots is built and wired.

**Two things still need accounts**, and neither can be done from the code:

1. `flutterfire configure` against a real Firebase project. Until then sign-in
   and saved results do not work — the app still launches and runs the test,
   and says plainly that it is not connected.
2. A Hugging Face Space for the AI server.

**Known limits, all deliberate and recorded:**

- The pH thresholds were inherited uncalibrated — tuned against one brand of
  strip under unknown lighting.
- The classifier ships without a training script, so it cannot be retrained or
  audited.
- The concentration formula uses the raw detection count rather than the
  confidence-filtered one. That is the original behaviour, kept so results do
  not silently change; both counts are returned so it can be corrected.
- Sperm motility and volume are not measured at all — no model exists for them.
- The URO urine-strip analyser described in the legacy documentation was never
  built. It needs the kit's reference colour chart before any code can be.

Full list in [`docs/ROADMAP.md`](docs/ROADMAP.md) and
[`docs/SCORING.md`](docs/SCORING.md).
