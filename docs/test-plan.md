# Test Plan

Owner: QA.
Scope grows as Phase 2 issues land.
This file has two parts: the pass/fail command (`scripts/verify.sh`, first) and the test plan (ELE-20, task.md P5-1, from the "Test plan" heading down).
Statuses go stale by design.
QA refreshes them as the issues they name land.
Status was last checked on 2026-10-10 against `feat/ui-map` (read-only) and the `feat/qa` tree.

## scripts/verify.sh

The single pass/fail command (task.md P2-6, ELE-30).
It can be run from any directory:

```bash
scripts/verify.sh
```

Steps, in order. Every step runs even if an earlier one fails:

| Step | What it runs | When it is skipped |
|---|---|---|
| flutter analyze | `flutter analyze` in `apps/mobile` | never |
| flutter test | `flutter test` in `apps/mobile` | never |
| rules tests | Firestore rules tests against the emulator | emulator not reachable, or no tests in `firebase/test/` |
| integration tests | `integration_test/` against the emulator | emulator not reachable, or no tests in `apps/mobile/integration_test/` |

Result:
- The summary prints PASS, FAIL or SKIP per step, and the failing step is named in the output.
- Exit code is 0 when nothing FAILED, and 1 otherwise.
- SKIP is a warning. It never counts as a pass and never fails the run.

Emulator rules:
- The emulator is detected by probing `127.0.0.1:8080` (Firestore) and `127.0.0.1:9099` (Auth).
- If `FIRESTORE_EMULATOR_HOST` points anywhere but localhost, the emulator steps FAIL instead of running.
- Production (`zmen-fc15b`) is never contacted.
- Start the emulator first with `firebase emulators:start` from `firebase/`. It needs Java 21 (ELE-8).

### Rules tests (ELE-25)

One command, with the Firebase emulator running (project `demo-zmen`, firestore on localhost:8080):

```bash
bash -ic 'cd firebase && npm ci && npm test'
```

Tests are in `firebase/test/firestore.rules.test.js` (`@firebase/rules-unit-testing` and Node's built-in runner).
They load `firebase/firestore.rules` from disk, use the project id `demo-zmen`, and refuse to run when `FIRESTORE_EMULATOR_HOST` is not localhost.
`scripts/verify.sh` runs `npm ci` once if `firebase/node_modules` is missing, then `npm test`.

CI (ELE-43): `.github/workflows/verify.yml` runs on push to `feat/**` and on PRs to `main`, with no secrets.
Job `verify` pins Flutter 3.47.7, runs `flutter pub get` and `scripts/verify.sh`. No emulator runs there, so the rules and integration steps print SKIP.
Job `rules-tests` runs `npm test` under `firebase emulators:exec --project demo-zmen --only firestore` (Java 21, Node 20).
Only `verify` is meant to be a required check; `rules-tests` is optional, and a failure stays red without blocking merges.
Integration tests are not run in CI (they need a device, emulator-deferred).
A fresh clone needs no `firebase_options.dart` (ELE-71), so the workflow generates no stub.

Not included: AI server `pytest` (needs Python 3.11, see `docs/SETUP.md`).

`run_rules_tests` is wired (ELE-25).
When integration tests are added, the issue that adds them also fills in `run_integration_tests` in `scripts/verify.sh`.
Until then that step prints a SKIP even if the emulator is up.

# Test plan

Sources: `docs/USER_FLOWS.md`, `docs/contracts/hospitals.md` (approved at ELE-5), `docs/DESIGN.md` §2, §5 and §7, and the hard rules in `CLAUDE.md`.
Where sources disagree, the Lead's rulings in section 7 decide which one is the oracle.
Companion file: `docs/regression-checklist.md` (R-xx rows, audit of the baseline features).
This plan links to those rows instead of duplicating them.

## 1. Legend

### 1.1 Case IDs

`TP-<AREA>-<nn>`, numbered per area.

| Area | Covers |
|---|---|
| `TP-NAV` | Navigation shape and routing (USER_FLOWS, DESIGN §2) |
| `TP-AUTH` | Flow 1, auth |
| `TP-TEST` | Flow 2, the test |
| `TP-HIST` | Flow 3, history |
| `TP-CALL` | Flow 4, call a doctor / find a hospital entry |
| `TP-LAY` | Layout |
| `TP-ERR` | Error handling |
| `TP-SCR` | Screen map, goldens, not-built pages |
| `TP-GEN` | Cross-cutting rules from `CLAUDE.md` |
| `TP-HOSP-DEC / DATA / TAG / REPO / ERR / LOC / REL / MAP / PRIV / DOC` | Hospitals contract §1 / §2 / §2 tag mapping / §3 / §3 errors / §4 / §5 / §6 / §7 / §8 |
| `TP-STATE` | DESIGN §5, states the PNGs do not show |
| `TP-DEC` | DESIGN §7, decisions D1 to D10 |

### 1.2 Level

| Level | Meaning |
|---|---|
| unit | Dart unit test or pytest. No widgets, no network, no Firebase |
| widget | `flutter_test` widget test with fakes (fake HTTP client, `FakeFacilityRepository`, fake `LocationService`, fake URL launcher) |
| golden | Screenshot at 393x852 in `test/screens_golden_test.dart`. A review artifact, skipped by `dart_test.yaml`. **Never counts as verification** |
| integration | App code against the Firebase Emulator Suite (auth 9099, firestore 8080, `demo-` project). Never `zmen-fc15b` |
| rules | Firestore rules against the emulator (an integration variant) |
| manual | A person on an Android device or emulator, or a documented review |

### 1.3 Status

| Status | Meaning |
|---|---|
| COVERED | A test exists today and asserts the case. The file (and test name when useful) is named. A path marked `(ui-map)` exists on `feat/ui-map` but not yet on `feat/qa`. A path marked `(qa)` exists on `feat/qa` but not yet on `feat/ui-map` |
| PLANNED | No test yet. The path is a proposal, not a commitment. The owning issue is named when known |
| BLOCKED | Cannot be written or run yet. The blocker is named: `EMU` = needs the Firebase emulator (Java 21, ELE-8); `DEVICE` = needs an Android device (no Android SDK in WSL); or an unmerged issue |
| MANUAL | Checked by a person. The procedure is one line |

`COVERED` means "covered by the test as written".
Legacy tests (`overpass_client_test.dart`) pin the old `OverpassClient`.
They are cited only where they are the closest existing test and are labelled "legacy".
They never count as covering a contract rule that the new `OverpassFacilityRepository` has to satisfy.

### 1.4 Anchors

Every testable statement in the three sources has an anchor ID (section 6).
Every case lists the anchors it covers in its `Anchors` column.
Section 5 describes the traceability check that proves each anchor has a case.

## 2. Flow cases (USER_FLOWS.md)

### 2.1 Navigation

The Care design from DESIGN §2 is the oracle (ruling a).
`USER_FLOWS.md` still shows Maps; ELE-45 and ELE-62 update it.

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-NAV-01 | UF-NAV-1 | Today's shell shows Home, History, Test, Maps, Settings in order and opens Home first | widget | COVERED (today's shell only) | `apps/mobile/test/main_shell_test.dart` "shows the five FlutterFlow destinations in order", "opens Home first". Retire when ELE-45 lands |
| TP-NAV-02 | UF-NAV-1, DS-NAV-1 | Bar is Home, History, Test FAB, Care, Settings. The Care tab opens `CallDoctorPage` | widget | PLANNED (ELE-45) | planned: update `main_shell_test.dart`. The `BottomNav` component itself is COVERED by `core_navigation_test.dart` (ui-map) "shows the four tabs and the Test FAB" |
| TP-NAV-03 | UF-NAV-2 | Test is an action: it pushes `StartTestPage` over the shell, not a tab, and the shell stays underneath | widget | COVERED | `main_shell_test.dart` "Test is an action that pushes over the shell, not a tab"; `core_navigation_test.dart` (ui-map) "tabs report their index (0..3), the FAB reports separately" |
| TP-NAV-04 | UF-NAV-3, UF-F1-1 | `AuthGate` routes: signed out to `LoginPage`, signed in unverified to `VerifyEmailScreen`, signed in verified to `MainShell` | widget | PLANNED | planned: `apps/mobile/test/auth_gate_test.dart` with a fake auth state stream |
| TP-NAV-05 | UF-NAV-4 | Home: avatar opens Account Settings, "View More" switches to History, "Call a Doctor" opens `CallDoctorPage`, "Start a Test Now" starts the flow | widget | PLANNED | planned: `apps/mobile/test/home_navigation_test.dart`. Home content changes under DESIGN §2 |
| TP-NAV-06 | UF-NAV-5 | Settings tab reaches Account Settings | widget | COVERED | `main_shell_test.dart` "Settings reaches Account Settings" |
| TP-NAV-07 | UF-NAV-5 | Account Settings rows reach Edit Profile, one "Privacy & Terms" page, Help & Guides, and Log Out signs out | widget | PLANNED | planned: `apps/mobile/test/account_settings_navigation_test.dart`. Single Privacy & Terms row per DESIGN §2 (ruling b) |
| TP-NAV-08 | UF-NAV-6 | Each tab keeps its own back stack when switching tabs | widget | PLANNED | planned: `main_shell_test.dart`. Related, not equivalent: "switches to History without losing the shell" |
| TP-NAV-09 | UF-NAV-7 | Tabs mount on first visit. Signing in does not trigger a location prompt. Opening Find a Hospital (or the Care entry that builds it) does | widget | PLANNED | planned: `main_shell_test.dart` with a fake `LocationService` (P5-5) counting `request()` calls |
| TP-NAV-10 | DS-NAV-2 | Settings "Find a Hospital & Clinics" and Reports "Find Nearby Urologists & Clinics" both push `FindHospitalPage`; Care "Find Nearby Clinics & Hospitals" does too | widget | PLANNED | planned: `apps/mobile/test/find_hospital_entry_points_test.dart` |

