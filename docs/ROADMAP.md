# Roadmap

Scope: the ZMEN test flow (pH → semen image processing → viscosity) inside the
app shell from the team's FlutterFlow design. See `docs/ARCHITECTURE.md` §1 and
`docs/USER_FLOWS.md` for the screen-by-screen mapping.

## Phase 0 — Foundation ✅ done

- Monorepo with both non-empty original repos imported, history intact
- AI server restructured into an `app/` package, API-key guarded
- Design tokens and core widgets ported from the RN app
- WHO reference-range metric logic in Dart, unit tested

## Phase 1 — Auth and data ✅ done

- Firebase Auth (email/password) with an email verification gate
- `/users/{uid}` profile document created on signup
- `AuthGate` routing signed-out / unverified / signed-in states
- Firestore rules: `users`, `pro_assessments`, `history`, ownership enforced
  structurally by path
- `FirebaseStatus` so an unconfigured build launches and runs the test flow
  instead of failing with network errors

## Phase 2 — FlutterFlow design rebuild ✅ done

- Every core page rebuilt from the FlutterFlow project, including login and
  sign-up, Home, the start reminders, all three phases, the finished screen,
  and the ZMEN Analysis Report
- Five-slot navigation bar — Home · History · Test · Care · Settings — with
  Test as a centre action that pushes the flow over the shell (Care replaced
  Maps in the UI revamp, below)
- Viscosity optional, as designed; a skipped reading is stored as null so it
  shows as n/a rather than 0
- Account Settings, Edit Profile, Help & Guides, Privacy, Terms
- Call a Doctor and Find a Hospital (GPS + OpenStreetMap Overpass)
- History, with each row opening its full report (`History_TestResult_Page`)

## Phase 3 — Hardening ✅ done

- Text contrast raised to WCAG AA; 48px touch targets; pressed, disabled, and
  loading states on every button
- Exit confirmation mid-test; tabs mount lazily so Care does not request
  location at sign-in
- iOS camera, photo library, and location usage strings
- The not-a-diagnosis disclaimer on every surface that shows a result: the
  report, the History list, and the Home preview
- AI server loads models lazily and reports degraded rather than failing to
  start; `/health` reflects live model state
- 35 Flutter tests and 51 AI server tests

## Phase 3b - UI revamp and hospital map (delivered on `feat/ui-map`)

- Screens rebuilt to the PNGs in `ui/`, on a theme built from `docs/DESIGN.md` tokens
- The Care tab replaces Maps and opens Call a Doctor
- Find a Hospital has an embedded map (`flutter_map`, OpenStreetMap tiles) with
  a facility list synced to it, filter chips and name search; facilities come
  from a live Overpass query through `FacilityRepository`
- Call a Doctor lists real nearby doctors from OpenStreetMap, plus the phone
  dialer; it is reachable from Care, Settings and the test report
- Location permission states (denied, denied forever, services off, error) and
  a no-location fallback: browse Metro Manila and "Search this area"
- Call and Directions hand off to the phone; Call is hidden when a facility has
  no usable phone number
- The test report passes its screening result to the map, which preselects the
  filter chip
- Camera-denied gallery fallback on the capture phases
- History entries store the metric values (ELE-19); `/users/{uid}` create
  requires `data.uid == uid` (ELE-75)
- Emulator tooling: seeded test user (ELE-79), rules tests, `scripts/verify.sh`;
  a fresh clone analyzes and tests without `firebase_options.dart` (ELE-71)

Still open from the revamp:

- **Device checks are deferred.** No agent runs an Android emulator or a
  device; the user runs the `emulator-deferred` checks at the end of the project
- **Account deletion is not available.** The rules deny deleting `/users/{uid}`
  and its subcollections
- **Firebase App Check is undecided**
- **No dev Firebase project yet.** Until one exists, real-device checks must not
  sign in or write data

## Phase 4 — Needs your accounts

These cannot be done from the code alone.

- **Firebase project:** done. The app uses `zmen-fc15b` (Spark plan) through
  the native Android config (`google-services.json`, not committed).
  A separate dev project for real-device testing does not exist yet.
- **Firestore rules tests** run against the local emulator (`firebase/test`,
  `scripts/verify.sh`). Running them against a real project is not planned.
- **Stand up the Hugging Face Space** (`docs/SETUP.md` §3) and set `API_KEY` as
  a repository secret.

## Phase 5 — Deploy

- Deploy Firestore rules and indexes to the real project
- Build and side-load an APK pointed at both

## Not planned

- **URO** — no strip-analysis AI exists; would need the physical kit's
  reference colour chart before any code could be written
- **Care content, Chatbot** — existed in the original only as unwired UI or
  documentation for a backend that was never built
- **Motility, image-derived viscosity** — no model, no dataset, in either repo
- **Testing kit ordering, tutorial videos** — the buttons exist as in the
  design, but there is no store or video content behind them
- **Google Places for the doctor finder** — needs a billing account, which the
  zero-cost constraint rules out (`docs/ARCHITECTURE.md` §3)

## Decisions to revisit if scope expands later

- The concentration formula's `num_detections` vs `valid_detections` bug
  (`docs/SCORING.md` §2)
- The classifier has no training script; it cannot be retrained or audited
- The pH threshold tree is uncalibrated for any strip but whatever the
  original was tuned against
- Overpass coverage is uneven by region — worth checking against wherever
  this gets demoed before relying on it live
