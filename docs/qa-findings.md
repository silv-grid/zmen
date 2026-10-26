# QA Findings

Owner: QA. Bugs and quirks are reported here, never fixed by QA.
Observed against tag `baseline-handoff` (lib/ unchanged).

## ELE-13: AiClient and OverpassClient quirks

Each quirk is pinned by a characterization test.
When the behavior is changed on purpose, update the test in the same change.

| # | Area | Quirk | Pinned by | Owner to decide |
|---|---|---|---|---|
| F-1 | OverpassClient | Results are sorted by squared distance in degrees, not kilometres. Longitude is not scaled by cos(latitude), so the order can differ from true distance. | `overpass_client_test.dart` "sorting is degrees, not kilometres (known quirk)" | Backend, via `docs/contracts/hospitals.md` |
| F-2 | OverpassClient | Elements whose `lat` or `lon` is exactly 0 are dropped, as if they had no coordinates. | `overpass_client_test.dart` "drops elements whose lat or lon is exactly 0 (known quirk)" | Backend |
| F-3 | AiClient | `predict` has no timeout. A hung server leaves the call pending forever. | `ai_client_test.dart` "has no timeout: a hung request stays pending" | Backend |
| F-4 | AiClient | `detectPh` and `spermCount` use `MultipartRequest.send()`, which ignores the injected `httpClient`. Uploads use the global client, so they cannot be faked by injection. | `ai_client_test.dart` "uploads ignore the injected httpClient (known quirk)" | Backend |
| F-5 | AiClient | Uploads wrap only timeouts (60s, "took too long"). Transport errors such as `ClientException` propagate unwrapped, unlike error statuses, which become `AiClientException`. | `ai_client_test.dart` "a transport exception during upload propagates unwrapped" | Backend |
| F-6 | OverpassClient | Failures throw a bare `Exception` with the status in the message, not a typed error. Callers cannot distinguish failure kinds. | `overpass_client_test.dart` "a non-200 status throws an Exception naming the status" | Backend |
| F-7 | AiClient | An error status with a non-JSON body reports "Unexpected server response.", hiding the real status. | `ai_client_test.dart` "an error status with a non-JSON body: decode failure wins" | Backend |
| F-8 | AiClient | `ping` is true only for exactly 200, not other 2xx. | `ai_client_test.dart` "treats any other 2xx as false" | Informational |

## ELE-15: emulator wiring

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-9 | Setup / docs | **RESOLVED (ELE-71, 0628a4b, verified by QA): `firebase_status.dart` no longer imports `firebase_options.dart`. A git export without that file passes `flutter analyze` (no issues) and `flutter test` (+345 ~1). SETUP.md describes the `google-services.json` step.** Earlier note (docs, 62bcead): SETUP.md said a fresh clone needs `firebase_options.dart`. Original finding: `lib/firebase_options.dart` is gitignored and not tracked, but `firebase_status.dart` imports it. On a fresh checkout (git archive of 664a21d) `flutter analyze` fails with 3 errors (`uri_does_not_exist`, `DefaultFirebaseOptions` undefined) and no test can run. `docs/SETUP.md` ("Firebase emulator") says `flutterfire configure` is not needed in emulator mode, which is false for a fresh clone: the file must exist (placeholder or generated) for the app to compile at all. Also the comment in `firebase_status.dart` says the file "ships as a placeholder", but no placeholder is committed. | Export of 664a21d, `flutter analyze` before adding a stub file | Backend / Lead (track a placeholder or a `firebase_options.dart.example` and a one-line setup step, or fix the doc) |
| F-10 | Tests | `test/firebase_emulator_test.dart` "the flag is off by default in tests" fails when the suite is run with `--dart-define=USE_FIREBASE_EMULATOR=true` (debug mode honours the flag, as intended). Expected, but do not run the whole suite with the flag set. | `flutter test test/firebase_emulator_test.dart --dart-define=USE_FIREBASE_EMULATOR=true --dart-define=FIREBASE_EMULATOR_HOST=localhost`: `+5 -1` | Informational |

## ELE-25: Firestore rules

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-11 | firestore.rules | **RESOLVED (ELE-75, 5dce3c4, verified by QA): create now requires `request.resource.data.uid == uid`. A mismatched or missing `uid` is denied; a matching one is allowed, also for an unverified owner.** Original finding: `/users/{uid}` create only checked `isOwner(uid)`. It does not require `request.resource.data.uid == uid`, so a user can create their own doc with any `uid` field. The update rule then pins that wrong value, because it compares against the stored `uid`. Also, create does not require `email_verified`, which matches the issue but means unverified users can have a profile. | `firestore.rules.test.js` "owner cannot create own doc with a mismatched uid field (ELE-75)", "... with no uid field (ELE-75)", "... with a matching uid field (ELE-75)" | Backend |