### 2.2 Flow 1, auth

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-AUTH-01 | UF-F1-2 | Sign up creates the auth user, sends the verification email, creates `/users/{uid}`. Sign in and sign out work | integration | BLOCKED (EMU) | planned: `apps/mobile/integration_test/auth_test.dart` (R-01, R-06) |
| TP-AUTH-02 | UF-SCR-01, UF-SCR-02 | Login and Sign Up forms: empty fields, password mismatch, and a failed attempt show inline messages and never crash | widget | PLANNED | planned: `apps/mobile/test/login_signup_test.dart` with a fake `AuthRepository` |
| TP-AUTH-03 | UF-F1-3 | Verification is enforced: an unverified user's assessment or history write is rejected; a verified user's succeeds | rules | BLOCKED (EMU) | planned: `apps/mobile/integration_test/rules/` (R-02, R-23) |
| TP-AUTH-04 | UF-F1-3, UF-SCR-03 | `VerifyEmailScreen` shows for an unverified user and offers resend and re-check | widget | PLANNED | planned: `apps/mobile/test/verify_email_test.dart` |
| TP-AUTH-05 | UF-F1-4 | "Preview UI (skip sign-in)" shows only in debug and is absent from a release build | manual | MANUAL | Build release APK, open Login, confirm no button (R-05). DEVICE |
| TP-AUTH-06 | UF-F1-5 | Firebase unconfigured: repositories return empty rather than throw; the app launches, navigates and runs the test flow, and only sign-in and save are unavailable | unit | PLANNED | planned: `apps/mobile/test/firebase_status_test.dart` (R-04) |

### 2.3 Flow 2, the test

Skip semantics oracle (ruling p): when viscosity is skipped, the current code sends `50.0` to the classifier and persists `null`.
Source: `apps/mobile/lib/features/test/presentation/viscosity_test_page.dart:43` (`skipped ? 50.0 : _viscosity`; the slider starts at `45`, line 25) and `apps/mobile/lib/data/repositories/pro_assessment_repository.dart:36-39` (persists `null`, never `0`).

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-TEST-01 | UF-F2-1, UF-SCR-05..10 | Screen order: Reminders, pH, Semen, Viscosity, Finished, Report, with fakes for the AI client and the repository | widget | PLANNED | planned: `apps/mobile/test/test_flow_walkthrough_test.dart`. Also a manual walk-through on a device (R-08) |
| TP-TEST-02 | UF-F2-2 | pH phase calls `POST /zmen-pro/detect-ph/`, semen phase calls `/zmen-pro/sperm-count/`, viscosity step calls `/zmen-pro/predict/`, each with one multipart `file` part (uploads) or the three features (predict) | unit | COVERED | `apps/mobile/test/ai_client_test.dart` group "image uploads" and "predict". Phase-to-endpoint wiring is TP-TEST-01. Server side: R-09 to R-11 |
| TP-TEST-03 | UF-F2-3 | `TestFlowState` carries earlier results forward when a later phase is added; `copyWith` leaves other fields alone | unit | COVERED | `apps/mobile/test/test_flow_state_test.dart` |
| TP-TEST-04 | UF-F2-3 | A `predict` failure at the viscosity step keeps the pH and concentration scans; retry does not restart the flow | widget | PLANNED | planned: `apps/mobile/test/viscosity_test_page_test.dart` |
| TP-TEST-05 | UF-F2-4 | Skipping leaves `viscosity` null in the state | unit | COVERED | `test_flow_state_test.dart` "viscosity stays null when the optional phase is skipped"; `history_mapping_test.dart` "a skipped viscosity comes back as null, not zero" |
| TP-TEST-06 | UF-F2-4, DS-D3 | Skip sends `50.0` to `predict`, records `viscosity: null`, and the report shows the not-recorded display, never a number | widget | PLANNED | planned: `viscosity_test_page_test.dart` with a recording fake AI client. Display copy: see OPEN-10 |
| TP-TEST-07 | UF-F2-5 | `PhTestPage` fires `GET /health` once in `initState` | widget | PLANNED | planned: `apps/mobile/test/ph_test_page_test.dart`. The client's `ping` is COVERED in `ai_client_test.dart` group "ping" |
| TP-TEST-08 | UF-F2-6 | `FinishedTestPage` writes `pro_assessments` and `history` in one `WriteBatch`; a failed batch writes neither | integration | BLOCKED (EMU) | planned: `apps/mobile/integration_test/assessment_history_test.dart` (R-14) |
| TP-TEST-09 | UF-ERR-4, UF-F2-6 | A failed history write on `FinishedTestPage` still shows the report | widget | PLANNED | planned: `apps/mobile/test/finished_test_page_test.dart` with a throwing fake repository |
| TP-TEST-10 | UF-F2-1 | Phase progress shows 3 segments (done = primary) and animates; the close X in the test flow exits | widget | COVERED | `motion_test.dart` group "PhaseHeader progress"; `core_navigation_test.dart` (ui-map) group "PhaseProgress" |

