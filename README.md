# ZMEN

Men's prostate and fertility screening, built for Elective 3 — Mobile
Development.

ZMEN turns an at-home testing kit into a guided three-phase test: photograph a
pH strip, photograph a semen sample under a USB microscope, enter viscosity,
and get a risk classification from models running on a small inference server.

> **Screening support only. Not a diagnosis.** Results come from models that
> have not been clinically validated and should never replace a clinician.

---

## The app

| Home | The test | The report |
|:--:|:--:|:--:|
| <img src="docs/screenshots/shell_home.png" width="240" alt="Home screen with the ZMEN wordmark, a greeting, a Start a Test Now card, and the bottom navigation bar"> | <img src="docs/screenshots/start_test.png" width="240" alt="Important reminders before the test, as four cards above a not-a-diagnosis caution"> | <img src="docs/screenshots/result_normal.png" width="240" alt="ZMEN Analysis Report showing sperm count, viscosity, pH and the possible diagnosis"> |

| Sign in | Viscosity phase | Call a doctor |
|:--:|:--:|:--:|
| <img src="docs/screenshots/login.png" width="240" alt="Sign in screen with email and password fields"> | <img src="docs/screenshots/viscosity.png" width="240" alt="Phase three viscosity screen with a slider and a skip option"> | <img src="docs/screenshots/call_doctor.png" width="240" alt="Call a Doctor screen offering to call a doctor or find a hospital"> |

More in [`docs/screenshots/`](docs/screenshots) — account settings, help,
privacy, sign-up, and the BPH result.

These are rendered from the widget tests, so they cannot drift from the code:

```bash
cd apps/mobile
flutter test test/screens_golden_test.dart --update-goldens --run-skipped
```

---

## How it works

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

Three backends, each doing one job. Firebase owns identity and the two
collections that must persist. The AI server is stateless and never touches
the database — the app is the only writer, so the security rules are the only
thing between a user and their data. Overpass is queried live and stores
nothing.

**Scan photos are never stored.** They go to the AI server in memory, are
analysed, and discarded; only the resulting numbers are saved.

### The three phases

| Phase | Input | How it is read |
|---|---|---|
| pH | Litmus strip photo | OpenCV + SciPy: four band hues through a threshold tree |
| Semen | Microscopy photo | TFLite object detector, count converted to concentration |
| Viscosity | Slider, **optional** | Entered by hand; no model estimates it |

All three feed an ONNX random forest that returns `Normal` or `BPH`. Measured
values are also checked against WHO 2021 reference ranges independently of the
model. Full detail and validation status in [`docs/SCORING.md`](docs/SCORING.md).

---

## Built to cost nothing

No credit card, anywhere. Firebase stays on the free **Spark** plan (Auth and
Firestore only — Blaze, Cloud Functions, and Cloud Storage all require a card
and are not used). The AI server is sized for a free Hugging Face Space, and
the hospital finder uses OpenStreetMap rather than Google Places, which would
need billing. See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) §3.

---

## Layout

```text
apps/mobile/          Flutter app — the deliverable
services/ai-server/   FastAPI inference service and the model files
firebase/             Firestore rules, indexes, emulator config
legacy/               The original Expo app, imported with its history
docs/                 Architecture, scoring, flows, setup, roadmap, screenshots
```

Both original repositories were imported with `git subtree`, so their full
history is in `git log`. A third, `Zmen_Backend`, was empty — it never became
code, only a specification, preserved at
[`docs/legacy-backend-core-spec.md`](docs/legacy-backend-core-spec.md).

---

## Running it

Full instructions in [`docs/SETUP.md`](docs/SETUP.md). In short:

```bash
# AI server — needs Python 3.11 (TensorFlow ships no wheels above it)
cd services/ai-server && pip install -r requirements.txt && python main.py

# App
cd apps/mobile && flutter pub get
flutter run --dart-define=AI_SERVER_URL=http://10.0.2.2:8000 \
            --dart-define=AI_SERVER_API_KEY=<your key>
```

### Verify

```bash
cd apps/mobile        && flutter analyze && flutter test   # 42 tests
cd services/ai-server && python -m pytest                  # 51 tests
```

---

## Status

Everything in the screenshots is built and wired: authentication, the full
three-phase test, the report, history with each row reopening its full report,
account settings, help, legal, and the hospital finder.

**Verified working:** the pH reader and the ONNX classifier are exercised
end-to-end over HTTP against generated strip images in
`services/ai-server/tests`.

**Two things still need accounts**, and neither can be done from the code:

1. `flutterfire configure` against a real Firebase project. Until then sign-in
   and saved results do not work — the app still launches and runs the test.
2. A Hugging Face Space for the AI server (`docs/SETUP.md` §3).

**Known limits:** the sperm detector needs full TensorFlow, so it cannot run on
Python 3.12+; the pH thresholds and the classifier are inherited uncalibrated;
and the URO urine-strip analyser described in the legacy documentation was
never built. All recorded in [`docs/ROADMAP.md`](docs/ROADMAP.md) and
[`docs/SCORING.md`](docs/SCORING.md).