## ELE-47: facility parsing edge cases

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-12 | Facility.fromOverpassElement | An element with out-of-range coordinates (for example `lat: 91` or `lon: 500`) is accepted. Contract §2 only drops missing coordinates, so `distanceKm` and the marker position are garbage. Lead decision 2026-10-10: such elements must be dropped like missing ones. Contract §2 and a Backend issue to follow; the regression test comes with that fix (no known-failure test added). | Code read: `facility.dart` only checks `lat is num`, `lon is num` | Backend (Lead updates contract §2) |
| F-13 | OverpassFacilityRepository | Tie-break "by name" uses case-sensitive code-unit order (`Zeta` sorts before `alpha`), and ids compare as strings (`node/10` sorts before `node/9`). The contract does not say. Low priority. ELE-47 tests only unambiguous ties (same case, same-length ids). | Code read: `_byDistanceNameId` | Backend / Lead (clarify contract §3) |

## ELE-125: trend chart point labels

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-14 | TrendChart label placement | **RESOLVED (ELE-125, 692d962, verified by QA on 2d8009e): first, last and out-of-range labels with no near spot take the nearest clear spot in the point's column. QA fuzz (800 charts, 320/360/393/412 x1.0/1.5, 1-12 points) keeps every first and last label, all clear and unclipped; a 3200-series search with 6-12 points dropped no out-of-range label. Fallback labels sit at most 29.9 px from their point and read as their point's in rendered checks.** Original finding: the first or last label (the latest result) is dropped on ordinary Home data, not only in the reported 11-out-of-range case. Example: concentration 67, 78, 69, 32 at 393 x1.0 shows no "32M/mL" label. When the last segment falls steeply, the line blocks the spots above the point, and the WHO line or the chart floor sits less than one label height plus 8-17 px below it. The right edge stops any shift to the right, and no candidate jumps past the reference line or sits level beside the point. Random Home-sized series (2-5 whole values) lose the first or last label in about 1.6% of charts, and 1-12 point series with one decimal in about 9%. D11 says the first and last are placed first. | `ele125_qa_test.dart` group "first, last and out-of-range kept (F-14)" (5 cases, red at 97ed87c; 4 out-of-range cases added on re-verify) and group "fuzz, QA seeds (F-14 re-verify)". Screenshot of the repro at 393 x1.0 shows the unlabelled latest point | Frontend |

## ELE-126: Home action tiles

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-15 | Home action tiles | **RESOLVED (ELE-126, be3bc12, verified by QA on 2d8009e): when a title word does not fit beside the icon in a half-width tile, both tiles stack full width, icon still beside the text, subtitles back. Stacks at 320 and 360 x2.0 only; side by side at 393/412 x2.0 and at every x1.0/1.5 size checked. No word breaks, 48 px floor kept.** Original finding: at Android's 200% font size, "Buy Testing Kit" breaks inside "Testing" at 320 and 360 px wide (D13: never inside a word, on every phone). At 360 x2.0 this is new with ELE-126: the stacked icon of ELE-122 left the word whole. At 320 x2.0 it already broke before. 393 x2.0 is fine. Outside the 1.0/1.5 acceptance sizes. | `ele126_qa_test.dart` "320 x2.0" and "360 x2.0: titles break only between words" (red at 97ed87c; 412 added on re-verify) and group "stack rule (F-15)" (320/360/393/412 x1.0/1.5/2.0, stacking measured independently). Probe on 75909b1: 360 x2.0 whole, 320 x2.0 split | Frontend / Lead (in or out of scope) |
| F-16 | Tests | **RESOLVED (ELE-126, 52feac1, verified by QA): the file now loads the bundled fonts; no assertion changed. `ele94_qa_test.dart` green in the full suite at 2d8009e.** Original finding: `ele94_qa_test.dart` "card says \"Coming soon\" and is not tappable" fails at 97ed87c. The file renders Home with Ahem (no `loadBundledFonts`), and with Ahem the "Coming soon" subtitle no longer fits, so ELE-126 drops it. ELE-126 added `loadBundledFonts` to `ele101_qa_test.dart` and `buy_kit_page_test.dart` for the same reason but missed this file. It is a test-environment failure, not an app bug: with the real fonts the subtitle shows at 393 x1.0. | Full suite at 97ed87c: +1920 ~1 -1. `flutter test test/ele94_qa_test.dart`: +8 -1, `Found 0 widgets with text "Coming soon"` | Frontend (add `setUpAll(loadBundledFonts)` to the file) |
| F-17 | Home week strip | Not caused by ELE-126. At x2.0 the week strip's date circles clip two-digit dates to one digit: 27, 28, 29, 30 show as "2 2 2 3", at 320 and 393 px wide. Today's circle also sits higher than the others. | Rendered Home at 2d8009e, 320 x2.0 and 393 x2.0 (clock Sep 30, tests Sep 26-30) | Lead (files it separately) |
| F-18 | Home trend card legend | Not caused by ELE-125/126. At 320 x2.0 the concentration legend "WHO Lower Reference: ≥ 16 M/mL" wraps inside the unit as "16 M/" and "mL". | Rendered Home at 2d8009e, 320 x2.0 | Lead (new issue if in scope) |