### 2.4 Flow 3, history

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HIST-01 | UF-F3-1 | Home "Previous Tests" preview queries at most 4 entries | integration | BLOCKED (EMU) | planned: `apps/mobile/integration_test/assessment_history_test.dart` (R-15) |
| TP-HIST-02 | UF-F3-2 | History list queries at most 20 entries from `/users/{uid}/history`, and the query runs without an index error | integration | BLOCKED (EMU) | planned: `assessment_history_test.dart` (R-15, R-24) |
| TP-HIST-03 | UF-F3-3 | Tapping a row fetches `pro_assessments/{sourceId}` and opens `HistoryDetailPage` | integration | BLOCKED (EMU) | planned: `assessment_history_test.dart` (R-16). Widget variant with a fake repository: planned `apps/mobile/test/history_detail_page_test.dart` |
| TP-HIST-04 | UF-F3-4 | A stored assessment maps back to `TestFlowState` (values, skipped viscosity, int to double, no images); the report is dated when the test was taken and uses the same `TestResultPage` | unit | COVERED (mapping) | `apps/mobile/test/history_mapping_test.dart`. The date and shared-page parts are PLANNED in `history_detail_page_test.dart` |
| TP-HIST-05 | UF-F3-5, CL-DISC-1 | Both history lists carry the not-a-diagnosis disclaimer | widget | PLANNED | planned: `apps/mobile/test/history_page_test.dart` |
| TP-HIST-06 | UF-F3-6 | REMOVED (ELE-114): the "Zmen Device Kit Results" section no longer exists on History. Expected now: no kit heading and no kit empty note in the data, empty, error, loading and stale states, and the disclaimer stays. Re-add this row as a real check if a device kit feature returns | widget | REMOVED (future) | `apps/mobile/test/ele114_qa_test.dart` (absence in every state). Restore point for the old section: 5715374 (`_DeviceKitSection` in `history_page.dart`) |
| TP-HIST-07 | DS-D7 | New history entries also store `phLevel`, `spermConcentration`, `viscosity`. Older entries without them fall back to fetching their assessment | unit, integration | PLANNED (unit); BLOCKED (EMU, integration) | planned: `apps/mobile/test/history_entry_test.dart`. Failure of the fallback fetch is OPEN-12 |

### 2.5 Flow 4, call a doctor and find a hospital

The query and sort in `USER_FLOWS.md` Flow 4 are superseded by the contract (ruling b).
Contract behaviour is tested in section 3.

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-CALL-01 | UF-F4-1 | "Call a Doctor" opens a sheet with "Find Urologists Nearby" and "Open Phone Dialer" | widget | PLANNED | planned: `apps/mobile/test/call_doctor_page_test.dart`. Dialer hand-off on a device: R-18 |
| TP-CALL-02 | UF-F4-2 | "Find a Hospital" opens `FindHospitalPage` | widget | PLANNED | planned: `apps/mobile/test/find_hospital_entry_points_test.dart` (TP-NAV-10) |
| TP-CALL-03 | UF-F4-3 | Opening the page checks and requests location through `LocationService` | widget | PLANNED | planned: `apps/mobile/test/find_hospital_page_test.dart` with `FakeLocationService` (P5-5). Real prompt on a device: TP-HOSP-LOC-06 |
| TP-CALL-04 | UF-F4-4 | Query and sort of the screen follow the contract (all three types, haversine, at most 100). Legacy: the old client's 15 km query, tag clauses, degrees sort and failure handling are pinned | widget; unit (legacy) | PLANNED (screen); COVERED (legacy client) | planned: `find_hospital_page_test.dart` after ELE-54. Legacy: `apps/mobile/test/overpass_client_test.dart` |
| TP-CALL-05 | UF-F4-5, HC-MAP-7, HC-MAP-8 | Directions builds a `geo:` URI and Call builds a `tel:` URI; both hand off to the device | widget | PLANNED | planned: `find_hospital_page_test.dart` with a fake URL launcher. Dialer and maps hand-off on a device: MANUAL (DEVICE) |
| TP-CALL-06 | UF-F4-6, HC-PRIV-2 | Nothing is persisted: opening the page twice runs two queries and writes nothing | widget | PLANNED | planned: `find_hospital_page_test.dart` (fake repository call count, fake Firestore with no writes) |

### 2.6 Layout and errors

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-LAY-01 | UF-LAY-1 | On web, `PhoneFrame` caps the app at 480 and centres it; it is inert off the web; scrolling still works | widget | COVERED | `apps/mobile/test/phone_frame_test.dart` |
| TP-LAY-02 | UF-LAY-2 | Every screen lays out at 393x852 without overflow | widget | PLANNED | planned: `apps/mobile/test/screens_smoke_test.dart` (TP-SCR-02) |
| TP-ERR-01 | UF-ERR-1 | Each network-backed screen (Reports/History detail fetch, Find a Hospital, Call a Doctor, test phases) shows its message inline and does not crash | widget | PLANNED | planned: per-screen tests; hospital screens in TP-HOSP-ERR-07 |
| TP-ERR-02 | UF-ERR-2 | A cold-start timeout suggests retry; the upload "took too long" message is raised after 60 s | unit, widget | COVERED (client); PLANNED (UI) | `ai_client_test.dart` "a hung upload throws the \"took too long\" error after 60s". UI retry: planned `ph_test_page_test.dart` |
| TP-ERR-03 | UF-ERR-3 | A permission denial explains what is needed (location, camera) | widget | PLANNED | see TP-STATE-03, TP-STATE-09 |
| TP-ERR-04 | UF-ERR-4 | History write failure still shows the report | widget | PLANNED | see TP-TEST-09 |

### 2.7 Screen map and goldens

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-SCR-01 | UF-SCR-01..19, DS-PNG-1 | Golden at 393x852 for each screen with a PNG in `ui/` (Home, History, Reports, Account Settings, Edit Profile, Call a Doctor, Find a Hospital, Privacy and Terms, Reminders, Phase 1, 2, 3). Compared by a person against the PNG | golden | COVERED (review artifact, partial) | `apps/mobile/test/screens_golden_test.dart`. Goldens exist today for the old screens. Not an assertion. New goldens come with the Frontend issues and are regenerated only when the issue says so |
| TP-SCR-02 | UF-SCR-01..19 | Each of the 19 screens pumps at 393x852 with fakes and renders its title with no exception, including `Privacy & Terms` once merged | widget | PLANNED | planned: `apps/mobile/test/screens_smoke_test.dart` |
| TP-SCR-03 | UF-SCR-NB | The not-built pages (`NormalLoadingPage`, `*ConditionalPage`, `TestingKit_Page`, `Vid1_Page` to `Vid6_Page`, and so on) have no route. Stubs (Help videos, kit ordering) show a SnackBar and never crash | widget, manual | PLANNED (route table); MANUAL (stubs) | planned: `screens_smoke_test.dart`. Stubs: R-20, R-21 |

### 2.8 Cross-cutting rules

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-GEN-01 | CL-DISC-1 | The "screening support only, not a diagnosis" disclaimer is present on Reports, History detail and every other surface that shows a screening result. It is not required on Find a Hospital or Call a Doctor (ruling o) | widget | PLANNED | planned: `apps/mobile/test/disclaimer_test.dart` |
| TP-GEN-02 | CL-ENV-1 | No test, fixture or integration config references `zmen-fc15b`; emulator steps fail when `FIRESTORE_EMULATOR_HOST` is not local | unit | COVERED (script) | `scripts/verify.sh` (ELE-30), see the table above |

## 3. Hospitals-contract cases (hospitals.md)

Contract oracle: `docs/contracts/hospitals.md` as approved at ELE-5, plus the Lead's rulings in section 7.
The new `OverpassFacilityRepository` (ELE-27) and the legacy `OverpassClient` are separate code.
Cases below that name `facility_repository_test.dart` test the new repository.

### 3.1 Decisions (§1)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-DEC-01 | HC-DEC-1 | The only map dependencies are `flutter_map` and `latlong2`, and tiles are OpenStreetMap raster tiles | manual | MANUAL | Review `apps/mobile/pubspec.yaml` and the tile layer. Tiles asserted in TP-HOSP-MAP-01 |
| TP-HOSP-DEC-02 | HC-DEC-2 | Data comes only from a live Overpass query; nothing is stored | widget | PLANNED | see TP-CALL-06 and TP-HOSP-PRIV-02 |
| TP-HOSP-DEC-03 | HC-DEC-3 | Android only: the `geo:` URI scheme is used; no iOS branch | manual | MANUAL | Review in TP-HOSP-MAP-07 |
| TP-HOSP-DEC-04 | HC-DEC-4, DS-D10 | Region Philippines: distances in km, never miles; phone shown as stored | widget | PLANNED | planned: `find_hospital_page_test.dart` (no "mi" suffix). `+63` normalisation is OPEN-06 |
| TP-HOSP-DEC-05 | HC-DEC-5 | Radius is filtered on the server (`around:`), distance and sort are exact haversine on the client | unit | PLANNED | see TP-HOSP-REPO-06 and TP-HOSP-DATA-05 |
| TP-HOSP-DEC-06 | HC-DEC-6 | No `hospitals` collection and no new rules exist | manual | MANUAL | Review `firebase/firestore.rules` and `docs/FIRESTORE_SCHEMA.md` for any `hospitals` path. Rules suite (R-23) must not need one |

