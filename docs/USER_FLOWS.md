# User Flows & Screen Inventory

The Flutter app mirrors the FlutterFlow project `zmen-final-mylric`, which is
the design source of truth for layout, copy, and navigation. Page names below
map our Flutter file to its FlutterFlow original.

## Navigation shape

A persistent navigation bar: **Home · History · [Test FAB] · Care · Settings**
(`BottomNav`). Care replaced Maps.

`Test` sits in the middle and is an *action*, not a tab: it pushes the phase
flow over the shell as a full-screen route, so the progress bar and exit
affordance own the chrome and a stray tab tap cannot abandon a half-finished
test.

```text
AuthGate  (listens to Firebase auth state)
├── signed out            → LoginPage ⇄ SignUpPage
├── signed in, unverified → VerifyEmailScreen
└── signed in, verified   → MainShell
    ├── Home      → HomePage
    │     ├── avatar (top right)  → AccountSettingsPage
    │     ├── View More           → History tab
    │     ├── Call a Doctor       → CallDoctorPage
    │     └── Start a Test Now    → the test flow (below)
    ├── History   → HistoryPage
    ├── Test      → pushes StartTestPage over the shell
    ├── Care      → CallDoctorPage
    │     └── Find Nearby Clinics & Hospitals → FindHospitalPage
    └── Settings  → AccountSettingsPage
          ├── Edit Profile         → EditProfilePage
          ├── Privacy              → PrivacyPage
          ├── Terms and Conditions → TermsPage
          ├── Help & Guides        → HelpPage
          └── Log Out
```

Each tab keeps its own back stack, and tabs mount on first visit rather than
at startup — Care requests the device's location as soon as it builds, and
firing that the instant someone signs in is a surprising permission prompt.
`FindHospitalPage` is a pushed page, not a tab. It is reachable from Care,
from Settings (Find a Hospital & Clinics) and from a test report (Find Nearby
Urologists & Clinics).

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
| `HistoryDetailPage` | `History_TestResult_Page` | A past result reopened as its full report |
| `AccountSettingsPage` | `ProfilePage` | Profile card + settings list |
| `EditProfilePage` | `EditProfile_Page` | Username, age, address |
| `CallDoctorPage` | `CallDoctorPage` | Call a Doctor / Find a Hospital |
| `FindHospitalPage` | `Maps_Page` | Pushed page (no tab). GPS + live Overpass query |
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
  └── signed in, verified         → MainShell (Home tab)
Sign up → createUserWithEmailAndPassword
        → send verification email
        → create /users/{uid}
```

Email verification is not cosmetic: the Firestore rules require
`email_verified == true` before any assessment or history write succeeds.

While Firebase is unconfigured, `LoginPage` shows a debug-only **Preview UI
(skip sign-in)** button that opens the shell directly. It is compiled out of
release builds by `kDebugMode`.

The app never blocks on Firebase: `FirebaseStatus` reports whether
`flutterfire configure` has been run, and the repositories return empty rather
than throwing when it has not. An unconfigured build still launches, navigates,
and runs the test flow — it just cannot sign in or save results.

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
         → tap a row → HistoryDetailPage
              fetch pro_assessments/{sourceId}
              → TestResultPage, dated when the test was taken
       Zmen Device Kit Results   ← always empty; no hardware sync exists
```

A history entry stores only a summary; the measured values live in the
assessment it points at. The detail view renders them through the same report
page a fresh test ends on, so the two cannot drift apart. Both lists carry the
not-a-diagnosis disclaimer, since a listed diagnosis is still a result.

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

## Layout

The design's reference frame is 393x852. On the web — how this gets demoed
before an APK exists — `PhoneFrame` caps the app at 480pt and centres it, so a
desktop browser shows the phone layout rather than buttons stretched to 1500px
and a reminder grid blown up to full-screen cards.

## Error handling

Every network-backed screen surfaces its message inline rather than crashing. A
cold-start timeout suggests retry; a permission denial explains what is needed.
A failed history write on `FinishedTestPage` still shows the report — the
result is not lost because persistence failed.