## ELE-130: sign-up to Verify Email to Home

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-19 | SignUpPage / AuthRepository.signUp | **RESOLVED (ELE-134, e514849, verified by QA): any error with an account closes to Verify Email; with none, a notice shows the auth message or "Sign up failed. Try again." and the button works again. `ele134_qa_test.dart` green at be21d0e.** Original finding: Not caused by ELE-130, but it gives the same symptom as the user's report. `signUp` creates the account first, then updates the name, sends the email and writes `/users/{uid}`. If a later step throws something other than `FirebaseAuthException` (for example a Firestore `FirebaseException` when the database or rules are missing in a new project, or when offline), `_submit` does not catch it. The page stays on top with no notice, the error is uncaught, and a second tap gives "email already in use". Expected: the account exists, so the page closes to Verify Email (or at least shows a notice). | Scratch repro on 22d95eb (fake repo: user emitted, then `FirebaseException(permission-denied)`): SignUpPage still on top, no SnackBar, test fails on the uncaught exception. Not committed as a red test | Frontend (catch in `_submit`) / Backend (should a failed profile write fail sign-up?) |
| F-20 | Verify Email to Home, Firestore rules | Risk, not verified (needs a device or the emulator). The rules read `request.auth.token.email_verified`. `User.reload()` refreshes the user, but the cached ID token can keep `email_verified: false` until it refreshes (up to 1 h) unless `getIdToken(true)` is called. With ELE-130 the user lands in Home right after verifying, so the first assessment or history write may be denied. Nothing in `lib/` calls `getIdToken(true)`. It was the same with the old "I've verified" button. | Code read: `reloadAndCheckVerified` only calls `user.reload()`; `firestore.rules` line 15 | Backend (force a token refresh once verified) / Lead (emulator or device check) |
| F-21 | VerifyEmailScreen Resend | **RESOLVED (ELE-134, e514849, verified by QA): `_resend` has try/catch/finally; any error shows "Could not resend. Try again later.", the spinner stops and Resend works again. `ele134_qa_test.dart` green at be21d0e.** Original finding: Not caused by ELE-130. `_resend` does not catch errors: if `sendEmailVerification` throws (for example `too-many-requests` after a few taps), the Resend spinner stays on, the button stays disabled, and the error is uncaught. | Code read: `_resend` awaits `resendVerificationEmail()` without try/finally | Frontend |

## ELE-134 to 138: sign-up errors, Verify Email, Home tiles, logo, Help & Testing Guide

| # | Area | Finding | Evidence | Owner to decide |
|---|---|---|---|---|
| F-22 | HelpPage, "The semen sample photo" step 3 | Minor content gap (ELE-138 rule: every step repeats existing app text). "If no estimate comes back, retake the photo." has no source sentence: `SemenTestPage` only says "Could not estimate a concentration from that image." and then offers a Retake Photo button. It is a procedural inference, not medical advice. Every other step of the seven topics traces to `start_test_page.dart`, `ph_test_page.dart`, `semen_test_page.dart`, `viscosity_test_page.dart`, `test_result_page.dart`, `find_hospital_page.dart`, `hospital_card.dart`, `history_page.dart` or `docs/SCORING.md`. | Phrase-by-phrase grep of `HelpPage.topics` against `lib/` and `docs/` at be21d0e | Lead (accept, or ask Frontend to trim to the app's wording) |

## Test tooling notes

- `fakeAsync` is not exported by `flutter_test` and `fake_async` is not a dependency. Time-based tests use `testWidgets` with `tester.pump(duration)`.
- Layout checks at x1.5 need `setUpAll(loadBundledFonts)`: with the default test font, Verify Email at 320x700 x1.5 overflows by 139 px, while with the app's fonts it fits (ELE-130).
- `XFile.fromData` has no filename, so named-upload tests write a real temp file.
