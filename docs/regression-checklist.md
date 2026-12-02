# Regression Checklist (P2-1)

Derived from the "Features" table in `docs/handoff-audit.md` (audited against tag `baseline-handoff`).
Every row of that table appears here, in the same order.

Owner: QA.
Update rule: when a planned test lands, replace `planned:` with the real path and keep the row.

## Legend

Verified by:
- **unit**: Dart unit or widget test (`apps/mobile/test/`), or pytest (`services/ai-server/tests/`). No network, no Firebase.
- **rules**: Firestore security rules exercised against the emulator.
- **integration**: runs the app code against the Firebase Emulator Suite (auth 9099, firestore 8080, `demo-` project ID). Never `zmen-fc15b`.
- **manual**: checked by a person on an Android device or emulator.

Test file:
- A plain path exists today.
- `planned: <path>` does not exist yet. The path is a proposal, not a commitment, and no Linear issue is implied.
- `none` means nothing automated is planned for the row.

Goldens (`test/screens_golden_test.dart`) are review screenshots, skipped by `dart_test.yaml`.
They are not assertions and never count as verification.

## Checklist

| ID | Feature | Audit status | Verified by | Test file | Status (1ea6b65) | Notes |
|---|---|---|---|---|---|---|
| R-01 | Email/password sign up, sign in, sign out | Works, untested | integration | planned: `apps/mobile/integration_test/auth_test.dart`. Unit only for error notes: `apps/mobile/test/auth_screens_test.dart` | DEFERRED (device) | Against the Auth emulator. No auth integration test exists yet |
| R-02 | Email verification gate | Works, untested | integration, rules | `firebase/test/firestore.rules.test.js` (unverified create denied). Gate screen: planned `apps/mobile/integration_test/auth_test.dart`; "not verified yet" note: `apps/mobile/test/auth_screens_test.dart` | PASS (rules), DEFERRED (gate screen, device) | Rules require `email_verified`; rejected write is covered |
| R-03 | Password reset | Works, untested | integration | planned: `apps/mobile/integration_test/auth_test.dart` | DEFERRED (device) | `AuthRepository.sendPasswordReset`; check the emulator's reset-code output |
| R-04 | Unconfigured-Firebase fallback | Works | unit | `apps/mobile/test/firebase_status_test.dart`, `apps/mobile/test/firebase_emulator_test.dart` | PASS (unit) | Repositories must return empty, not throw |
| R-05 | Debug "Preview UI" skip sign-in | Removed (ELE-89) | automated | test/login_no_preview_test.dart, test/ele89_qa_test.dart | OBSOLETE | Button and debug caption removed from Login by ELE-89. Absence is now asserted by widget tests; no manual release-build check needed |
| R-06 | `/users/{uid}` profile create | Works, untested | integration, rules | `firebase/test/firestore.rules.test.js` (users document, incl. ELE-75). Integration: planned `apps/mobile/integration_test/profile_test.dart` | PASS (rules), DEFERRED (signUp write, device) | Created by `AuthRepository.signUp` |
| R-07 | Edit Profile (username, age, address) | Works, untested | unit, integration, rules | `apps/mobile/test/edit_profile_page_test.dart` (form, validation, save and load states), `firebase/test/firestore.rules.test.js` (users update). Integration: planned `apps/mobile/integration_test/profile_test.dart` | PASS (unit, rules), DEFERRED (real Firestore write, device) | Unit tests use an injected loader and saver, so the real write is not exercised |
| R-08 | Test flow: reminders, pH, semen, viscosity, finished, report | Works | unit | `apps/mobile/test/test_flow_state_test.dart`, `apps/mobile/test/motion_test.dart`, plus page tests `start_test_page_test.dart`, `ph_test_page_test.dart`, `semen_test_page_test.dart`, `viscosity_test_page_test.dart`, `test_result_page_test.dart` | PASS (unit) | Covers state carry-forward, optional viscosity, phase progress and each page. A full device walk-through is still manual (DEFERRED) |
| R-09 | pH detection (AI server) | Works, uncalibrated | unit | `services/ai-server/tests/test_ph_identifier.py`, `services/ai-server/tests/test_api.py` | PASS (pytest, Py 3.11.17, TF 2.18.0) | Accuracy is not asserted (uncalibrated, `SCORING.md` §1) |
| R-10 | Sperm concentration (AI server) | Works, known inherited bug | unit | `services/ai-server/tests/test_concentration.py` | PASS (pytest, Py 3.11.17, TF 2.18.0) | Pins the original formula. No test mentions `valid_detections`, so the `num_detections` bug is NOT COVERED. The TFLite detector is NOT COVERED with the real model: `TestSpermCount` only runs the failure paths (unloadable model gives 503, empty upload rejected) and no test runs inference |
| R-11 | Classification Normal/BPH | Works | unit | `services/ai-server/tests/test_api.py` | PASS (pytest, Py 3.11.17, TF 2.18.0) | Only a healthy sample is covered. No BPH case; model provenance unknown |
| R-12 | WHO metric status | Works | unit | `apps/mobile/test/who_reference_test.dart` | PASS (unit) | Boundaries at pH 7.2 and 16 M/mL |
| R-13 | Risk mapping low/high/unknown | Works | unit | `apps/mobile/test/risk_level_test.dart`, `apps/mobile/test/risk_level_colors_test.dart`, `apps/mobile/test/ele69_qa_test.dart` | PASS (unit) | |
| R-14 | Save assessment + history (one `WriteBatch`) | Works, untested against Firestore | integration, rules | `apps/mobile/integration_test/pro_assessment_repository_test.dart` (batch, same timestamp, unverified rejected), `firebase/test/firestore.rules.test.js` (create needs `email_verified`) | PASS (rules), DEFERRED (batch test, device) | The integration file exists but cannot run without a device |
| R-15 | History list (limit 20) and Home preview (limit 4) | Works | unit, integration | `apps/mobile/test/history_mapping_test.dart`, `apps/mobile/test/history_page_test.dart`, `apps/mobile/test/home_data_test.dart`; limit 20 in `apps/mobile/integration_test/pro_assessment_repository_test.dart` | PASS (unit: mapping, grouping), DEFERRED (query limits, device) | No test found for the Home limit of 4 at the query level |
| R-16 | History detail reopens full report | Works, untested against Firestore | integration | `apps/mobile/integration_test/pro_assessment_repository_test.dart` (`getAssessment`); mapping: `apps/mobile/test/history_mapping_test.dart` | PASS (unit: mapping), DEFERRED (getAssessment, device) | |
| R-17 | Device kit results | Removed (ELE-114); future if a kit sync returns | unit | `apps/mobile/test/ele114_qa_test.dart` (no kit section on History in any state) | PASS (unit) | Section removed from History; restore point 5715374. The Buy Kit "Coming To You Soon" page is separate and untouched (see `buy_kit_page_test.dart`) |
| R-18 | Call a Doctor sheet (urologists nearby, dialer) | Works, untested | unit, manual | `apps/mobile/test/call_doctor_page_test.dart`, `apps/mobile/test/facility_actions_test.dart` (tel: launch, SnackBar on failure) | PASS (unit, fake launcher), DEFERRED (real dialer, device) | Data source is the same Overpass client as R-19 |
| R-19 | Find a Hospital (GPS + Overpass, list only, no map) | Works, untested | unit, manual | `apps/mobile/test/overpass_facility_repository_test.dart`, `apps/mobile/test/facility_test.dart`, `apps/mobile/test/find_hospital_page_test.dart`, `apps/mobile/test/location_gate_test.dart`, `apps/mobile/test/location_permission_states_test.dart`, `apps/mobile/test/geolocator_location_service_test.dart` | PASS (unit), DEFERRED (real GPS and map, device) | Fake HTTP client and fake location service, no live network |
| R-20 | Help & Guides videos | Stubbed | unit | `apps/mobile/test/help_page_test.dart` (not-bundled SnackBar) | PASS (unit) | |
| R-21 | Testing kit ordering | Stubbed | unit | `apps/mobile/test/home_page_test.dart` (coming-soon SnackBar) | PASS (unit) | |
| R-22 | Privacy, Terms | Works (static) | unit | `apps/mobile/test/privacy_terms_page_test.dart` | PASS (unit) | Renders, disclaimer and data-flow claims. Goldens remain review artifacts only |
| R-23 | Firestore security rules | Written, untested | rules | `firebase/test/firestore.rules.test.js` (71 tests, run by `scripts/verify.sh`) | PASS (rules) | Owner-only read/write, unverified denied, unauthenticated denied, update/delete denied, other paths denied |
| R-24 | Firestore indexes | Written, not deployed | rules | none: planned `apps/mobile/integration_test/rules/` was not created | NOT COVERED | No test loads `firebase/firestore.indexes.json` or runs the History and Home queries. The orderBy query is only exercised in the deferred integration file. Deploying is not allowed |
| R-25 | AI server API-key guard, lazy model loading | Works per README | unit | `services/ai-server/tests/test_api.py` | PASS (pytest, Py 3.11.17, TF 2.18.0) | Lazy loading tests exist. The API-key guard is NOT COVERED: tests force `REQUIRE_API_KEY=false` and no `test_api_key.py` exists |
| R-26 | CI | Missing | manual | `.github/workflows/verify.yml` now exists (flutter pub get, analyze/test, rules via emulators:exec) | NOT RUN (workflow never executed here; pytest not in it) | `scripts/verify.sh` is the interim pass/fail command. Execution on GitHub cannot be verified from here |

