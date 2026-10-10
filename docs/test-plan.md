# Test Plan

Owner: QA.
Scope grows as Phase 2 issues land. This file currently documents the pass/fail command only.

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

Not included: AI server `pytest` (needs Python 3.11, see `docs/SETUP.md`).

When rules or integration tests are added, the issue that adds them also fills in `run_rules_tests` or `run_integration_tests` in `scripts/verify.sh`.
Until then those steps print a SKIP even if the emulator is up.
