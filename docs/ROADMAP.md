# Roadmap

Ordered so that something demonstrable exists early and the riskiest unknown
(the missing strip pipeline) does not block everything else.

## Phase 0 — Foundation ✅ done

- Monorepo with both original repos imported, history intact
- AI server restructured into `app/` package; models load once, not per request
- Design tokens ported 1:1 from the RN app
- URO questionnaire scoring in Dart, 5 unit tests passing
- Firestore rules and indexes written
- Architecture, schema, scoring and flow docs

## Phase 1 — Auth + shell

Dependencies: `firebase_core`, `firebase_auth`, `cloud_firestore`,
`flutter_riverpod`, `go_router`.

- `flutterfire configure`
- Sign in / sign up / email verification / reset
- `go_router` with auth redirect and the `ShellRoute` tab scaffold
- Create `/users/{uid}` on signup
- Port `Card`, `PrimaryButton`, `InputField`, `SectionHeader`, `ResultCard`,
  `ScannerFrame` into `core/widgets`

**Exit:** sign up, land on Home, sign out, sign back in.

## Phase 2 — URO questionnaire end to end

- Six-question wizard driven by `UroScoring.questions`
- Results screen: score, tier, per-question breakdown, flags, disclaimer
- `WriteBatch`: `uro_assessments` + `history` entry atomically
- History list (paginated) and detail

**Exit:** a full assessment persists and reappears in History after restart.
This is the first genuinely working flow — no models needed.

## Phase 3 — PRO

- `camera` + `image_picker`, real capture replacing `mockCapture()`
- Dio client attaching the Firebase ID token
- Wire the three endpoints; resumable flow state
- WHO metric statuses; results screen
- Health-check warm-up before the first scan

**Exit:** a real photo produces a real model prediction, stored in Firestore.

## Phase 4 — Care + Profile + Chatbot

- Seed `care_content` from the hardcoded legacy lists
- Care tab, four filtered categories
- Profile read/edit; port Privacy and Terms verbatim
- `/chat` route on the AI server → Gemini, grounded in recent results,
  system-prompted to never diagnose

## Phase 5 — URO strip pipeline (the big unknown)

Not scheduled — it needs an input that does not exist yet.

1. **Source the reference colour chart** from the physical test kit. Ten
   analytes × their levels, as RGB or LAB. Without this there is nothing to
   match against and no amount of code substitutes.
2. Implement ROI detection, 10-pad segmentation, LAB nearest-match, per-pad
   confidence.
3. Severity × weight scoring, four tiers.
4. Wire `ScanUrineScreen`; combined score activates automatically.

Start step 1 now — it is a procurement problem, not a coding one, and it is on
the critical path for the URO half of the product.

## Phase 6 — Hardening

- Delete `legacy/` once parity is reached
- Widget and integration tests
- Rules tests against the emulator
- Loading, error and offline states everywhere
- Confirm the disclaimer appears on every result surface

## Not planned

- **Motility detection** — no model, no dataset
- **Viscosity from image** — no model; manual entry stays
- **Web/desktop** — this is a mobile subject

## Decisions to revisit

- The concentration formula's `num_detections` vs `valid_detections` bug
  (`docs/SCORING.md` §3) — someone must decide which is intended
- Questionnaire weights are placeholders and need calibrating
- The classifier has no training script; it cannot be retrained or audited
