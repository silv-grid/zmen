# User Flows & Screen Inventory

The Flutter app mirrors the FlutterFlow project `zmen-final-mylric`, which is
the design source of truth for layout, copy, and navigation. Page names below
map our Flutter file to its FlutterFlow original.

## Navigation shape

There is **no bottom tab bar** — the FlutterFlow design navigates outward from
Home, so this app does the same.

```text
AuthGate  (listens to Firebase auth state)
├── signed out            → LoginPage ⇄ SignUpPage
├── signed in, unverified → VerifyEmailScreen
└── signed in, verified   → HomePage
    ├── avatar (top right)        → AccountSettingsPage
    │     ├── Edit Profile        → EditProfilePage
    │     ├── Privacy             → PrivacyPage
    │     ├── Terms and Conditions→ TermsPage
    │     ├── Help & Guides       → HelpPage
    │     └── Log Out
    ├── View More                 → HistoryPage
    ├── Call a Doctor             → CallDoctorPage → FindHospitalPage
    └── Start a Test Now          → the test flow (below)
```

## Screen map

| Flutter | FlutterFlow original | Notes |
|---|---|---|
| `LoginPage` | `LogInPage` | Wordmark, email, password, Log In, Sign Up |
| `SignUpPage` | `SignUpPage` | Username, email, password, confirm |
| `VerifyEmailScreen` | — | Ours. Firestore rules require a verified email |
| `HomePage` | `HomePage` | Greeting, Start a Test card, Previous Tests preview |
| `StartTestPage` | `A_StartTestPage` | Four reminder cards + caution note |
| `PhTestPage` | `B_PhTestPage` | Phase one |
| `SemenTestPage` | `D_SemenIpTestPage` | Phase two |
| `ViscosityTestPage` | `F_ViscosityTestPage` | Phase three, **optional** |
| `FinishedTestPage` | `H_FinishedTestPage` | Persists the assessment |
| `TestResultPage` | `I_TestResultPage` | ZMEN Analysis Report |
| `HistoryPage` | `HistoryPage` | App results / device kit results |
| `AccountSettingsPage` | `ProfilePage` | Profile card + settings list |
| `EditProfilePage` | `EditProfile_Page` | Username, age, address |
| `CallDoctorPage` | `CallDoctorPage` | Call a Doctor / Find a Hospital |
| `FindHospitalPage` | `Maps_Page` | GPS + live Overpass query |
| `HelpPage` | `HelpPage` | Featured video + tutorial list |
| `PrivacyPage` | `Privacy_Page` | |
| `TermsPage` | `TermsConditions_Page` | |

### Not built

`NormalLoadingPage`, `FinishedLoadingPage`, the `*ConditionalPage` variants,
`C_B_PhTest_HaveResults_Page` / `G_Viscosity_HaveResults_Page` (the
already-have-results shortcuts), `TestingKit_Page`, `AdvancResultsPage`, and
`Vid1_Page`–`Vid6_Page`. The loading and conditional pages are FlutterFlow
routing artefacts that inline state handles here; the rest need content or
commerce that does not exist in this repo.

## Flow 1 — Auth

```text
Launch → authStateChanges()
  ├── signed out                  → LoginPage ⇄ SignUpPage
  ├── signed in, unverified       → VerifyEmailScreen
  └── signed in, verified         → HomePage
Sign up → createUserWithEmailAndPassword
        → send verification email
        → create /users/{uid}
```

Email verification is not cosmetic: the Firestore rules require
`email_verified == true` before any assessment or history write succeeds.

While Firebase is unconfigured, `LoginPage` shows a debug-only **Preview UI
(skip sign-in)** button. It is compiled out of release builds by `kDebugMode`.

## Flow 2 — The test

```text
Home → "Start a Test Now"
  → StartTestPage      four reminders + caution
  → PhTestPage         capture → POST /zmen-pro/detect-ph/    → phLevel
  → SemenTestPage      capture → POST /zmen-pro/sperm-count/  → concentration
  → ViscosityTestPage  slider or Skip
                       → POST /zmen-pro/predict/              → classification
  → FinishedTestPage   WriteBatch(pro_assessments, history)
  → TestResultPage     ZMEN Analysis Report
```

`TestFlowState` carries results forward by constructor parameter, so a failure
at the viscosity step never costs the user the two scans they already took.

**Viscosity is optional**, matching FlutterFlow. Skipping sends the midpoint
value to the classifier (which always needs three features) and records
`viscosity: null`, so the report shows `n/a` rather than a number the user
never gave.

### Waking the server

The AI server sleeps on the free tier. `PhTestPage` fires `GET /health` in
`initState` so it wakes while the user positions the strip.

## Flow 3 — History

```text
HomePage  Previous Tests preview (limit 4)
  → "View More" → HistoryPage
       Zmen Mobile App Results   ← /users/{uid}/history, limit 20
       Zmen Device Kit Results   ← always empty; no hardware sync exists
```

The device-kit section renders its empty state rather than being hidden, so the
structure stays honest about what is and is not wired up.

## Flow 4 — Call a doctor

```text
CallDoctorPage
  ├── "Call a Doctor"    → sheet → Find Urologists Nearby | Open Phone Dialer
  └── "Find a Hospital"  → FindHospitalPage
        request location permission (geolocator)
        → Overpass: hospitals + healthcare:speciality=urology within 15km
        → sorted by rough distance
        → Directions (geo:) / Call (tel:) hand off to the device
```

Nothing here is persisted — a fresh open means a fresh query.

## Error handling

Every network-backed screen surfaces its message inline rather than crashing. A
cold-start timeout suggests retry; a permission denial explains what is needed.
A failed history write on `FinishedTestPage` still shows the report — the
result is not lost because persistence failed.
