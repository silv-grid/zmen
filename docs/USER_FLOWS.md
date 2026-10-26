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
AuthGate  (listens to Firebase userChanges)
├── signed out            → LoginPage ⇄ SignUpPage
├── signed in, unverified → VerifyEmailScreen
└── signed in, verified   → MainShell
    ├── Home      → HomePage
    │     ├── avatar (top right)  → AccountSettingsPage
    │     ├── View More           → History tab
    │     ├── Consult a Doctor    → Care tab
    │     └── Start a Test Now    → the test flow (below)
    ├── History   → HistoryPage
    ├── Test      → pushes StartTestPage over the shell
    ├── Care      → CallDoctorPage
    │     └── Find Nearby Clinics & Hospitals → FindHospitalPage
    └── Settings  → AccountSettingsPage
          ├── Call a Doctor        → CallDoctorPage
          ├── Find a Hospital & Clinics → FindHospitalPage
          ├── Edit Profile         → EditProfilePage
          ├── Privacy              → PrivacyPage
          ├── Terms and Conditions → TermsPage
          ├── Help & Testing Guide → HelpPage
          └── Log Out
```

Each tab keeps its own back stack, and tabs mount on first visit rather than
at startup — Care requests the device's location as soon as it builds, and
firing that the instant someone signs in is a surprising permission prompt.
`FindHospitalPage` is a pushed page, not a tab. It is reachable from Care,
from Settings (Find a Hospital & Clinics) and from a test report (Find Nearby
Urologists & Clinics).
`CallDoctorPage` is the Care tab itself, and is also pushed from Settings
(Call a Doctor) and from a test report (Call a Doctor).
The two report entries pass the report's screening context; the Care tab and
Settings pass none.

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
| `HistoryPage` | `HistoryPage` | App results |
| `HistoryDetailPage` | `History_TestResult_Page` | A past result reopened as its full report |
| `AccountSettingsPage` | `ProfilePage` | Profile card + settings list |
| `EditProfilePage` | `EditProfile_Page` | Username, age, address |
| `CallDoctorPage` | `CallDoctorPage` | The Care tab. Nearby doctors from OpenStreetMap, phone dialer, link to Find a Hospital |
| `FindHospitalPage` | `Maps_Page` | Pushed page (no tab). Embedded map, GPS + live Overpass query |
| `HelpPage` | `HelpPage` | Seven expandable text topics (ELE-138); Phase 2/3 guide links open a topic |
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
Launch → userChanges()
  ├── signed out                  → LoginPage ⇄ SignUpPage
  ├── signed in, unverified       → VerifyEmailScreen
  └── signed in, verified         → MainShell (Home tab)
Sign up → createUserWithEmailAndPassword
        → send verification email
        → create /users/{uid}
        → SignUpPage closes (pop to the first route) → VerifyEmailScreen
VerifyEmailScreen → reloadAndCheckVerified() every 3 s in the foreground,
                    and at once when the app resumes
        → verified → MainShell (Home tab), no second log in
```

The gate uses `userChanges()` rather than `authStateChanges()` because only the former emits after `User.reload()`.
Verify Email does not rely on that emission alone: when its own check returns
true it tells the gate, which re-reads `currentUser` and moves to Home.
There is no "I've verified" button.
Background checks are silent, never overlap, and stop once verified, on sign out, or when the screen goes away.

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

On the two capture phases (pH strip, semen image) a denied camera permission
shows an explanation and a **Choose from gallery** button in the viewport, so
the test can continue from a photo.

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
```

A history entry stores only a summary; the measured values live in the
assessment it points at. The detail view renders them through the same report
page a fresh test ends on, so the two cannot drift apart. Both lists carry the
not-a-diagnosis disclaimer, since a listed diagnosis is still a result.

The device-kit section renders its empty state rather than being hidden, so the
structure stays honest about what is and is not wired up.

## Flow 4 - Care, Call a Doctor and Find a Hospital

```text
Care tab = CallDoctorPage
  ├── LocationGate  (location permission states, below)
  │     granted → Overpass query → "Nearby Doctors" (type == doctor)
  │               Call per doctor, "Show all N" past the first 3
  ├── "Open phone dialer"                 → the phone's dialer, no number
  └── "Find Nearby Clinics & Hospitals"   → FindHospitalPage
```

Call a Doctor lists only what OpenStreetMap has: name, specialty, distance,
phone.
Call is hidden on a doctor row when the number has nothing dialable (the
`tel:` URI is built from the first segment of the OSM `phone` that still has
digits).
With no doctors found, the card says so and offers the dialer and the hospital
list.
Loading, error (offline, timeout, busy, other) and empty states all keep the
dialer button.
When location is not usable, the same permission panel as Find a Hospital
shows here, with the dialer button below it and no browse option.

### From a test report

The Reports page (`TestResultPage`) has two recommended actions, both built
with the report's screening context:

- **Find Nearby Urologists & Clinics** opens Find a Hospital with the filter
  chip preselected from the result (`defaultFilterFor`): High risk selects
  Urology; Low risk with abnormal concentration selects Fertility; Low risk
  with only abnormal pH selects Urology; otherwise, and for an unclassified
  result, All Nearby.
- **Call a Doctor** opens Call a Doctor, with doctors that match that chip
  listed first.
  Nothing is hidden.

If location is already granted, the report also shows a **Nearest Clinic**
card for the closest relevant facility.
The report only reads the permission status and never asks for location.

### Find a Hospital

```text
FindHospitalPage
  search by name · chips: All Nearby | Urology | General Hospital | Fertility
  LocationGate
    granted           → map + one Overpass query within 15 km
    denied            → panel: Allow location (system prompt) | Browse the map instead
    denied forever    → panel: Open app settings | Browse the map instead
    location services off → panel: Open location settings | Browse the map instead
    error             → panel: Retry | Browse the map instead
  Browse the map instead → map opens on Metro Manila
        → "Search this area" queries at the map center
```

- The permission is re-checked when the app resumes, so returning from system
  settings updates the page without a manual refresh.
- Without location, distances are measured from the searched area, not from
  the user.
- The map and the Nearby Centers list below it are drawn from the same
  filtered, sorted list, so they cannot disagree.
  Tapping a marker highlights and scrolls to its card and opens a details
  sheet.
  Tapping a card selects it and centers the map on its marker.
- One fetch per location and radius.
  Switching chips or typing in the search field filters what was already
  loaded and never queries again.
- If the chosen chip has no matches but there are results, the empty card
  offers **Show all nearby** (resets the chip and the search text).
  An empty area offers **Expand to 30 km**, once.
- Errors (offline, timeout, busy, other) show an inline card with **Retry**
  and keep earlier results on screen.
- **Directions** opens the maps app through a `geo:` URI.
  **Call** opens the dialer through a `tel:` URI and is hidden when the
  facility has no usable phone.
  If nothing can handle the URI, a snackbar says so.

The list header reads "Nearby Centers" (the PNG says "Verified Centers", but
nothing is verified).
Every facility list carries the OpenStreetMap-may-be-incomplete note and the
screening disclaimer.
Nothing here is persisted, so a fresh open means a fresh query.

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