## Status key (as of 1ea6b65)

- **PASS (kind)**: the test was run green in the Lead's `scripts/verify.sh` run on 1ea6b65 (analyze PASS, `flutter test` +1213 ~1, rules 71/71).
- **DEFERRED (device)**: needs a device or the Android emulator, which agents may not run. Labelled `emulator-deferred`, run by the user at the end of the project.
- **PASS (pytest)**: AI server rows were run green by QA at abe5486 (`pytest -v`, 51 passed, Python 3.11.17, TF 2.18.0).
- **NOT RUN**: a test exists but could not be run here.
- **NOT COVERED**: nothing tests it.
- Mixed cells list each part separately.

## Cross-links to the test plan

`docs/test-plan.md` (ELE-20) holds the flow, contract and design-state cases.
The R-xx rows above stay the audit view; the plan cases below carry the detail.

| Row | Test-plan cases |
|---|---|
| R-01, R-02, R-03, R-06 | TP-AUTH-01, TP-AUTH-03, TP-AUTH-04 |
| R-04 | TP-AUTH-06 |
| R-05 | TP-AUTH-05 |
| R-07 | TP-DEC-05 |
| R-08 | TP-TEST-01 to TP-TEST-07, TP-TEST-10 |
| R-14 | TP-TEST-08, TP-TEST-09 |
| R-15, R-16 | TP-HIST-01 to TP-HIST-04 |
| R-17 | TP-HIST-06 |
| R-18, R-19 | TP-CALL-01 to TP-CALL-06, TP-HOSP-LOC-06, TP-HOSP-MAP-07 |
| R-20, R-21 | TP-SCR-03 |
| R-22 | TP-SCR-01, TP-DEC-09 |
| R-23, R-24 | TP-AUTH-03, TP-HIST-02, TP-HOSP-DEC-06 |

## Known defects to keep covered

These are recorded in the audit and must get a failing regression test before the owner fixes them.

1. Concentration uses `num_detections` instead of `valid_detections` (`SCORING.md` §2). Covered by R-10 once a test is added.
2. Find a Hospital sorts by squared degrees, not km, and shows no distance (R-19).
3. Edit Profile writes to Firestore directly, bypassing the repository layer (R-07).
4. `FIRESTORE_SCHEMA.md` omits the `age` and `address` fields (R-07).
5. The AI server API-key guard has no test (R-25).

## Not verifiable in this environment

- `flutter run` and any device check: no Android SDK in WSL (see the audit).
- AI server `pytest` now runs (51 passed, Python 3.11.17, TF 2.18.0). On Linux, use a Python 3.11 venv in `services/ai-server/.venv`, created with `uv venv --python 3.11 .venv`, then `python -m pytest -v` from `services/ai-server`.
- Emulator-based rows (R-01 to R-03, R-06, R-07, R-14 to R-16, R-23, R-24): deferred to the device run. The one integration file that exists is `apps/mobile/integration_test/pro_assessment_repository_test.dart`.