### 3.2 Data shape (§2)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-DATA-01 | HC-DATA-1 | `FacilityType` is hospital, clinic, doctor and `Specialty` is urology, andrology, fertility, general, in that order | unit | COVERED | `apps/mobile/test/facility_test.dart` (ui-map) "enums match the contract" |
| TP-HOSP-DATA-02 | HC-DATA-1, HC-DATA-4, HC-DATA-5, HC-DATA-6 | `Facility` exposes id, name, type, specialties, lat, lon, distanceKm, phone, address, openingHours | unit | COVERED | `facility_test.dart` (ui-map) "exposes every contract field" |
| TP-HOSP-DATA-03 | HC-DATA-2 | Id is `node/<id>` or `way/<id>` (relations `relation/<id>`). A way without a center is dropped | unit | COVERED | `facility_test.dart` (ui-map) group "id". Id stability across two queries of the same element: PLANNED in `facility_repository_test.dart` |
| TP-HOSP-DATA-04 | HC-DATA-3 | Name is never empty: missing, empty and blank names are dropped, names are trimmed, and nothing renders as "Unnamed" | unit | COVERED | `facility_test.dart` (ui-map) group "name". No "Unnamed" string in the UI: PLANNED in `find_hospital_page_test.dart` |
| TP-HOSP-DATA-05 | HC-DATA-7 | `distanceKm` is haversine from the query center: a known pair (about 10.5 km), zero at the center, never negative | unit | COVERED | `facility_test.dart` (ui-map) group "distance" |
| TP-HOSP-DATA-06 | HC-DATA-8, HC-DATA-9, HC-DATA-10 | `phone`, `address` and `openingHours` are null when absent and raw OSM values otherwise | unit | COVERED | `facility_test.dart` (ui-map) groups "phone", "address", "opening hours" |

### 3.3 OSM tag mapping (§2)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-TAG-01 | HC-TAG-1 | All six type tags map (`amenity` and `healthcare` forms); an element with no matching tag is dropped | unit | COVERED | `facility_test.dart` (ui-map) group "type" |
| TP-HOSP-TAG-02 | HC-TAG-1 | Precedence is hospital, then clinic, then doctor. Today only hospital over clinic is asserted | unit | PLANNED | gap in `facility_test.dart` (ui-map): clinic over doctor, hospital over doctor. Report to Backend in Linear, not edit |
| TP-HOSP-TAG-03 | HC-TAG-2 | `healthcare:speciality` splits on `;`; `fertility`, `reproductive_medicine`, `infertility` map to fertility; unknown values are dropped; case and whitespace are normalised; absent gives an empty set | unit | COVERED | `facility_test.dart` (ui-map) group "specialties" |
| TP-HOSP-TAG-04 | HC-TAG-3 | `phone` wins over `contact:phone`; a blank `phone` falls through | unit | COVERED | `facility_test.dart` (ui-map) group "phone" |
| TP-HOSP-TAG-05 | HC-TAG-4 | Address is `street housenumber, city` with each missing part omitted, and null with no parts | unit | COVERED | `facility_test.dart` (ui-map) group "address" |
| TP-HOSP-TAG-06 | HC-TAG-5 | Nodes use `lat`/`lon`, ways and relations use `center`; a coordinate of 0 is kept; only missing coordinates drop the element (ruling l) | unit | COVERED | `facility_test.dart` (ui-map) group "coordinates", "lat 0 is kept". Legacy quirk F-2 (client drops 0) is a different class, see `docs/qa-findings.md` |
| TP-HOSP-TAG-07 | HC-TAG-6 | Elements without coordinates or without a `name` tag are dropped | unit | COVERED | `facility_test.dart` (ui-map) groups "coordinates", "name" |

### 3.4 Repository (§3)

All rows use a fake HTTP client against `OverpassFacilityRepository`.

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-REPO-01 | HC-REPO-1 | Results sort by `distanceKm` ascending, ties by name, then id. Includes a case where degrees order and kilometre order differ (the legacy F-1 quirk must not return) | unit | PLANNED (ELE-27) | planned: `apps/mobile/test/facility_repository_test.dart` |
| TP-HOSP-REPO-02 | HC-REPO-2, HC-REPO-6 | With 500 valid elements the result has exactly 100 entries and they are the 100 nearest | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-REPO-03 | HC-REPO-3 | No elements, or all elements dropped, returns `[]` and does not throw | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-REPO-04 | HC-REPO-4 | Every failure is a `FacilityException`, never a bare `Exception` or `FormatException` | unit | PLANNED (ELE-27) | `facility_repository_test.dart`. Legacy F-6 (bare Exception) pinned in `overpass_client_test.dart` |
| TP-HOSP-REPO-05 | HC-REPO-5 | The new repository does not wrap the old client, and the old client and `NearbyFacility` still behave as pinned until ELE-54 | unit | COVERED (legacy side) | `apps/mobile/test/overpass_client_test.dart`. New-side independence: review `OverpassFacilityRepository` imports (MANUAL) |
| TP-HOSP-REPO-06 | HC-REPO-6, HC-DEC-5 | Request is a POST of `data` containing `[out:json]`, an `around:` clause in metres equal to `radiusKm * 1000`, the hospital/clinic/doctor tag clauses, and `out center 500` | unit | PLANNED (ELE-27) | `facility_repository_test.dart`. Legacy request shape: `overpass_client_test.dart` group "request" |
| TP-HOSP-REPO-07 | HC-REPO-7, HC-ERR-5 | A non-200 that is not 429 or 5xx (400, 403, 404) is `badResponse`; so is a 200 whose body has no `elements` list | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-REPO-08 | HC-REPO-8 | `FakeFacilityRepository` returns the same fixtures every call, can return empty, and can throw each of the five error kinds | unit | PLANNED (P3-7) | planned: `apps/mobile/test/fake_facility_repository_test.dart` |
| TP-HOSP-REPO-09 | HC-REPO-9 | Switching filter chips never calls `findNearby`. Changing the radius (for example "Expand to 30 km") or the search location does, exactly once (ruling d) | widget | PLANNED (ELE-54) | planned: `find_hospital_page_test.dart` with a counting fake |
| TP-HOSP-REPO-10 | HC-REPO-10 | `FacilityQuery` defaults to 15 km; 50 km is accepted; the behaviour above 50 and for out-of-range lat/lon is defined | unit | BLOCKED (OPEN-04) | planned: `facility_repository_test.dart` once the contract states the behaviour |

### 3.5 Errors (§3)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-ERR-01 | HC-ERR-1 | A socket or client exception becomes `network` | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-ERR-02 | HC-ERR-2 | No response in 30 s becomes `timeout`; 29 s still succeeds (ruling f) | widget | PLANNED (ELE-27) | `facility_repository_test.dart` (`testWidgets` + `tester.pump`, as in the existing timeout tests). Legacy 30 s is pinned in `overpass_client_test.dart` "gives up after 30 seconds" but is not the oracle |
| TP-HOSP-ERR-03 | HC-ERR-3 | HTTP 429 and 504 become `rateLimited` | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-ERR-04 | HC-ERR-4 | Other 5xx (500, 502, 503) become `serverError`, and 504 does not | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-ERR-05 | HC-ERR-5 | A non-JSON body, or JSON of an unexpected shape, becomes `badResponse` | unit | PLANNED (ELE-27) | `facility_repository_test.dart` |
| TP-HOSP-ERR-06 | HC-ERR-6 | An empty result is not an error: `[]` returned and the UI shows the no-results state | unit, widget | PLANNED | `facility_repository_test.dart`; `find_hospital_page_test.dart` |
| TP-HOSP-ERR-07 | HC-ERR-1..5 | Each kind shows its message with a Retry button ("You're offline", "Taking too long", "Busy, try again in a minute", generic, generic). A failure triggers no automatic retry: one request until Retry is pressed (ruling e) | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart` with `FakeFacilityRepository` throwing each kind |
| TP-HOSP-ERR-08 | HC-ERR-7, DS-ST-07 | After a failed refetch the previous results stay visible with the error card (ruling g) | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart` |

