# Real Firebase on a phone (dev project `zmen-live`)

This guide points a profile build at the dev project `zmen-live` so you can sign up and save results on a real phone.
`zmen-fc15b` is production: never test against it.
Debug and profile builds refuse it on purpose (`FirebaseStatus.verifyProject` in `apps/mobile/lib/data/services/firebase_status.dart`), and the app then shows "Firebase is not connected yet".
Only a release build may run against production.

## How the app picks a project

| Build | Accepted project | Refused |
|---|---|---|
| Debug with `USE_FIREBASE_EMULATOR=true` | `demo-zmen` only | everything else |
| Debug or profile, no emulator | any configured project, for example `zmen-live` | `zmen-fc15b`, a missing project |
| Release | any configured project, including `zmen-fc15b` | a missing project |

Profile and release builds ignore `USE_FIREBASE_EMULATOR`, so a profile build always talks to the project in `google-services.json`.
The check fails closed: when it fails, no repository touches Firebase.

## 1. Prepare `zmen-live` in the Firebase console

1. Stay on the Spark plan.
2. Enable **Authentication -> Email/Password**.
3. Create a **Firestore database** in production mode.
4. Register an Android app with package name `health.zmen.zmen_mobile`.

## 2. Back up your current config

`flutterfire configure` overwrites the files below.
Copy them somewhere outside the repository first so you can switch back:

- `apps/mobile/android/app/google-services.json`
- `apps/mobile/lib/firebase_options.dart` (only if you have one; the app does not need it)

## 3. Point the app at `zmen-live`

```bash
cd apps/mobile
flutterfire configure --project zmen-live --platforms=android
```

Never commit `google-services.json` or `firebase_options.dart`; both are gitignored.
If `flutterfire configure` also edits Gradle files, check `git status` and discard those edits: the Google services plugin is already applied.

## 4. Deploy the rules and indexes to `zmen-live`

```bash
cd firebase
firebase deploy --only firestore:rules,firestore:indexes --project zmen-live
```

Without the rules every read and write is denied.
Run this yourself; agents never deploy.

## 5. Set the AI server URL

```bash
cd apps/mobile
cp config/phone-real.example.json config/phone-real.json
```

Edit `config/phone-real.json`:

- `AI_SERVER_URL`: the hosted AI server, starting with `https://`. Profile builds block cleartext `http://` traffic.
- `AI_SERVER_API_KEY`: the server's API key, if it requires one.

`config/phone-real.json` is gitignored because it holds the key.
Leave out `USE_FIREBASE_EMULATOR` and `FIREBASE_EMULATOR_HOST`; they belong to the emulator config only.

## 6. Build and install

```bash
cd apps/mobile
flutter build apk --profile --dart-define-from-file=config/phone-real.json
```

Install `build/app/outputs/flutter-apk/app-profile.apk` on the phone.

## 7. Sign up and verify your email

Create an account in the app, then open the verification link sent to that address.
Saving assessments and history requires a verified email (`firebase/firestore.rules`).

## Switching back

Restore the backed-up `google-services.json` (and `firebase_options.dart`, if you had one).
Emulator work needs no change: debug builds with `config/phone-debug.json` still run against `demo-zmen` only.
