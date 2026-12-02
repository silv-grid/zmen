# Zmen: UI Revamp + Hospital Map, Master Task Plan

> **Source of truth: Linear.** Every task below becomes a Linear issue. This file is the
> plan that seeds Linear; once issues exist, Linear wins on status and scope. If this file
> and Linear disagree, update this file or fix Linear, never work from a stale copy.

## 1. Context

- Project handed off by a group mate. It is a bare-basic version of the app
  (`apps/mobile`, Flutter + Firebase project `zmen-fc15b`).
- Documentation lives in `docs/`: `ARCHITECTURE.md`, `FIRESTORE_SCHEMA.md`, `ROADMAP.md`,
  `SCORING.md`, `SETUP.md`, `USER_FLOWS.md`, plus `legacy-*` docs (historical only).
- The new UI designs are PNGs in `ui/`. `docs/DESIGN.md` (created in P1-2b) is the written
  spec derived from them. **If `DESIGN.md` and a PNG disagree, the PNG wins** and the doc
  gets fixed.

## 2. Goals

1. **UI revamp:** rebuild the screens to match the PNGs in `ui/`.
2. **Map feature:** an interactive, embedded map that takes the user's location and shows
   the nearest *relevant* hospitals/clinics, where "relevant" is driven by the user's result
   (see `SCORING.md`).
3. **No regressions:** the UI is changing heavily, so every existing backend feature must
   keep working. Prove it with tests, not by eyeballing.

## 3. Non-goals (confirm in P1)

- Rewriting the scoring logic or the AI server.
- Changing the data model beyond what the hospital feature needs.
- Anything marked `legacy-*` in docs, unless ARCHITECTURE.md says it is still live.

## 4. Team and ownership

> **The agent team does not exist yet.** The Lead plans alone first (Phases 0-1). The
> frontend, backend, and QA agents are created only at **P1-9 (Planning Gate)**, after the
> plan, contracts, `DESIGN.md`, and Linear issues are done and approved. Until then there
> are no worktrees and no agent tmux windows; only the `lead` window runs.

