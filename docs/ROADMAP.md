# Roadmap

Scope: ZMEN PRO plus the app shell (Home, History, Settings, Account,
Privacy, Nearby Doctors). See `docs/ARCHITECTURE.md` §1.

## Phase 0 — Foundation ✅ done

- Monorepo with both non-empty original repos imported, history intact
- AI server restructured into `app/` package, API-key guarded
- Design tokens and core widgets ported from the RN app
- WHO reference-range metric logic in Dart, unit tested

## Phase 1 — Auth + full app shell ✅ done

- Firebase Auth (email/password) with email verification gate
- `/users/{uid}` profile document created on signup
- `AuthGate` routing signed-out / unverified / signed-in states
- `MainShell` bottom-tab navigation: Home, History, Settings
- Account and Privacy Policy screens reached from Settings
- Firestore rules restored: `users`, `pro_assessments`, `history`,
  ownership enforced structurally by path

## Phase 2 — PRO flow persistence ✅ done

- Four PRO screens with real camera capture (`image_picker`) and real
  network calls to the AI server
- `ProAssessmentRepository`: atomic `WriteBatch` writing an assessment and
  its history entry together
- `HistoryListScreen`: live Firestore stream, capped at 20 documents

## Phase 3 — Nearby Doctors ✅ done

- `geolocator` for device GPS with a permission-request flow
- `OverpassClient` querying OpenStreetMap for hospitals and
  `healthcare:speciality=urology` facilities within 15km
- Call (`tel:`) and Directions (`geo:`) handoff to the device's own apps
  via `url_launcher`
- Nothing is persisted — a fresh screen open means a fresh query

## Phase 4 — Harden

- **`flutterfire configure` against a real project** — currently a
  placeholder `firebase_options.dart` that compiles but can't actually
  connect. This blocks any real device testing.
- iOS `Info.plist` permission strings (camera, location) — untested on iOS
  entirely so far
- History detail view — `sourceId` is already stored per entry, no screen
  reads it back yet
- Widget tests for auth, PRO, and doctor-finder screens' loading/error/
  success states
- Rules tests against the Firestore emulator
- Confirm the "screening support only" disclaimer appears everywhere a
  result is shown

## Phase 5 — Deploy

- Stand up the Hugging Face Space (`docs/SETUP.md` §3)
- Deploy Firestore rules/indexes to the real project
- Build and side-load an APK pointed at both

## Not planned

- **URO** — no strip-analysis AI exists; would need the physical kit's
  reference colour chart before any code could be written
- **Care content, Chatbot** — existed in the original only as unwired UI or
  documentation for a backend that was never built
- **Motility, image-derived viscosity** — no model, no dataset, in either repo
- **Google Places for the doctor finder** — would need a billing account;
  ruled out by the zero-cost constraint (`docs/ARCHITECTURE.md` §3)

## Decisions to revisit if scope expands later

- The concentration formula's `num_detections` vs `valid_detections` bug
  (`docs/SCORING.md` §2)
- The classifier has no training script; it cannot be retrained or audited
- The pH threshold tree is uncalibrated for any strip but whatever the
  original was tuned against
- Overpass coverage is uneven by region — worth checking against wherever
  this gets demoed before relying on it live
