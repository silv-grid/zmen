# ZMEN: agent instructions

Flutter app (`apps/mobile`) + FastAPI AI server (`services/ai-server`) + Firebase Auth/Firestore (Spark plan, project `zmen-fc15b`).
Current effort: UI revamp to the PNGs in `ui/` plus an embedded hospital map. Plan: `task.md`. Status and scope: **Linear** project "Zmen: UI Revamp + Hospital Map" (Linear wins over any file).

## Read first, at the start of every issue

Do not rely on earlier conversation. Re-read these every time:

1. This file
2. Your Linear issue (description, acceptance criteria, comments)
3. `docs/DESIGN.md` (UI work). **The PNG in `ui/` wins** over the doc
4. `docs/contracts/hospitals.md` (anything touching facilities, location or the map)
5. As needed: `docs/handoff-audit.md`, `docs/ARCHITECTURE.md`, `docs/SCORING.md`, `docs/USER_FLOWS.md`, `docs/FIRESTORE_SCHEMA.md`

`docs/legacy-*.md` and `legacy/` are historical. Never build from them.

## Ownership

| Agent | Worktree / branch | Owns | Must not touch |
|---|---|---|---|
| Lead | main repo / `feat/ui-map` | Linear, contracts, `CLAUDE.md`, merging, all worktrees, branches and tmux windows | Feature code |
| Backend | `../zmen-be` / `feat/backend` | `lib/data/`, `lib/features/*/domain/`, `firebase/`, emulator setup | UI widgets and screens |
| Frontend | `../zmen-fe` / `feat/frontend` | `lib/core/`, `lib/features/*/presentation/`, theme, navigation, map UI | `firebase/`, `lib/data/` (request changes via contract) |
| QA | `../zmen-qa` / `feat/qa` | Verifies Frontend issues. `test/`, `integration_test/`, `docs/qa-findings.md`, `docs/test-plan.md`, `scripts/verify.sh` | App code (report bugs, don't fix) |
| QA2 | `../zmen-qa2` / `feat/qa2` | Verifies Backend issues. Only new `test/eleNN_qa_test.dart` files for its own issues | Existing test files, `docs/qa-findings.md`, `docs/test-plan.md`, `scripts/verify.sh` (send findings to the Lead instead), app code, the Firebase emulator |

The two QA agents never share a file, a branch or a scratch folder. QA scratch exports go in `../qa-scratch-<issue>`, QA2's in `../qa2-scratch-<issue>`.

Need something outside your area? Write it in a Linear comment tagged for the owner, or propose a change to `docs/contracts/*.md` with the `contract` label. Do not edit the other area's files.

## Commands

```bash
cd apps/mobile
flutter pub get
flutter analyze
flutter test
flutter test test/screens_golden_test.dart --update-goldens --run-skipped   # goldens, only when the issue says so
scripts/verify.sh   # from the repo root: analyze + test, plus rules/integration tests when the emulator is up; prints PASS/FAIL/SKIP per step, exit 1 on any FAIL
```

AI server tests need Python 3.11 (`docs/SETUP.md`).

`npm`, `firebase` (via nvm) and `ANDROID_HOME` are set in `~/.bashrc`, so they only resolve in interactive shells. From a non-interactive shell, run them as `bash -ic '<command>'`.

## Environment (P0-9)

- **No Android emulator for agents** (user decision 2026-10-10; it crashed WSL, which has 7 GB RAM). Never boot one or run `flutter run` / `flutter test integration_test`. Work that needs a device carries the Linear label `emulator-deferred`; the user runs it at the end of the project.
- **The Firebase Emulator Suite is allowed** (`firebase/firebase.json`: auth 9099, firestore 8080, project `demo-zmen`). The Lead starts and stops it, with the JVM heap capped (`JAVA_TOOL_OPTIONS=-Xmx512m`). `scripts/verify.sh` SKIPs the emulator steps when it is down.
- `zmen-fc15b` is production. Never use it for testing and never write to it.
- There is no dev Firebase project yet. Until one exists, real-device checks must not sign in or write data.
- Target platform: **Android only**.

## Hard rules

- Never run `firebase deploy`, `git push`, or force-push. These are also denied in `.claude/settings.json`.
- Never run `git worktree`, `git merge`, `git reset`, or `git revert`. Only the Lead does.
- Commit only on your own `feat/*` branch.
- Never commit, print or paste keys or secrets: `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, `.env*`, service-account JSON, API keys.
- Never delete, skip, or weaken a test to get green. Never regenerate goldens to match broken output.
- No new dependencies unless the issue or the contract approves them.
- The repository/service public interfaces do not change without an approved `contract` issue.
- Every result surface carries the "screening support only, not a diagnosis" disclaimer.

## Working rules (agents run on Sonnet)

- Start every issue in plan mode. The Lead approves the plan before code is written.
  - **Exception, small bug fixes** (user decision 2026-10-14): a `Bug` issue that states the repro, the expected behavior and the acceptance criteria, touches at most 3 app files, and changes no contract, public interface or visible layout. Send the Lead a 2-3 line plan for the record and start right away, red test first. The Lead can still stop you.
- One issue at a time, one purpose per issue.
- **Shell commands:** agents run as subagents of the Lead's session, so a shell does not start in your worktree, and `cd` does not persist between calls. Use absolute paths into **your own** worktree only (for example `git -C /home/kariya/projects/zmen-qa status`), and run one simple command per call, with no `;`, `&&` or `|` chains. The only allowed chain is the Flutter form, which needs a working directory: `bash -ic 'cd /home/kariya/projects/<your-worktree>/apps/mobile && flutter <args>'`. Use the same form for `dart`.
- Comment on the Linear issue when you start, when blocked, and when finished (with test output).
- Move your issue to `In Review` when finished. Only QA moves issues to `Done`.
- **Nobody verifies their own work.** QA's own issues are verified by the Lead, but only if the Lead did not author or co-author the change. Verification means running the tests or reproducing the fix and leaving the evidence on the issue; reading the diff alone does not count.
- **Stuck:** same error after 2 attempts, or about 30 minutes without progress: stop, comment with what you tried and the exact error, add the `blocked` label, and wait.
- **Conflict with the contract or DESIGN.md:** do not deviate silently. Comment with the `contract` label and wait for the Lead.
- UI work: compare against the PNG with golden screenshots at phone width (393x852), loop until it matches, and check loading, empty, error and permission states.

## Definition of Done

- [ ] Acceptance criteria met
- [ ] `flutter analyze` clean
- [ ] `flutter test` passes
- [ ] Regression suite (Phase 2) passes
- [ ] Docs updated if behavior or schema changed
- [ ] Linear issue updated with a summary and test evidence

## Branches

Each agent commits only on its worktree branch (`feat/frontend`, `feat/backend`, `feat/qa`). Per-issue branches are not used: git cannot hold `feat/frontend` and `feat/frontend/...` at the same time.
Start every commit message with the issue ID, e.g. `ELE-21: build the theme from DESIGN.md tokens`. One issue per commit series; never mix issues in one commit.
Rollback point: tag `baseline-handoff`. Integration branch: `feat/ui-map`.