| Agent | tmux window | Worktree / branch | Owns | Must NOT touch |
|---|---|---|---|---|
| **Lead** (you + orchestrator) | `lead` | main repo / `feat/ui-map` | Linear, contracts, merging, CLAUDE.md, **all git worktrees and branches, tmux windows** | feature code |
| **Backend** | `backend` | `../zmen-be` / `feat/backend` | Firestore schema + rules, hospital data, repositories/services, cloud functions | UI widgets/screens |
| **Frontend** | `frontend` | `../zmen-fe` / `feat/frontend` | `lib/` UI, theming, navigation, map + location UI | rules, backend services (request changes via contract) |
| **QA** | `qa` | `../zmen-qa` / `feat/qa` | `test/`, `integration_test/`, `docs/qa-findings.md` | app code (report bugs, don't fix) |

Rule: an agent that needs something outside its area writes it into
`docs/contracts/*.md` or a Linear comment tagged for the owning agent.

**Git ownership:** the Lead creates, manages, and removes all worktrees and branches, and is
the only one who merges. Agents never run `git worktree`, never merge, and never push to the
integration branch or `main`; they commit only on their own `feat/*` branch.

### Model: the agent team runs on Claude Sonnet

All three agents (frontend, backend, QA) run on Sonnet. Plan and work accordingly:

- **Keep issues small and single-purpose** (one screen, one query, one test file per issue).
- **Always start in plan mode.** The Lead approves each plan before any code is written.
- **Write acceptance criteria as explicit checklists.** Don't rely on an agent inferring
  intent from a vague title.
- **Contracts and `DESIGN.md` are the shared memory.** Each agent re-reads
  `CLAUDE.md`, the relevant contract, and `DESIGN.md` at the start of every issue; it must
  not rely on earlier conversation.
- **Lead reviews high-risk diffs by hand:** Firestore security rules, changes to
  repository/service interfaces, and anything touching auth or user data. If you have access
  to a stronger model, use it for the Lead and for the P1-3 / P1-7 contract work.
- **Don't let an agent mark its own work Done.** Only QA moves issues to `Done`, as above.

## 5. Linear conventions

- **Project:** `Zmen: UI Revamp + Hospital Map`
- **Labels:** `frontend`, `backend`, `qa`, `contract`, `regression`, `blocked`, `design`
- **Issue titles:** `[AREA] verb + outcome` (example: `[BE] Add nearby-hospitals query`)
- **Every issue includes:** description, acceptance criteria (checklist), owner agent,
  dependencies (Linear "blocked by"), and links to the relevant doc or PNG.
- **Status flow:** Backlog → Todo → In Progress → In Review → QA → Done.
  An agent moves its own issue to `In Review`; only QA moves it to `Done`.
- **Branch naming:** `feat/<area>/<LINEAR-ID>-short-slug`; PR title starts with the issue ID.
- **Agents comment on the issue** when they start, when blocked, and when finished
  (with test results).

## 6. Definition of Done (every issue)

- [ ] Acceptance criteria met
- [ ] `flutter analyze` clean
- [ ] `flutter test` passes
- [ ] No regression suite (P2) failures
- [ ] Docs updated if behavior or schema changed
- [ ] Linear issue updated with summary and test evidence

## 6a. Agent failure protocol

Sonnet agents will sometimes get stuck, drift, or contradict the plan. The Lead handles it
like this:

**Stuck:**
- Same error after **2 attempts**, or about **30 minutes** with no visible progress (adjust
  to taste): the agent stops, comments on its Linear issue with what it tried and the exact
  error, and sets the `blocked` label. It does not keep guessing.
- The Lead takes over: re-scopes the issue into a smaller one, fixes the blocker, or
  escalates to you.

**Contradicts the contract or `DESIGN.md`:**
- The agent does **not** deviate silently. It comments on the issue with the `contract` label
  explaining the conflict and waits.
- The Lead decides, updates the doc, and tells the agent to re-read it. The doc is changed
  first; the code follows.

**Drift warning signs (Lead checks diffs for these):**
- Edits outside the agent's owned area
- Deleting, skipping, or loosening tests to make them pass
- Regenerating goldens or snapshots to match broken output
- Skipping `scripts/verify.sh`, or claiming "done" without test output
- Large unrelated diffs, new dependencies nobody approved

**Lead response to drift:**
1. Stop the agent (`Ctrl-C` in its tmux window).
2. Checkpoint first: commit the agent's work-in-progress on its own branch, so nothing is lost.
3. Review the diff. Revert the bad parts with git (the Lead alone runs `git revert` or
   `reset`; agents never do).
4. Comment on the Linear issue with what went wrong.
5. Restart the agent with a **fresh session** and a narrower issue. A long, degraded context
   is a common cause of drift, so prefer a clean restart over more nudging.

**Escalate to you** when the decision is about product scope, user data or privacy, paid
services or API keys, or anything that changes what the app is supposed to do.

**Hard rules for all agents (also in `CLAUDE.md`):** never run `firebase deploy`, never write
to the production Firebase project, never `git push` or force-push, never commit keys or
secrets, never delete or skip tests to get green.

---

## Phase 0: Environment and baseline (Lead)

| ID | Task | Acceptance criteria |
|---|---|---|
| P0-1 | Finish `flutterfire configure`; confirm `firebase_options.dart` and platform config files exist | App boots with Firebase initialized |
| P0-2 | Verify native toolchain in WSL (`which flutter dart node npm firebase` not under `/mnt/c`) | All native; `flutter doctor` clean enough to build |
| P0-3 | Run baseline: `flutter pub get`, `flutter analyze`, `flutter test`, `flutter run` | Results recorded in Linear; failures listed, not hidden |
| P0-4 | Tag the baseline commit (`baseline-handoff`) and create the integration branch `feat/ui-map` from it. The Lead works on this branch, never on `main` | Tag and branch exist; rollback point defined |
| P0-5 | **Deferred to P1-9.** Do not create worktrees yet. | Not created until the Planning Gate passes |
| P0-6 | Write root `CLAUDE.md` (docs reading order incl. `docs/DESIGN.md` once it exists, ownership rules, commands, DoD, Sonnet working rules from section 4) | All agents start with the same context |
| P0-7 | Connect Linear MCP; create the Linear project, labels, and statuses | Lead can create/update issues from Claude Code |
| P0-8 | Set up tmux session with the **`lead` window only** | One window running Claude in the main repo; agent windows are added in P1-9 |
| P0-9 | **Environment strategy (staging).** Decide: (a) emulator-only for all agent work, (b) a separate dev Firebase project (e.g. `zmen-dev`) for device testing. Recommended: emulator for every agent, dev project only for real-device checks; `zmen-fc15b` is never used for testing. Add Claude Code permission deny rules (in `.claude/settings.json`; check the current docs for syntax) for `firebase deploy` and `git push`, and put the same rule in `CLAUDE.md` | Lead (you decide) | Decision recorded in `CLAUDE.md`; agent configs point at the emulator or dev project; deny rules in place and tested by trying a blocked command |
| P0-10 | **Secrets audit.** Confirm `.gitignore` covers `google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, `.env*`, service-account JSON files, and any map API keys. Scan git history for committed secrets (e.g. with gitleaks or trufflehog). Restrict any map/Maps API key by app ID and set a billing cap. Rule in `CLAUDE.md`: never commit, print, or paste keys | Lead | Scan clean, or findings logged in Linear and rotated; `.gitignore` committed; keys restricted |

## Phase 1: Discovery, contracts, and planning (Lead alone; no agent team yet)

The Lead does all of Phase 1 itself. It may use read-only subagents for research (reading
docs, summarizing code), but no feature-owning agents are running.

| ID | Task | Owner | Acceptance criteria |
|---|---|---|---|
| P1-1 | Read all `docs/` and produce `docs/handoff-audit.md`: what works, what is stubbed, what is broken, what is legacy | Lead | Audit lists every feature and its status |
| P1-2 | Map the `ui/` PNGs to current screens: new / changed / removed, with a screen inventory table | Lead | Every PNG mapped to a route and widget plan |
| P1-2b | **Create `docs/DESIGN.md` from the PNGs in `ui/`** (plan mode first). Sections: (1) design tokens: color hex values, typography scale, spacing, radii, shadows, icon style; (2) screen inventory from P1-2 (PNG file, route, new/changed/replaced); (3) components with variants and states (buttons, cards, inputs, app bar, bottom nav, hospital card, map marker, details bottom sheet); (4) per-screen layout, data shown, and navigation targets; (5) states the PNGs don't show (loading, empty, error, permission denied), each marked **assumed**; (6) fonts, icons, and image assets to add to `pubspec.yaml`. Open with the rule: *PNG wins over this doc*. List every value that was estimated rather than certain. | Lead (you review) | Doc exists and covers every PNG; **estimated colors spot-checked by you** (or replaced with real values from the original design tool); assumed states approved or corrected; Lead signs off in Linear |
| P1-3 | Define what "relevant" means from `SCORING.md` + `USER_FLOWS.md`: result → facility type / specialty / urgency mapping | Lead | Mapping table in the contract, confirmed by you |
| P1-4 | Decide **map provider**: `flutter_map` + OSM (free, no key) vs `google_maps_flutter` (key + billing) | You | Decision recorded in the contract |
| P1-5 | Decide **hospital data source**: seeded Firestore collection vs Places API/Overpass | You | Decision recorded; seed area defined |
| P1-6 | Decide **"nearest" strategy**: geohash radius query vs fetch-all + client-side sort | Lead | Chosen with dataset-size reasoning |
| P1-7 | Write `docs/contracts/hospitals.md`: document shape, query input/output, empty-result behavior, error states | Lead (you approve) | You sign off; agents re-read it at the start of every issue once spawned |
| P1-8 | Create all Phase 2-5 issues in Linear from this file, with dependencies | Lead | Issues exist; nothing starts without one |
| P1-9 | **Planning Gate: spawn the agent team.** Only after the checklist below is ticked: **the Lead** commits all planning docs to `feat/ui-map` first, then creates the worktrees from that branch (`git worktree add ../zmen-fe -b feat/frontend feat/ui-map`, same for `be` and `qa`) and copies gitignored files (`google-services.json`, `GoogleService-Info.plist`, `firebase_options.dart`, `ui/` if untracked); add the `frontend`, `backend`, `qa` tmux windows; start each agent on Sonnet in plan mode with its role prompt and one starting issue ID | Lead (you approve the gate; the Lead runs every git and tmux command) | Checklist ticked; planning docs are present in each worktree; each worktree builds; each agent has exactly one starting issue |

**Planning Gate checklist (all must be true before P1-9):**

- [ ] `docs/handoff-audit.md` done (P1-1)
- [ ] `docs/DESIGN.md` approved (P1-2b)
- [ ] `docs/contracts/hospitals.md` approved (P1-7)
- [ ] Map provider, data source, and "nearest" strategy decided (P1-4 to P1-6)
- [ ] Every issue for Phases 2-6 exists in Linear with owner, dependencies, and acceptance criteria (P1-8)
- [ ] Section 8 open questions answered
- [ ] `CLAUDE.md` written and committed (P0-6)
- [ ] Environment strategy decided and deny rules in place (P0-9)
- [ ] Secrets audit clean (P0-10)

> Gate: no agent team is created and no feature work starts until the P1-9 Planning Gate
> passes, which includes P1-7 (hospitals contract) **and P1-2b (`DESIGN.md`)** being approved. This prevents frontend and backend from guessing each other's interfaces,
> and stops each screen from being built from a slightly different reading of the PNGs.

## Phase 2: Regression safety net (first work after P1-9; before the UI changes land)

This phase is what protects the existing backend. Do it **before** the UI rewrite merges.

| ID | Task | Owner | Acceptance criteria |
|---|---|---|---|
| P2-1 | Inventory existing backend-dependent features (auth, data reads/writes, scoring, AI calls, etc.) from the audit | QA | Checklist in `docs/regression-checklist.md` |
| P2-2 | Set up Firebase Emulator Suite (Auth, Firestore, Functions if used) for tests | Backend | `firebase emulators:start` runs; documented in SETUP |
| P2-3 | Characterization tests for each existing feature against the **current** behavior (unit tests for services/repositories/scoring) | QA | Tests pass on `baseline-handoff` tag |
| P2-4 | Firestore security rules tests for existing collections | QA + Backend | Rules tests run in CI/locally |
| P2-5 | Integration test for the main user flow end-to-end (per `USER_FLOWS.md`) on the **old** UI | QA | Passes on baseline; becomes the migration check |
| P2-6 | Script `scripts/verify.sh`: analyze + unit + widget + rules tests (+ integration if emulator available) | QA | One command gives pass/fail |
| P2-7 | **CI workflow** (e.g. `.github/workflows/verify.yml` if the repo is on GitHub): set up Flutter, `flutter pub get`, `flutter analyze`, `flutter test` in `apps/mobile`, using `verify.sh` where possible. Trigger on push to `feat/**` and on pull requests to `main`. CI must work **without** real secrets: since `firebase_options.dart` and platform config files are gitignored, the workflow generates a stub `firebase_options.dart` (or tests avoid importing it). Emulator-based rules/integration tests can be a separate optional job | QA (Lead reviews) | Workflow passes on `baseline-handoff` code; fails on a deliberately broken test; no secrets required; once the PR to `main` exists, ask the repo admin to make it a required check |

> Rule: UI code may change; the repository/service layer's public interface may not,
> unless a contract change is approved. If the frontend must break an interface, it
> becomes a `contract` issue first.

## Phase 3: Backend (Backend agent)

| ID | Task | Depends on | Acceptance criteria |
|---|---|---|---|
| P3-1 | Add `hospitals` collection schema (per contract) and update `FIRESTORE_SCHEMA.md` | P1-7 | Schema doc matches the contract |
| P3-2 | Seed script for hospitals/clinics in the target area (name, type, specialties, lat/lng, address, phone, hours) | P3-1 | Idempotent script; seeds the emulator and dev project |
| P3-3 | Security rules for `hospitals` (read-only for clients, writes admin only) | P3-1 | Rules tests pass |
| P3-4 | `HospitalRepository` interface + Firestore implementation (nearby query, filter by type/specialty, sort by distance, returns `distanceKm`) | P3-1 | Unit tests against emulator |
| P3-5 | Relevance logic: map the user's result → facility filters (per P1-3) | P1-3 | Pure function with a table-driven test per result category |
| P3-6 | Indexes (`firestore.indexes.json`) if geohash/compound queries are used | P3-4 | Deployed to dev; queries run without index errors |
| P3-7 | Mock/in-memory `HospitalRepository` for the frontend to develop against | P3-4 | Same interface, deterministic fixture data |
| P3-8 | Verify existing services still pass the Phase 2 suite after every backend change | P2-6 | `verify.sh` green on the backend branch |

## Phase 4: Frontend (Frontend agent)

| ID | Task | Depends on | Acceptance criteria |
|---|---|---|---|
| P4-1 | Design tokens: colors, typography, spacing, radii from `docs/DESIGN.md` (checked against `ui/`) into a theme | P1-2b | Theme file; no hardcoded colors in screens |
| P4-2 | Shared component library (buttons, cards, inputs, app bar, nav) built from the PNGs | P4-1 | Each component has a widget test or golden test |
| P4-3 | Rebuild screens one by one, one Linear issue per screen (list generated from P1-2) | P4-2 | Matches its PNG; uses existing services via existing interfaces |
| P4-4 | Navigation / routing updates for the new flow | P4-3 | Matches `USER_FLOWS.md` plus new screens |
| P4-5 | Location service: permission flow (granted / denied / permanently denied / services off), current position | P1-4 | Platform manifests/plist configured; all states handled |
| P4-6 | Map screen: embedded interactive map, user marker, hospital markers, tap marker → details sheet | P4-5, P3-7 | Works with the mock repository |
| P4-7 | Hospital list view synced with the map (same sorted results, distance shown, tap to focus marker) | P4-6 | List and map never disagree |
| P4-8 | Fallbacks: location off → manual area picker; no results → empty state / expand radius; offline/error states | P4-6 | Each state has a screen per `ui/` or a documented default |
| P4-9 | Wire the map to the user's result → relevance filters | P3-5 | Different results show different facility types |
| P4-10 | Swap the mock repository for the real one | P3-4 | One-line DI change; the app works end-to-end on the emulator |
| P4-11 | Directions/call actions (open external maps, `tel:` link) if in the designs | P4-7 | Works on a real device |
| P4-12 | Accessibility + small/large screen pass (text scale, tap targets, safe areas) | P4-3 | Checked on 2+ device sizes |

## Phase 5: QA (QA agent, runs alongside Phases 3 and 4)

| ID | Task | Depends on | Acceptance criteria |
|---|---|---|---|
| P5-1 | Test plan derived from `USER_FLOWS.md` + hospitals contract in `docs/test-plan.md` | P1-7 | Every flow and contract rule has a test case ID |
| P5-2 | Unit tests: hospital model parsing, distance sorting, relevance mapping | P3-4, P3-5 | Edge cases: missing fields, 0 results, equal distances, antipodal/invalid coords |
| P5-3 | Widget tests for each rebuilt screen (loading / data / empty / error) | P4-3 | One test file per screen |
| P5-4 | Golden tests for key screens vs `ui/` PNGs and `docs/DESIGN.md` (visual regression) | P4-3, P1-2b | Goldens committed; diffs reviewed |
| P5-5 | Location permission tests (mock the permission/location service for all states) | P4-5 | All 4 states covered |
| P5-6 | Integration test: result → map → relevant hospitals → detail (on the emulator) | P4-10 | Passes headless |
| P5-7 | Re-run the P2-5 integration test on the **new UI** | P4-3 | Same flow passes; any change must be justified in Linear |
| P5-8 | Manual device test checklist: real GPS, airplane mode, permission denial, slow network | P4-10 | Checklist completed on Android (and iOS if available) |
| P5-9 | Log every bug as a Linear issue (`bug` + owning area label) and in `docs/qa-findings.md`; QA does not fix app code | all | Zero open P0/P1 bugs at release |

## Phase 6: Integration and release (Lead)

| ID | Task | Acceptance criteria |
|---|---|---|
| P6-1 | Merge order: backend → frontend → qa; run `verify.sh` after each merge | Green after every merge |
| P6-2 | Full regression: Phase 2 suite + new tests on main | 100% pass |
| P6-3 | Compare against `baseline-handoff`: every item in `regression-checklist.md` ticked | No lost features |
| P6-4 | Update docs: SETUP (new packages, keys, emulator), FIRESTORE_SCHEMA, ROADMAP, USER_FLOWS | Docs match reality |
| P6-5 | Build release candidate (APK/IPA); smoke test on device | Installs and runs |
| P6-6 | Close the Linear project; write a handoff note of known gaps | Remaining items logged as backlog |
| P6-7 | *Optional:* enable Firebase App Check for Firestore on the production project after the release candidate is verified | Lead (you decide) | App Check enforced without breaking the release build, or explicitly deferred in the handoff note |

---

## 7. Risks and mitigations

| Risk | Mitigation |
|---|---|
| UI rewrite silently breaks backend calls | Phase 2 characterization tests + P5-7 rerun; services stay behind stable interfaces |
| Frontend and backend drift | `docs/contracts/` gate (P1-7) + mock repository (P3-7) |
| Docs are outdated (`legacy-*`, stale schema) | P1-1 audit verifies docs against code before anyone relies on them |
| Location permission edge cases | Dedicated issue (P4-5) and tests (P5-5) |
| Map API key leakage / billing surprise (if Google Maps) | Restrict key by app ID, keep it out of git, set a billing cap |
| Agents conflict on files | Worktrees + ownership table + merge order |
| Sensitive health-related data | Keep location on-device where possible; do not store raw user location in Firestore unless the contract says so; review privacy impact in P1-7 |
| Scope creep from the legacy docs | Non-goals list; anything new goes to Backlog, not the sprint |
| An agent gets stuck, drifts, or breaks rules | Section 6a protocol; Lead checkpoints and restarts with a fresh session |
| Agents touch production Firebase or leak keys | P0-9 environment strategy + P0-10 secrets audit + permission deny rules |

## 8. Open questions for you (answer before P1-8)

1. Map provider: OpenStreetMap (`flutter_map`) or Google Maps?
2. Hospital data: seeded Firestore or live Places API? Which city/region to seed?
3. What exactly is the "result" (SCORING.md output), and which categories map to which facility types?
4. Platforms to ship: Android only, or iOS too?
5. Is there a staging Firebase project, or is `zmen-fc15b` the only one? (Agents should not test against production data.) The answer decides P0-9.
6. Are there existing tests? What is the baseline pass rate?
7. Do you have the original design source (Figma, Canva, etc.) for exact colors and fonts?
   If yes, give those values to the frontend agent for P1-2b instead of letting it estimate
   them from the PNGs.

---

## Appendix A: tmux runbook

> **Superseded (2026-10-10).** The agents no longer run in tmux. The Lead runs Frontend, Backend
> and QA as background Claude Code subagents (Sonnet), each in its own worktree. Plans are
> approved by the Lead before code is written, and Linear stays the source of truth. The runbook
> below is kept for reference only.

### Stage 1: now (Lead only, Phases 0-1)

```bash
tmux new-session -d -s zmen -n lead -c ~/projects/zmen
tmux send-keys -t zmen:lead 'claude' Enter
tmux attach -t zmen
```

Only the `lead` window exists at this point. No worktrees, no agent windows.

### Stage 2: at P1-9 (after the Planning Gate checklist is ticked), run by the Lead

```bash
cd ~/projects/zmen
git switch feat/ui-map && git status   # must be clean; planning docs committed
git worktree add ../zmen-fe -b feat/frontend feat/ui-map
git worktree add ../zmen-be -b feat/backend  feat/ui-map
git worktree add ../zmen-qa -b feat/qa       feat/ui-map
# copy gitignored files into each worktree (google-services.json,
# GoogleService-Info.plist, firebase_options.dart, ui/ if untracked)

tmux new-window -t zmen -n frontend -c ~/projects/zmen-fe
tmux new-window -t zmen -n backend  -c ~/projects/zmen-be
tmux new-window -t zmen -n qa       -c ~/projects/zmen-qa
for w in frontend backend qa; do
  tmux send-keys -t zmen:$w 'claude --model sonnet' Enter
done
```

You don't have to type this yourself. Tell the Lead:

> The Planning Gate checklist is ticked. Run P1-9: verify `git status` is clean on
> `feat/ui-map`, create the three worktrees from it, copy the gitignored files, confirm each
> worktree builds (`flutter pub get`), add the tmux windows, and start each agent on Sonnet.
> Report any step that fails instead of working around it.

Then, in each agent window, press Shift+Tab to enter plan mode, paste its role prompt, and give it
**one** starting Linear issue ID.

### Everyday keys

| Action | Keys / command |
|---|---|
| Switch window | `Ctrl-b` then `0`-`3` (or `n` / `p` for next / previous) |
| Window list | `Ctrl-b w` |
| Scroll back / copy mode | `Ctrl-b [` (exit with `q`) |
| Detach (agents keep running) | `Ctrl-b d` |
| Reattach | `tmux attach -t zmen` |
| Kill a stuck window | `Ctrl-b &` |

### Lead monitoring (from the `lead` window)

```bash
tmux capture-pane -p -t zmen:backend | tail -40      # peek at what an agent is doing
tmux send-keys -t zmen:backend 'Re-read docs/contracts/hospitals.md, then continue.' Enter
```

Use `send-keys` for nudges only. Real instructions and status go in Linear comments, so
Linear stays the source of truth.

### WSL notes

- tmux sessions live inside the WSL VM. `wsl --shutdown` or a Windows restart kills them
  and every agent running in them. Commit often and keep progress in Linear.
- Keep the repo and worktrees under `~/` (not `/mnt/c/...`) so git and Flutter stay fast.


---

## Appendix B: Branching strategy

| Branch | Purpose | Who commits |
|---|---|---|
| `main` | Stable. Untouched until the final PR | nobody until P6 |
| tag `baseline-handoff` | Rollback point (the handed-off app as received) | Lead (once) |
| `feat/ui-map` | Integration branch: planning docs, then merged agent work | Lead only |
| `feat/frontend`, `feat/backend`, `feat/qa` | One per agent, branched from `feat/ui-map` at P1-9 | that agent only |

- Merge order into `feat/ui-map`: backend, frontend, qa. Run `scripts/verify.sh` after each.
- After each merge the Lead updates the other worktrees (`git merge feat/ui-map` in each) so
  agents don't drift from the contracts or from each other.
- Open a PR from `feat/ui-map` to `main` only after P6-2 and P6-3 pass.
- To abandon the effort cleanly: delete `feat/ui-map` and the worktrees, re-branch from
  `baseline-handoff`.