### 3.6 Location (§4)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-LOC-01 | HC-LOC-1 | Each `LocationStatus` (granted, denied, deniedForever, servicesOff) drives the matching screen state | widget | PLANNED (P5-5) | `find_hospital_page_test.dart` with `FakeLocationService`; see TP-STATE-03 to 05 |
| TP-HOSP-LOC-02 | HC-LOC-2 | `LocationService` is an interface with a fake that can return any status and position | unit | PLANNED (P5-5) | planned: `apps/mobile/test/fake_location_service_test.dart` |
| TP-HOSP-LOC-03 | HC-LOC-5 | `current()` is called only after status is granted | widget | PLANNED (P5-5) | `find_hospital_page_test.dart` (fake records call order) |
| TP-HOSP-LOC-04 | HC-LOC-3 | Without location the map opens on Metro Manila, and "Search this area" runs `findNearby` at the map center. No geocoding service is called | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart`. Static check that no geocoding package or Nominatim URL is added: MANUAL review of `pubspec.yaml` |
| TP-HOSP-LOC-05 | HC-LOC-4 | The search field filters the loaded facilities by name on the client and never calls `findNearby` | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart` |
| TP-HOSP-LOC-06 | HC-LOC-1 | On a device: grant, deny, deny permanently and turn services off, and confirm each state and its settings hand-off | manual | MANUAL (DEVICE) | Android emulator or phone; no sign-in or writes (CLAUDE.md environment rule). R-19 |

### 3.7 Relevance (§5)

Pure functions, table-tested.
Owner issue: ELE-17.
File: `apps/mobile/test/facility_relevance_test.dart` (planned).
All PLANNED unless stated.

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-REL-01 | HC-REL-1 | `defaultFilterFor(null)` is All Nearby | unit | PLANNED (ELE-17) | `facility_relevance_test.dart` |
| TP-HOSP-REL-02 | HC-REL-2 | `risk == high` is Urology, whatever the metric flags | unit | PLANNED (ELE-17) | same. High with both flags abnormal: OPEN-01 |
| TP-HOSP-REL-03 | HC-REL-3 | `risk == low` with `concentrationAbnormal` is Fertility | unit | PLANNED (ELE-17) | same. Both flags abnormal: OPEN-01 |
| TP-HOSP-REL-04 | HC-REL-4 | `risk == low` with `phAbnormal` only is Urology | unit | PLANNED (ELE-17) | same |
| TP-HOSP-REL-05 | HC-REL-5 | `risk == low` with everything normal is All Nearby | unit | PLANNED (ELE-17) | same |
| TP-HOSP-REL-06 | HC-REL-6 | `risk == unknown` is All Nearby, even with abnormal flags | unit | PLANNED (ELE-17) | same |
| TP-HOSP-REL-07 | HC-REL-7 | All Nearby matches every facility, including one with no specialties | unit | PLANNED (ELE-17) | same |
| TP-HOSP-REL-08 | HC-REL-8 | Urology matches urology or andrology; excludes fertility-only, general-only and empty specialties | unit | PLANNED (ELE-17) | same. Intent for empty specialties: OPEN-02 |
| TP-HOSP-REL-09 | HC-REL-9 | General Hospital matches `type == hospital` only (a clinic with `general` does not match) | unit | PLANNED (ELE-17) | same. Intent: OPEN-02 |
| TP-HOSP-REL-10 | HC-REL-10 | Fertility matches fertility or andrology; excludes urology-only | unit | PLANNED (ELE-17) | same |
| TP-HOSP-REL-11 | HC-REL-11 | The default chip only selects: All Nearby always lists every facility, and a context never removes any | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart` |
| TP-HOSP-REL-12 | HC-REL-12 | A default chip with zero matches shows the no-results state with "Show all nearby" and does not switch chips on its own | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart`. Label differs in DESIGN §5: OPEN-07 |
| TP-HOSP-REL-13 | HC-REL-13 | Opened from Care or Settings the chip is All Nearby; opened from Reports it follows the report's risk and flags | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart` |

### 3.8 Map (§6)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-MAP-01 | HC-MAP-1, HC-MAP-2, HC-MAP-3 | Tile layer URL is `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, `userAgentPackageName` is `health.zmen.zmen_mobile`, and the text "© OpenStreetMap contributors" is visible | widget | PLANNED (P4) | planned: `apps/mobile/test/hospital_map_test.dart` (tile fetch faked) |
| TP-HOSP-MAP-02 | HC-MAP-4 | List cards and map markers come from the same filtered, sorted list: counts and order match under every chip and with a search term | widget | PLANNED (P4-7) | `hospital_map_test.dart` |
| TP-HOSP-MAP-03 | HC-MAP-5 | Tapping a marker selects its card and opens `HospitalDetailsSheet`. The sheet and marker components render correctly | widget | PLANNED (screen); COVERED (components) | screen: `hospital_map_test.dart`. Components: `core_data_widgets_test.dart` (ui-map) groups "MapMarker", "HospitalDetailsSheet" |
| TP-HOSP-MAP-04 | HC-MAP-6 | Tapping a card centers the map on its marker | widget | PLANNED (P4) | `hospital_map_test.dart` |
| TP-HOSP-MAP-05 | HC-MAP-7 | Directions opens a `geo:` URI for the facility's coordinates | widget | PLANNED | `find_hospital_page_test.dart` (fake launcher). `HospitalCard` callback firing is COVERED in `core_data_widgets_test.dart` (ui-map) "Call and Directions fire their callbacks" |
| TP-HOSP-MAP-06 | HC-MAP-8 | Call opens `tel:<phone>`. The Call button is hidden when `phone == null` (ruling m) | widget | PLANNED | `find_hospital_page_test.dart`. Existing component tests assert **disabled**, not hidden: see OPEN-05 |
| TP-HOSP-MAP-07 | HC-MAP-1..8 | On a device: tiles load, pan and zoom, markers match the list, directions open a maps app, call opens the dialer | manual | MANUAL (DEVICE) | Android emulator or phone. R-19 |

### 3.9 Privacy (§7)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-PRIV-01 | HC-PRIV-1 | The Overpass request contains coordinates rounded to 3 decimals, while `distanceKm` is computed from the exact device position (ruling h) | unit | PLANNED (ELE-27) | `facility_repository_test.dart`. Legacy `overpass_client_test.dart` "coordinates are sent unrounded" pins the old behaviour, which violates this rule. The legacy test changes with ELE-54 |
| TP-HOSP-PRIV-02 | HC-PRIV-2 | Coordinates and results are never written to Firestore, logs or analytics | unit, manual | PLANNED; MANUAL | `find_hospital_page_test.dart` (fake Firestore sees zero calls). Review: no analytics package in `pubspec.yaml`, no `print`/`debugPrint` of coordinates |
| TP-HOSP-PRIV-03 | HC-PRIV-3 | The screening context is used only to pick the chip; the Overpass request body contains nothing from it | unit | PLANNED (ELE-27) | `facility_repository_test.dart` (request body for different contexts is byte-identical) |
| TP-HOSP-PRIV-04 | HC-PRIV-4, DS-D9 | The privacy copy says location is sent to OpenStreetMap's Overpass service to find facilities | widget | PLANNED | planned: `apps/mobile/test/privacy_terms_test.dart` (see TP-DEC-09) |

