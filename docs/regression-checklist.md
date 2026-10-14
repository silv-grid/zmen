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

| ID | Feature | Audit status | Verified by | Test file | Notes |
|---|---|---|---|---|---|
| R-01 | Email/password sign up, sign in, sign out | Works, untested | integration | planned: `apps/mobile/integration_test/auth_test.dart` | Against the Auth emulator |
| R-02 | Email verification gate | Works, untested | integration, rules | planned: `apps/mobile/integration_test/auth_test.dart` | Rules require `email_verified`; test both the gate screen and a rejected write |
| R-03 | Password reset | Works, untested | integration | planned: `apps/mobile/integration_test/auth_test.dart` | `AuthRepository.sendPasswordReset`; check the emulator's reset-code output |
| R-04 | Unconfigured-Firebase fallback | Works | unit | planned: `apps/mobile/test/firebase_status_test.dart` | Repositories must return empty, not throw |
| R-05 | Debug "Preview UI" skip sign-in | Works | manual | none | `kDebugMode` only. Confirm the button is absent in a release build |
| R-06 | `/users/{uid}` profile create | Works, untested | integration, rules | planned: `apps/mobile/integration_test/profile_test.dart` | Created by `AuthRepository.signUp` |
| R-07 | Edit Profile (username, age, address) | Works, untested | integration | planned: `apps/mobile/integration_test/profile_test.dart` | Writes to Firestore directly, bypassing the repository. `age` and `address` are missing from `FIRESTORE_SCHEMA.md` |
| R-08 | Test flow: reminders, pH, semen, viscosity, finished, report | Works | unit | `apps/mobile/test/test_flow_state_test.dart`, `apps/mobile/test/motion_test.dart` | Covers state carry-forward, optional viscosity, phase progress. Screen navigation is only covered by goldens, so add a manual walk-through |
| R-09 | pH detection (AI server) | Works, uncalibrated | unit | `services/ai-server/tests/test_ph_identifier.py`, `services/ai-server/tests/test_api.py` | Accuracy is not asserted (uncalibrated, `SCORING.md` §1). Needs Python 3.11 |
| R-10 | Sperm concentration (AI server) | Works, known inherited bug | unit | `services/ai-server/tests/test_concentration.py` | Pins the original formula. Nothing covers the `num_detections` vs `valid_detections` bug, see below |
| R-11 | Classification Normal/BPH | Works | unit | `services/ai-server/tests/test_api.py` | Only a healthy sample is covered (`test_classifies_a_healthy_sample_as_normal`). No BPH case; model provenance unknown |
| R-12 | WHO metric status | Works | unit | `apps/mobile/test/who_reference_test.dart` | Boundaries at pH 7.2 and 16 M/mL |
| R-13 | Risk mapping low/high/unknown | Works | unit | `apps/mobile/test/risk_level_test.dart` | |
| R-14 | Save assessment + history (one `WriteBatch`) | Works, untested against Firestore | integration, rules | planned: `apps/mobile/integration_test/assessment_history_test.dart` | Assert both docs are written together and that a failed batch writes neither |
| R-15 | History list (limit 20) and Home preview (limit 4) | Works | unit, integration | `apps/mobile/test/history_mapping_test.dart` | Existing test covers mapping only. The 20 and 4 limits need the emulator: planned `integration_test/assessment_history_test.dart` |
| R-16 | History detail reopens full report | Works, untested against Firestore | integration | planned: `apps/mobile/integration_test/assessment_history_test.dart` | `getAssessment`; mapping side is covered by `history_mapping_test.dart` |
| R-17 | Device kit results | Stubbed | manual | none | Always empty by design. Re-check that it stays empty with no crash |
| R-18 | Call a Doctor sheet (urologists nearby, dialer) | Works, untested | manual | none | Needs a device with a dialer. Data source is the same Overpass client as R-19 |
| R-19 | Find a Hospital (GPS + Overpass, list only, no map) | Works, untested | unit, manual | `apps/mobile/test/overpass_facility_repository_test.dart` (request, query validation, parsing, filtering, cap, sort, errors) and `apps/mobile/test/facility_test.dart` | Parse and sort with a fake HTTP client, no live network. GPS permission states are manual. Behaviour will change under `docs/contracts/hospitals.md` |
| R-20 | Help & Guides videos | Stubbed | manual | none | Expect a SnackBar and no crash |
| R-21 | Testing kit ordering | Stubbed | manual | none | Expect a SnackBar on Home |
| R-22 | Privacy, Terms | Works (static) | manual | none | Screens render and scroll. Golden renders exist as review artifacts only |
| R-23 | Firestore security rules | Written, untested | rules | planned: `apps/mobile/integration_test/rules/` | Tooling choice (no new dependency without approval) goes to the test plan. Cover: owner-only read/write, unverified email denied, unauthenticated denied |
| R-24 | Firestore indexes | Written, not deployed | rules | planned: `apps/mobile/integration_test/rules/` | Emulator loads `firebase/firestore.indexes.json`; the History and Home queries must run without an index error. Deploying is not allowed |
| R-25 | AI server API-key guard, lazy model loading | Works per README | unit | `services/ai-server/tests/test_api.py` | Lazy loading is covered (`test_stays_up_when_a_model_cannot_load`, `test_an_unloadable_model_is_503_not_500`). The API-key guard is **not** covered: the tests force `REQUIRE_API_KEY=false`. Planned: `services/ai-server/tests/test_api_key.py` |
| R-26 | CI | Missing | manual | none | No `.github/workflows`. Tracked as a gap, not a test. `scripts/verify.sh` (P2-6) is the interim pass/fail command |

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
- AI server `pytest`: needs Python 3.11, WSL has 3.14 (`docs/SETUP.md`).
- Emulator-based rows (R-01 to R-03, R-06, R-07, R-14 to R-16, R-23, R-24): blocked until Java 21 is installed (ELE-8).
