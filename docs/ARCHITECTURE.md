# ZMEN Architecture

> Screening support only. Not a diagnosis. Every result surface in the app must
> carry that disclaimer.

## 1. Scope

**ZMEN PRO** — the male fertility screening flow (pH strip scan → semen scan
→ viscosity → risk classification) — is the only screening flow in this
build. It's the one part of the original product with real, working AI
behind it. URO, Care content, and a Chatbot remain out of scope: the legacy
app's screens for them were unwired UI, and the legacy core backend that
would have served them was never built (`Zmen_Backend` is an empty repo — see
§0).

Around that flow sits the full app shell: **Home, History, Care, Account
Settings, Edit Profile, Privacy, Terms, Help & Guides**, and a **Call a Doctor /
Find a Hospital** pair with an embedded OpenStreetMap map.
The Care tab is Call a Doctor.

## 0. What came from where

There are two design sources, and they are not the same thing:

| Source | What it is | Role here |
|---|---|---|
| **FlutterFlow project `zmen-final-mylric`** | The team's own later design, ~30 pages, never pushed to GitHub | **The design source of truth.** Layout, copy, and navigation in `apps/mobile` are rebuilt to match it |
| `Zmen-Mobile` (GitHub) | Expo/React Native, 23 screens, **all data mocked** | Superseded by the FlutterFlow design. Kept in `legacy/` for its design tokens, which the Flutter theme still uses |
| `Zmen-Backend-Server` (GitHub) | FastAPI AI server: pH + sperm count + ONNX classifier. Real, working | Kept and refactored |
| `Zmen_Backend` (GitHub) | **Empty repo — zero commits.** Core API existed only as a 1,471-line spec | The spec's data design is what `docs/FIRESTORE_SCHEMA.md` is built from — Firebase Auth + Firestore fill the role this repo never did |

### Why the FlutterFlow project was rebuilt rather than exported

FlutterFlow gates **Download Code, GitHub sync, Open in VS Code, project
YAMLs, and APK export** behind a paid plan. With the zero-cost constraint in
§3, none of those are available, and the free code viewer is canvas-rendered
so its text cannot be copied out programmatically.

Even with an export, FlutterFlow's generated code is welded to its own runtime
(`flutter_flow_theme.dart`, `flutter_flow_widgets.dart`, `backend/backend.dart`,
a `*_model.dart` per page), so adopting it would mean discarding the
architecture, tests, and AI-server wiring here. The pages were therefore
rebuilt from the design, screen by screen. `docs/USER_FLOWS.md` maps each
Flutter page to its FlutterFlow original.

## 2. Stack

```text
┌──────────────────────────────────────────────┐
│  Flutter app  (apps/mobile)                  │
│  Home · Test flow · History · Account ·      │
│  Help · Legal · Care (Call a Doctor,          │
│  Find a Hospital map)                        │
└───────┬──────────────────┬───────────┬───────┘
        │ Firebase SDK      │ HTTPS      │ HTTPS (no key)
        ▼                  ▼           ▼
┌────────────────┐  ┌───────────────┐  ┌──────────────────────┐
│ Firebase        │  │ ZMEN AI Server │  │ OpenStreetMap        │
│ (Spark - free)  │  │ (FastAPI)      │  │ Overpass API          │
│ • Auth          │  │ • TFLite       │  │ hospitals + urology-  │
│ • Firestore     │  │ • OpenCV/SciPy │  │ tagged facilities     │
│   - users        │  │ • ONNX         │  │ near the device's GPS│
│   - pro_assess.  │  └───────────────┘  └──────────────────────┘
│   - history      │
└────────────────┘
```

Three independent backends, each doing one job:

- **Firebase** owns identity and the two collections that need to persist
  and sync across devices (assessments, history).
- **The AI server** owns inference only, stays stateless, and never touches
  Firestore — the app is the only writer, so the security rules are the only
  thing standing between a user and their data.
- **Overpass** is queried live, on demand, by the doctor finder. Nothing it
  returns is stored — a fresh location means a fresh query.
  Map tiles come from OpenStreetMap's tile server; neither needs a key.

## 3. Zero-cost constraint

No credit card, ever. Firebase **Spark** (Auth + Firestore) is free with no
card — only Blaze requires one, and nothing here touches Cloud Functions,
Cloud Run, or Cloud Storage.

| Need | Choice | Why it is free |
|---|---|---|
| Auth + assessment/history data | Firebase **Spark** plan | 50k reads/20k writes per day, no card |
| AI inference host | **Hugging Face Spaces**, free CPU | No card. Sleeps when idle, wakes on request |
| Nearby-facility data | **OpenStreetMap Overpass API** | Free, keyless, no card. Traded off against Google Places, which needs billing |
| Dev tunnel | **ngrok free** | Already used by the original server |

### Scan images are still never stored

There is no Cloud Storage. Scan photos go from the phone to the AI server in
memory and are discarded after inference; only the derived numbers
(pH value, concentration, classification) land in Firestore.