### 3.10 Doctors (§8)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-HOSP-DOC-01 | HC-DOC-1 | Call a Doctor lists only `type == doctor` facilities from the same single `findNearby` call, with the relevance chip logic of §5 | widget | PLANNED | `call_doctor_page_test.dart` (fake repository call count is 1) |
| TP-HOSP-DOC-02 | HC-DOC-2, DS-D4 | A row shows name, specialty, distance and phone, and nothing else: no "on call", response time, photo, rating, review, "Verified" or "In-Network" | widget | PLANNED | `call_doctor_page_test.dart` (forbidden-text scan) |
| TP-HOSP-DOC-03 | HC-DOC-3 | With no doctor facilities the screen offers the hospital list and the phone dialer | widget | PLANNED | `call_doctor_page_test.dart` |
| TP-HOSP-DOC-04 | HC-DOC-4 | Coverage check at a Metro Manila, a Cebu and a provincial location (P5-8): results are plausible, the empty and sparse cases degrade gracefully | manual | MANUAL | Live Overpass from a real network; mock location only. Needs network |

## 4. States and decisions (DESIGN.md)

### 4.1 States (§5)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-STATE-01 | DS-ST-01 | Data screens show skeleton cards in the card shape while loading, not a full-page spinner | widget | PLANNED | planned: per screen (`history_page_test.dart`, `find_hospital_page_test.dart`, ...) |
| TP-STATE-02 | DS-ST-02 | History and Home empty state: icon, "No tests yet", "Test Now" button | widget | PLANNED | `history_page_test.dart`, `home_page_test.dart` |
| TP-STATE-03 | DS-ST-03 | Location denied: map card replaced by a panel with an explanation and an "Allow location" button. A "Search by city instead" action is contradicted by pan-and-search | widget | PLANNED (OPEN-03 for the second action) | `find_hospital_page_test.dart` |
| TP-STATE-04 | DS-ST-04 | Permanently denied: same panel, the button calls `openAppSettings()` | widget | PLANNED (P5-5) | `find_hospital_page_test.dart` |
| TP-STATE-05 | DS-ST-05 | Location services off: same panel, the button calls `openLocationSettings()` | widget | PLANNED (P5-5) | `find_hospital_page_test.dart` |
| TP-STATE-06 | DS-ST-06 | No results: "No matching facilities within 15 km" with "Show all facility types" and "Expand to 30 km". Expanding runs one new query at 30 km | widget | PLANNED (ELE-54) | `find_hospital_page_test.dart`. Action labels: OPEN-07 |
| TP-STATE-07 | DS-ST-07 | Network or Overpass error: inline card with Retry, previous results stay visible | widget | PLANNED | see TP-HOSP-ERR-07, TP-HOSP-ERR-08 |
| TP-STATE-08 | DS-ST-08 | Reports with an unknown verdict shows the Unknown `StatusPill` and "Result could not be classified" | widget | COVERED (pill); PLANNED (screen copy) | `core_surfaces_test.dart` (ui-map) "unknown: surfaceContainer, help icon". Screen copy: `test_result_page_test.dart` |
| TP-STATE-09 | DS-ST-09 | Camera denied: the viewport explains and offers "Choose from gallery" | widget | PLANNED | `ph_test_page_test.dart`, `semen_test_page_test.dart` |
| TP-STATE-10 | DS-ST-10 | Buttons: disabled is dimmed to 38 percent and inert; loading hides the label and blocks taps | widget | COVERED | `primary_button_test.dart`; `tonal_buttons_test.dart` (ui-map) |

### 4.2 Design decisions (§7)

| ID | Anchors | Case | Level | Status | Test file / blocker |
|---|---|---|---|---|---|
| TP-DEC-01 | DS-D1 | pH threshold is 7.2 only, with no upper bound; the range bar has a single threshold and no reference window | unit, widget | COVERED | `who_reference_test.dart` "flags low pH as abnormal at the WHO 2021 boundary"; `core_data_widgets_test.dart` (ui-map) "a single threshold has no reference window (D1)". Note: `TrendChart` draws a 7.2 to 8.0 band by default, tested in "the reference band covers 7.2 to 8.0 inside the plot": see OPEN-09 |
| TP-DEC-02 | DS-D2 | Concentration threshold is 16 M/mL | unit | COVERED | `who_reference_test.dart` "flags low concentration as abnormal at the WHO 2021 boundary" |
| TP-DEC-03 | DS-D3 | Phase 3 keeps the 0 to 100 unitless slider (no cm). A skipped value shows "Not recorded" | widget | COVERED (component); PLANNED (screen) | `core_surfaces_test.dart` (ui-map) "muted value renders italic (Not recorded)". Screen: `viscosity_test_page_test.dart`, `test_result_page_test.dart`. Today's report shows `n/a`: OPEN-10 |
| TP-DEC-04 | DS-D4 | No telehealth doctor, video visits, ratings, reviews, "Verified" or "In-Network" anywhere | widget | PLANNED | planned: `apps/mobile/test/removed_content_test.dart` (forbidden-text scan across screens) |
| TP-DEC-05 | DS-D5 | Edit Profile shows username, age and address only: no DOB, sex, insurance, Patient ID, "Verified Patient" or photo | widget | PLANNED | planned: `apps/mobile/test/edit_profile_page_test.dart`. Integration of the write: R-07 (BLOCKED, EMU) |
| TP-DEC-06 | DS-D6 | No notifications or theme toggles in Account Settings | widget | PLANNED | `account_settings_navigation_test.dart` |
| TP-DEC-07 | DS-D7 | See TP-HIST-07 | unit, integration | PLANNED; BLOCKED (EMU) | `history_entry_test.dart` |
| TP-DEC-08 | DS-D8 | No "Protocol Integrity", "Triplicate Confirmed", "WHO 6th Edition" or "Verified Benchmark Standard" copy | widget | PLANNED | `removed_content_test.dart` |
| TP-DEC-09 | DS-D9, HC-PRIV-4 | Privacy & Terms contains none of AES-256, HIPAA, 60-second erasure, on-device processing, "never uploaded", audits or cartridges, and does contain the three true statements (photos sent to the AI server and not stored; only derived numbers saved; location sent to OpenStreetMap) | widget | PLANNED | `privacy_terms_test.dart`. Today's `PrivacyPage`/`TermsPage` render as review goldens only |
| TP-DEC-10 | DS-D10 | Distances show km, never miles ("1.2 mi" in the PNG is replaced) | widget | PLANNED | `find_hospital_page_test.dart`, `home_page_test.dart` |

## 5. Traceability check

Purpose: prove that no flow, contract rule or design decision lacks a case.

Steps, run by hand with `grep` against `docs/test-plan.md`:

1. Anchor registry (section 6) lists every anchor with its source.
2. Forward check: every anchor ID in section 6 appears in the `Anchors` column of at least one case in sections 2 to 4. The expected number of unmatched anchors is 0.
3. Reverse check: every anchor ID used in a case exists in section 6, and every case has at least one anchor. Case IDs are unique.
4. File check: every path marked COVERED exists under `apps/mobile/test/` on `feat/qa` or `feat/ui-map`, and every COVERED test name quoted exists in that file.
5. Source check: re-count the anchors when a source file changes. A new bullet or table row in `hospitals.md`, a new flow step in `USER_FLOWS.md`, or a new row in `DESIGN.md` §5 and §7 needs a new anchor and a case.

Result of the last run (2026-10-10): 154 anchors (USER_FLOWS 56, hospitals contract 73, DESIGN 23, CLAUDE.md 2) and 141 cases.
Anchors with no case: 0. Anchors used but not in the registry: 0. Cases without an anchor: 0. Duplicate case IDs: 0.
Every test file marked COVERED exists on `feat/qa` or `feat/ui-map`, and every quoted test name was matched in its file.

## 6. Anchor registry

`..` in an anchor range means every number in the range.

### 6.1 USER_FLOWS.md (UF)

