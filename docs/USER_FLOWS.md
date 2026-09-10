# User Flows & Screen Inventory

## Navigation shape

```text
AuthGate  (listens to Firebase auth state)
├── signed out            → SignInScreen ⇄ SignUpScreen
├── signed in, unverified → VerifyEmailScreen
└── signed in, verified   → MainShell
    ├── Home     (tab)
    │     ├── Start PRO Screening → ZMEN PRO flow
    │     └── Find Nearby Doctors → NearbyDoctorsScreen
    ├── History  (tab)  → paginated Firestore query
    └── Settings (tab)
          ├── Account         → AccountScreen
          └── Privacy Policy  → PrivacyPolicyScreen
```

Account and Privacy are reached from Settings rather than being top-level
tabs — the same structure the legacy app used for its Profile tab.

## Screen map

| Screen | Legacy reference | Status |
|---|---|---|
| `SignInScreen` / `SignUpScreen` / `VerifyEmailScreen` | absent — no auth existed | New, built on Firebase Auth |
| `HomeScreen` | `HomeScreen.js` | Real: launches PRO flow and doctor finder |
| `PhStripScanScreen` | `pro/PhStripScanScreen.js` | Real camera capture, real `/detect-ph/` call |
| `SemenScanScreen` | `pro/SemenScanScreen.js` | Real camera capture, real `/sperm-count/` call |
| `ViscosityInputScreen` | `pro/ViscosityInputScreen.js` | Real slider, real `/predict/` call. Motility dropped — never consumed by the classifier |
| `ProResultsScreen` | `pro/ProResultsScreen.js` | Real classification + WHO metrics, persists to Firestore |
| `HistoryListScreen` | `history/HistoryListScreen.js` | Real: paginated Firestore stream, not a hardcoded list |
| `SettingsScreen` | `profile/ProfileMainScreen.js` | Real: account link, privacy link, sign out |
| `AccountScreen` | `profile/EditProfileScreen.js` | Real: reads/writes `/users/{uid}` |
| `PrivacyPolicyScreen` | `profile/PrivacyScreen.js` | Rewritten to describe what this app actually does, not legacy boilerplate |
| `NearbyDoctorsScreen` | none — new | GPS + live Overpass query, call/directions handoff |

Out of scope entirely: URO (all screens), Care tab, Chatbot, Terms screen
(folded into Privacy Policy). See `docs/ARCHITECTURE.md` §1.

## Flow 1 — Auth

```text
Launch → authStateChanges()
  ├── signed out                    → Sign in ⇄ Sign up
  ├── signed in, email unverified   → VerifyEmailScreen
  └── signed in, verified           → MainShell
Sign up → createUserWithEmailAndPassword
        → send verification email
        → create /users/{uid}
```

Email verification isn't cosmetic: the Firestore rules require
`email_verified == true` before any assessment or history write succeeds, so
an unverified user genuinely cannot complete a PRO screening yet.

## Flow 2 — ZMEN PRO

```text
Home → "Start PRO Screening"
  → PhStripScan     capture → POST /zmen-pro/detect-ph/    → phLevel
  → SemenScan       capture → POST /zmen-pro/sperm-count/  → concentration
  → ViscosityInput  slider  → POST /zmen-pro/predict/      → classification
  → ProResults      classification + WHO metric statuses
                    → on screen load: WriteBatch(pro_assessments, history)
```

`ProFlowState` carries results forward screen to screen via constructor
parameters, so a failure at step 3 doesn't discard steps 1-2.

### Waking the server

The AI server sleeps on the free tier. `PhStripScanScreen` fires
`GET /health` in `initState` so it wakes while the user positions the strip.

## Flow 3 — History

```text
HistoryList  StreamBuilder on /users/{uid}/history,
             orderBy createdAt desc, limit 20
```

Tapping an entry is not yet wired to a detail view — `sourceId` is stored for
when that's added; today the list itself carries the classification and date.

## Flow 4 — Nearby Doctors

```text
Home → "Find Nearby Doctors"
  → request location permission (geolocator)
  → get current GPS position
  → Overpass query: hospitals + healthcare:speciality=urology within 15km
  → sorted by rough distance
  → tap "Directions"  → geo: intent → device's maps app
  → tap "Call"         → tel: intent → device's dialer
```

Nothing here is persisted — a fresh open means a fresh query against current
location.

## Flow 5 — Settings / Account / Privacy

```text
Settings
  → Account         read/write /users/{uid}.displayName
  → Privacy Policy   static, describes actual data handling
  → Sign out         → AuthGate redirects to SignInScreen
```

## Error handling

Every network-backed screen (PRO steps, doctor finder, history, account save)
surfaces a message inline rather than crashing. A cold-start timeout suggests
retry; a permission denial explains what's needed and why.
