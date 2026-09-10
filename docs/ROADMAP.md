# Roadmap

Scope is ZMEN PRO only (`docs/ARCHITECTURE.md` §1). No accounts, no backend
beyond the AI server.

## Phase 0 — Foundation ✅ done

- Monorepo with both non-empty original repos imported, history intact
- AI server restructured into `app/` package; models load once, not per request
- Shared API-key guard replacing the earlier Firebase-auth design (no
  accounts exist in this scope, so there is nothing to authenticate as)
- Design tokens ported 1:1 from the RN app
- Four PRO screens built with real camera capture and real network calls
  (not the legacy prototype's `mockCapture()`)
- WHO reference-range metric logic in Dart, 4 unit tests passing
- Architecture, scoring, flow, and setup docs

## Phase 1 — Harden the PRO flow

- Loading/error states are in place per screen; add retry affordance
  specifically for a cold-start timeout vs. a genuine 400
- Compress images client-side before upload (currently relies on
  `image_picker`'s `imageQuality: 85`; verify it's enough on a real device)
- Handle "Unknown" pH gracefully — currently surfaces as a retake prompt;
  confirm the copy is clear to a non-technical user
- Widget tests for each screen's loading/error/success states

## Phase 2 — Deploy

- Stand up the Hugging Face Space (`docs/SETUP.md` §2)
- Build and side-load an APK pointed at the deployed Space
- Confirm cold-start wake-up actually works end to end on a physical device,
  not just the emulator against localhost

## Not planned in this scope

- **URO** — no strip-analysis AI exists; would need the physical kit's
  reference colour chart before any code could be written
- **Care content, History, Chatbot, Profile, accounts** — all existed in the
  original only as unwired UI or as documentation for a backend that was
  never built. Reintroducing any of them means designing the data layer from
  scratch, not restoring something that used to work
- **Motility, image-derived viscosity** — no model, no dataset, in either repo

## Decisions to revisit if scope expands later

- The concentration formula's `num_detections` vs `valid_detections` bug
  (`docs/SCORING.md` §2) — someone must decide which is intended before this
  goes in front of real users
- The classifier has no training script; it cannot be retrained or audited
- The pH threshold tree is uncalibrated for any strip but whatever the
  original was tuned against