| Anchor | Source statement |
|---|---|
| UF-NAV-1 | Persistent five-slot bar: Home, History, Test, Maps, Settings |
| UF-NAV-2 | Test is an action that pushes the phase flow over the shell as a full-screen route |
| UF-NAV-3 | `AuthGate` branches: signed out, signed in unverified, signed in verified |
| UF-NAV-4 | Home links: avatar, View More, Call a Doctor, Start a Test Now |
| UF-NAV-5 | Settings links: Edit Profile, Privacy, Terms, Help & Guides, Log Out |
| UF-NAV-6 | Each tab keeps its own back stack |
| UF-NAV-7 | Tabs mount on first visit, so Maps does not prompt for location at sign-in |
| UF-SCR-01 | `LoginPage` |
| UF-SCR-02 | `SignUpPage` |
| UF-SCR-03 | `VerifyEmailScreen` |
| UF-SCR-04 | `HomePage` |
| UF-SCR-05 | `StartTestPage` |
| UF-SCR-06 | `PhTestPage` |
| UF-SCR-07 | `SemenTestPage` |
| UF-SCR-08 | `ViscosityTestPage`, optional |
| UF-SCR-09 | `FinishedTestPage`, persists the assessment |
| UF-SCR-10 | `TestResultPage` |
| UF-SCR-11 | `HistoryPage` |
| UF-SCR-12 | `HistoryDetailPage` |
| UF-SCR-13 | `AccountSettingsPage` |
| UF-SCR-14 | `EditProfilePage` |
| UF-SCR-15 | `CallDoctorPage` |
| UF-SCR-16 | `FindHospitalPage` |
| UF-SCR-17 | `HelpPage` |
| UF-SCR-18 | `PrivacyPage` |
| UF-SCR-19 | `TermsPage` |
| UF-SCR-NB | Pages listed under "Not built" have no route |
| UF-F1-1 | Flow 1: launch routes by auth state |
| UF-F1-2 | Sign up creates the user, sends verification, creates `/users/{uid}` |
| UF-F1-3 | Firestore rules require a verified email before assessment or history writes |
| UF-F1-4 | Debug-only "Preview UI (skip sign-in)", compiled out of release |
| UF-F1-5 | App never blocks on Firebase when unconfigured; repositories return empty |
| UF-F2-1 | Flow 2 screen sequence |
| UF-F2-2 | Each phase posts to its endpoint |
| UF-F2-3 | `TestFlowState` carries results forward; a viscosity failure does not cost earlier scans |
| UF-F2-4 | Viscosity optional: skip sends midpoint and records null |
| UF-F2-5 | `PhTestPage` fires `GET /health` in `initState` |
| UF-F2-6 | `FinishedTestPage` writes assessment and history in one `WriteBatch` |
| UF-F3-1 | Home preview limit 4 |
| UF-F3-2 | History list limit 20 |
| UF-F3-3 | Tap a row fetches `pro_assessments/{sourceId}` |
| UF-F3-4 | Detail renders through `TestResultPage`, dated when the test was taken |
| UF-F3-5 | Both lists carry the disclaimer |
| UF-F3-6 | Device-kit section renders its empty state |
| UF-F4-1 | Call a Doctor sheet: Find Urologists Nearby or Open Phone Dialer |
| UF-F4-2 | Find a Hospital opens `FindHospitalPage` |
| UF-F4-3 | Location permission requested through geolocator |
| UF-F4-4 | Overpass query and rough-distance sort (superseded by the contract) |
| UF-F4-5 | Directions (`geo:`) and Call (`tel:`) hand off to the device |
| UF-F4-6 | Nothing is persisted; a fresh open is a fresh query |
| UF-LAY-1 | `PhoneFrame` caps the app at 480 and centres it on web |
| UF-LAY-2 | Reference frame is 393x852 |
| UF-ERR-1 | Network-backed screens show messages inline |
| UF-ERR-2 | Cold-start timeout suggests retry |
| UF-ERR-3 | Permission denial explains what is needed |
| UF-ERR-4 | A failed history write still shows the report |

### 6.2 hospitals.md (HC)

| Anchor | Source statement |
|---|---|
| HC-DEC-1 | P1-4: `flutter_map` + `latlong2`, OSM raster tiles |
| HC-DEC-2 | P1-5: live Overpass query, nothing stored |
| HC-DEC-3 | Platform: Android only |
| HC-DEC-4 | Region: Philippines (km, +63) |
| HC-DEC-5 | P1-6: server `around:` filter, client haversine and sort |
| HC-DEC-6 | No `hospitals` collection, no new rules |
| HC-DATA-1 | `FacilityType` and `Specialty` enums |
| HC-DATA-2 | `id` is the OSM id, stable across queries |
| HC-DATA-3 | `name` never empty; unnamed excluded |
| HC-DATA-4 | `type` field |
| HC-DATA-5 | `specialties` field, may be empty |
| HC-DATA-6 | `lat` and `lon` fields |
| HC-DATA-7 | `distanceKm` haversine from the query center, at least 0 |
| HC-DATA-8 | `phone` raw, null if absent |
| HC-DATA-9 | `address` composed, null if no parts |
| HC-DATA-10 | `openingHours` raw, null if absent |
| HC-TAG-1 | Type mapping and precedence hospital, clinic, doctor |
| HC-TAG-2 | Specialty mapping and normalisation |
| HC-TAG-3 | Phone: `phone`, then `contact:phone` |
| HC-TAG-4 | Address composition |
| HC-TAG-5 | Coordinates from node or `center`; 0 is valid |
| HC-TAG-6 | Elements without coordinates or name are dropped |
| HC-REPO-1 | Sorted by distance, then name, then id |
| HC-REPO-2 | At most 100 results |
| HC-REPO-3 | Returns `[]` when nothing is found |
| HC-REPO-4 | Throws `FacilityException` on failure |
| HC-REPO-5 | New independent implementation; legacy client unchanged until ELE-54 |
| HC-REPO-6 | `out center 500`, then sort and cap, so the nearest are never dropped |
| HC-REPO-7 | Other non-200 and a 200 without `elements` are `badResponse` |
| HC-REPO-8 | `FakeFacilityRepository` fixtures, empty and each error |
| HC-REPO-9 | Filtering is client-side; chips never requery |
| HC-REPO-10 | `FacilityQuery` ranges and radius default 15, max 50 |
| HC-ERR-1 | `network` kind and UI |
| HC-ERR-2 | `timeout` kind (30 s) and UI |
| HC-ERR-3 | `rateLimited` kind (429, 504) and UI |
| HC-ERR-4 | `serverError` kind (other 5xx) and UI |
| HC-ERR-5 | `badResponse` kind and UI |
| HC-ERR-6 | Empty result is not an error |
| HC-ERR-7 | Previous results remain on a failed refetch (DESIGN §5, ruling g) |
| HC-LOC-1 | `LocationStatus` values drive states |
| HC-LOC-2 | `LocationService` is separate and fakeable |
| HC-LOC-3 | Pan-and-search fallback centered on Metro Manila, "Search this area" |
| HC-LOC-4 | Search field filters loaded facilities by name on the client |
| HC-LOC-5 | `current()` only when granted |
| HC-REL-1 | No context gives All Nearby |
| HC-REL-2 | `risk == high` gives Urology |
| HC-REL-3 | `risk == low` with abnormal concentration gives Fertility |
| HC-REL-4 | `risk == low` with only abnormal pH gives Urology |
| HC-REL-5 | `risk == low` with all normal gives All Nearby |
| HC-REL-6 | `risk == unknown` gives All Nearby |
| HC-REL-7 | All Nearby chip matches everything |
| HC-REL-8 | Urology chip: urology or andrology |
| HC-REL-9 | General Hospital chip: `type == hospital` |
| HC-REL-10 | Fertility chip: fertility or andrology |
| HC-REL-11 | Relevance never hides facilities |
| HC-REL-12 | Zero-match default chip shows no-results with "Show all nearby", no silent switch |
| HC-REL-13 | Context source: none from Care or Settings, from the report otherwise |
| HC-MAP-1 | OSM tile URL |
| HC-MAP-2 | `userAgentPackageName` is `health.zmen.zmen_mobile` |
| HC-MAP-3 | Visible "© OpenStreetMap contributors" attribution |
| HC-MAP-4 | List and markers share one filtered, sorted list |
| HC-MAP-5 | Marker tap selects the card and opens the details sheet |
| HC-MAP-6 | Card tap centers the map |
| HC-MAP-7 | Directions via `geo:` |
| HC-MAP-8 | Call via `tel:`, hidden when `phone == null` |
| HC-PRIV-1 | Coordinates sent rounded to 3 decimals, only in the Overpass request |
| HC-PRIV-2 | Coordinates and results never written to Firestore, logs or analytics |
| HC-PRIV-3 | Screening result stays on device and is never sent to Overpass |
| HC-PRIV-4 | Privacy copy states location goes to OpenStreetMap Overpass |
| HC-DOC-1 | Call a Doctor lists `type == doctor` from the same single `findNearby` |
| HC-DOC-2 | Rows show name, specialty, distance, phone only |
| HC-DOC-3 | No doctors: offer the hospital list and the dialer |
| HC-DOC-4 | QA checks Metro Manila, Cebu and a provincial location |