### What the free tier costs you

- **AI server cold starts.** A sleeping Space loading TensorFlow takes
  roughly 30-60s to answer its first request. `PhTestPage` calls
  `GET /health` on open so it wakes while the user positions the strip.
- **Overpass coverage varies by region.** It depends on OSM's crowd-sourced
  tagging — dense in some countries, sparse in others. That's the trade-off
  for a free, keyless API; Google Places would have better coverage but
  needs a card.
- **Firestore daily quotas.** Ample for a class project; a runaway listener
  could burn them, so `HistoryPage` caps its query at 20 documents.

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
    ├── SCORING.md                 every scoring/reference rule, validation status
    ├── USER_FLOWS.md              screen-by-screen flows
    ├── SETUP.md                   getting it running
    ├── ROADMAP.md                 phased build plan
    ├── legacy-ai-server-spec.md   original AI docs (908 lines)
    └── legacy-backend-core-spec.md original core docs (1471 lines, never built)
```

## 5. Boundaries

**The app owns** presentation, camera capture, calling the AI server,
querying Overpass, and all Firestore reads/writes. It holds no state beyond
what's on screen and what Firestore/Firebase Auth already persist for it.

**Firebase owns** identity and persistence for the two collections that need
it. Ownership is structural — everything lives under `/users/{uid}/…`, so a
query cannot span users even by mistake.

**The AI server owns** inference only. See §2.

### Why questionnaire-style logic (WHO metric status) lives in the app

`ProReference.buildMetrics` — the WHO 2021 Normal/Abnormal check — is pure
Dart, unit-tested, and costs no quota. It doesn't depend on a model and has
no reason to make a network round trip.

## 6. Known gaps inherited from the original

1. **The URO strip analyser does not exist**, and URO is out of scope for
   this build entirely (see §1).
2. **Motility and image-derived viscosity are unimplemented.** Viscosity is
   entered by hand.
3. **The pH threshold tree is uncalibrated magic numbers**, preserved as-is
   from the original `pHLevel.py`. See `docs/SCORING.md`.
4. **The concentration formula has an inherited bug.** See `docs/SCORING.md` §2.

## 7. New surface not in either legacy repo

The **nearby doctors/hospitals finder** (`features/doctor`) has no legacy
equivalent — the old `DoctorsListScreen` was a hardcoded static list. This one
uses the device's real GPS location (`geolocator`) against a live Overpass
query, draws the results on an embedded `flutter_map` map, and hands off to the
phone's dialer/maps app via `url_launcher` for calling or getting directions.
It stores nothing.

### Facility and location services

The interfaces are fixed by `docs/contracts/hospitals.md`.

| Piece | Where | Role |
|---|---|---|
| `FacilityRepository` | `features/doctor/domain/facility_repository.dart` | `findNearby(FacilityQuery)`: facilities within the radius (default 15 km, max 50), nearest first, at most 100. Throws `FacilityException` with a `FacilityErrorKind` |
| `OverpassFacilityRepository` | `data/repositories/overpass_facility_repository.dart` | The production implementation. One POST to the Overpass interpreter, coordinates rounded to 3 decimals, 30 s timeout |
| `FakeFacilityRepository` | `data/repositories/fake_facility_repository.dart` | Deterministic fixtures. Tests only |
| `LocationService` | `features/doctor/domain/location_service.dart` | Permission status, request, current position, open app or location settings |
| `GeolocatorLocationService` | `data/services/geolocator_location_service.dart` | The production implementation (`geolocator`) |
| `FakeLocationService` | `data/services/fake_location_service.dart` | Tests only |

`AppServices` (`core/services/app_services.dart`) is an `InheritedWidget`
`ZmenApp` places above the navigator.
It holds the `FacilityRepository`, the `LocationService`, a `UriLauncher` (for
`tel:` and `geo:`) and the `ProAssessmentRepository`.
Its `createReal...` factories are the only place the app picks the production
implementations.
There is no fallback: a page built without an `AppServices` ancestor fails
loudly instead of showing fake data.
Tests wrap pages in an `AppServices` with fakes, or pass a fake to the page
constructor.

Relevance lives in `features/doctor/domain/facility_relevance.dart` as pure
functions:

- `defaultFilterFor(ScreeningContext?)` picks the starting filter chip from a
  test result.
  It never hides a facility.
- `matches(Facility, FacilityFilter)` says whether a facility belongs under a
  chip.

Filtering is client-side, so the screen queries once per location and radius.
Call and Directions helpers (`telUri`, `geoUri`, `callFacility`,
`directionsToFacility`) are in `core/services/facility_actions.dart`.

The old `OverpassClient` and `NearbyFacility` were removed in ELE-80 once the
screens moved to `FacilityRepository`.

`RiskLevel` (`data/models/risk_level.dart`) is pure Dart (ELE-69).
Its colour per tier is presentation, in the `riskColor` extension in
`core/theme/risk_level_colors.dart`.
