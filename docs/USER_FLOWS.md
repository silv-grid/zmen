# User Flows & Screen Inventory

The legacy Expo app's 23 screens are the visual reference. This maps each to its
Flutter destination and records what actually has to be built behind it.

Legacy status legend: **UI** = screen exists and looks right, but every data path
is mocked (`mockCapture()`, keyword chatbot, invented scores, no network calls).

## Navigation shape

Preserved from `RootNavigator.js` — bottom tabs with nested stacks:

```text
AuthGate
└── MainTabs
    ├── Home
    ├── History      → HistoryDetail
    ├── Care         → Doctors · Educational · KitInfo · Tips
    └── Profile      → EditProfile · Privacy · Terms
    Flows pushed over the tabs:
    ├── URO          → FormSelection → ScanUrine → UroResults
    └── PRO          → PhStripScan → SemenScan → ViscosityInput → ProResults
    Floating action: Chatbot
```

`go_router` with a `ShellRoute` for the tabs and an auth redirect at the root.

## Screen map

| Legacy screen | Legacy status | Flutter destination | Work behind it |
|---|---|---|---|
| — | absent | `features/auth` Sign in / Sign up | **New.** No auth existed |
| `HomeScreen` | UI | `features/home` | Wire to latest-result queries |
| `uro/FormSelectionScreen` | UI (3-step wizard) | `features/uro` | Swap 4 ad-hoc fields for the 6 spec'd questions |
| `uro/ScanUrineScreen` | UI, mock camera | `features/uro` | **Blocked** — no strip pipeline |
| `uro/UroResultsScreen` | UI, fake score | `features/uro` | Render real breakdown |
| `pro/PhStripScanScreen` | UI, mock camera | `features/pro` | Real camera → `/detect-ph/` |
| `pro/SemenScanScreen` | UI, mock camera | `features/pro` | Real camera → `/sperm-count/` |
| `pro/ViscosityInputScreen` | UI (slider) | `features/pro` | Keep; manual entry is by design |
| `pro/ProResultsScreen` | UI, fake score | `features/pro` | Real classifier + WHO metrics |
| `history/HistoryListScreen` | UI, hardcoded list | `features/history` | Paginated Firestore query |
| `history/HistoryDetailScreen` | UI | `features/history` | Fetch by `sourceId` |
| `care/CareOverviewScreen` | UI | `features/care` | `care_content` query |
| `care/DoctorsListScreen` | UI | `features/care` | filter `category == doctor` |
| `care/EducationalContentScreen` | UI | `features/care` | filter `category == article` |
| `care/TipsScreen` | UI | `features/care` | filter `category == tip` |
| `care/TestingKitInfoScreen` | UI | `features/care` | filter `category == kit_info` |
| `profile/ProfileMainScreen` | UI | `features/profile` | Read `/users/{uid}` |
| `profile/EditProfileScreen` | UI | `features/profile` | Write `/users/{uid}` |
| `profile/PrivacyScreen` | UI (static) | `features/profile` | Port as-is |
| `profile/TermsScreen` | UI (static) | `features/profile` | Port as-is |
| `ChatbotScreen` | UI, keyword bot | `features/chatbot` | Real Gemini via AI server |

Two legacy files (`HistoryScreen.js`, `ProfileScreen.js`, 5 lines each) are
leftover re-export stubs. Nothing to port.

## Flow 1 — Auth

Entirely new; the legacy app had no sign-in at all.

```text
Launch → authStateChanges()
  ├── signed in     → MainTabs
  └── signed out    → Sign in ⇄ Sign up
Sign up → createUserWithEmailAndPassword
        → send verification email
        → create /users/{uid}
```

Email verification is not cosmetic: the Firestore rules require
`email_verified == true` to write any assessment record.

## Flow 2 — URO

```text
Home → "Start URO"
  → FormSelection   6 weighted questions (docs/SCORING.md §1)
  → local scoring   pure Dart, offline, no quota
  → ScanUrine       [BLOCKED - strip pipeline missing]
  → UroResults      score, tier, per-question breakdown, flags
  → WriteBatch      uro_assessments + history entry, atomically
```

Ship URO questionnaire-only. `UroScoring.combined` already falls back to the
assessment at 100% weight when no strip exists, so adding the scan later needs
no change to the scoring path.

## Flow 3 — PRO

Three inputs, three calls, one aggregate. Each step must be resumable — a dropped
request after the semen scan should not force a re-scan.

```text
PhStripScan     → capture → POST /zmen-pro/detect-ph/    → phLevel
SemenScan       → capture → POST /zmen-pro/sperm-count/  → concentration
ViscosityInput  → slider                                 → viscosity
                → POST /zmen-pro/predict/                → Normal | BPH
ProResults      classification + per-metric WHO status
                → WriteBatch: pro_assessments + history entry
```

Hold intermediate results in flow state so a failure at step 3 does not discard
steps 1 and 2.

### Waking the server

The AI server sleeps on the free tier. Fire `GET /health` when the user opens
PhStripScan so it warms while they position the strip; show a warming indicator
rather than letting the first real request hang for 30-60s.

## Flow 4 — History

```text
HistoryList   /users/{uid}/history, orderBy createdAt desc, limit 20
              filter tabs → where entryType == …
HistoryDetail → sourceCollection/sourceId → full record
```

## Flow 5 — Chatbot

```text
User message
  → POST /chat  (Firebase ID token attached)
  → server injects the user's recent results as grounding context
  → Gemini free tier
  → reply, persisted to /users/{uid}/chat_messages
```

The Gemini key stays on the server. Never ship it in the app — a Flutter binary
is trivially unpacked.

The system prompt must forbid diagnosis and instruct deferral to a clinician.
This is a medical context and the model will otherwise happily speculate.