### 6.3 DESIGN.md and CLAUDE.md (DS, CL)

| Anchor | Source statement |
|---|---|
| DS-NAV-1 | §2 navigation: Home, History, Test FAB, Care, Settings; Care opens `CallDoctorPage` |
| DS-NAV-2 | §2 navigation: other entry points push `FindHospitalPage` |
| DS-PNG-1 | §2 each screen matches its PNG at 393x852 |
| DS-ST-01 | §5 loading |
| DS-ST-02 | §5 empty History and Home |
| DS-ST-03 | §5 location denied |
| DS-ST-04 | §5 permanently denied |
| DS-ST-05 | §5 location services off |
| DS-ST-06 | §5 no results |
| DS-ST-07 | §5 network or Overpass error |
| DS-ST-08 | §5 unknown verdict |
| DS-ST-09 | §5 camera denied |
| DS-ST-10 | §5 disabled and loading buttons |
| DS-D1 | §7 pH threshold 7.2 |
| DS-D2 | §7 concentration threshold 16 |
| DS-D3 | §7 viscosity slider, "Not recorded" |
| DS-D4 | §7 no telehealth, ratings, "Verified", "In-Network" |
| DS-D5 | §7 Edit Profile existing fields only |
| DS-D6 | §7 no notification or theme toggles |
| DS-D7 | §7 history entries store the metrics |
| DS-D8 | §7 no unmeasured claims |
| DS-D9 | §7 privacy copy drops unfulfilled claims |
| DS-D10 | §7 km, not miles |
| CL-DISC-1 | CLAUDE.md: every result surface carries the disclaimer |
| CL-ENV-1 | CLAUDE.md: tests use the emulator and never `zmen-fc15b` |

## 7. Rulings and open ambiguities

### 7.1 Rulings (Lead, 2026-10-10)

These decide which source is the oracle.
They are not repeated in the cases.

| Ruling | Decision |
|---|---|
| a | `DESIGN.md` wins on navigation (Care). `USER_FLOWS.md` is stale (ELE-45, ELE-62) |
| b | `DESIGN.md` and the contract win over `USER_FLOWS.md` on Privacy & Terms and on the Find a Hospital query |
| c | The contract was approved at ELE-5 |
| d | Radius 30 km is allowed (max 50). A radius change requeries. A chip change never does |
| e | No automatic retry or backoff. The user presses Retry. 504 maps to `rateLimited` |
| f | The new repository's timeout oracle is the contract's 30 s |
| g | On a failed refetch the previous results stay visible |
| h | `distanceKm` uses exact coordinates; only the request is rounded |
| k | Name comes from the `name` tag. Type precedence is hospital, clinic, doctor |
| l | The new `Facility` keeps lat/lon 0. Only missing coordinates drop an element. F-2 is a legacy quirk |
| m | A null phone hides the Call button |
| o | The disclaimer is required on Reports, History detail and anywhere else a screening result shows. Not on Find a Hospital or Call a Doctor |
| p | The skip value is read from the code: `50.0` sent, `null` stored |
| r | D3 wins over the general "the PNG wins" rule |

### 7.2 Open, unresolved

These are not guessed.
The affected cases wait for an answer.

| ID | Question | Affects |
|---|---|---|
| OPEN-01 | Relevance row precedence (ruling i): for `risk == low` with both `phAbnormal` and `concentrationAbnormal`, is the answer Fertility (by row order)? What about `risk == high` with abnormal flags? ELE-17 settles it | TP-HOSP-REL-02, -03 |
| OPEN-02 | Is chip matching as written intended (ruling j)? Facilities with an empty `specialties` set never appear under Urology or Fertility. A clinic tagged `general` never matches General Hospital. Andrology appears under both Urology and Fertility | TP-HOSP-REL-08, -09, -10 |
| OPEN-03 | DESIGN §5 still lists "Search by city instead" for denied permission, but ELE-7 decided pan-and-search with no geocoding and a name-only search field (contract §4, DESIGN §4). Which wins for that action? | TP-STATE-03 |
| OPEN-04 | Behaviour of `FacilityQuery` above `radiusKm` 50 or with out-of-range lat/lon is not stated (clamp, throw, or reject) | TP-HOSP-REPO-10 |
| OPEN-05 | Component vs contract: `HospitalCard` and `HospitalDetailsSheet` tests (`core_data_widgets_test.dart`, ui-map) assert Call is **disabled** without a phone. The contract (ruling m) says the button is **hidden**. Owner: Frontend, via a `contract` comment | TP-HOSP-MAP-06 |
| OPEN-06 | `+63` phone normalisation (ruling m). The contract says region is +63, but `phone` is raw OSM text. Is a number shown and dialed as stored? | TP-HOSP-DEC-04, TP-HOSP-MAP-06 |
| OPEN-07 | Action labels in the no-results state: contract says "Show all nearby"; DESIGN §5 says "Show all facility types" | TP-HOSP-REL-12, TP-STATE-06 |
| OPEN-08 | Overpass `out center 500` returns elements in no distance order. In an area with more than 500 matches, the server cap can drop the nearest ones before the client sorts, contrary to the contract's claim | TP-HOSP-REPO-02 |
| OPEN-09 | DESIGN §3 `TrendChart` draws a 7.2 to 8.0 pH band while D1 says 7.2 is the only threshold. `core_data_widgets_test.dart` pins the band | TP-DEC-01 |
| OPEN-10 | Missing-viscosity copy: `USER_FLOWS.md` says `n/a`, D3 says "Not recorded". The current `TestResultPage` shows `n/a` (`test_result_page.dart:121-133`) | TP-TEST-06, TP-DEC-03 |
| OPEN-11 | Distance display format (decimals, "m" below 1 km) is not specified | TP-DEC-10 |
| OPEN-12 | Behaviour when the fallback fetch for an old history entry (D7) fails or the assessment doc is missing (ruling q) | TP-HIST-07 |

### 7.3 Findings to report (not fixed by QA)

- The old `OverpassClient` sends unrounded coordinates (pinned in `overpass_client_test.dart`). The contract requires 3 decimals. The new repository must change this (TP-HOSP-PRIV-01).
- `facility_test.dart` (ui-map) does not assert clinic-over-doctor or hospital-over-doctor precedence (TP-HOSP-TAG-02).

## 8. Not verifiable in this environment

- Anything marked `DEVICE`: no Android SDK in WSL.
- Anything marked `EMU`: blocked until Java 21 is installed (ELE-8).
- Goldens are never counted as verification.
- AI server `pytest` needs Python 3.11 (`docs/SETUP.md`).
