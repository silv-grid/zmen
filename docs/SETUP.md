# Setup

## Prerequisites

| Tool | Version | Notes |
|---|---|---|
| Flutter | 3.x stable | `flutter doctor` should be clean for Android |
| Python | **3.11** | Not 3.12+. TensorFlow 2.18 has no wheels above 3.11 |
| Node.js | 18+ | Only for the Firebase CLI |
| Firebase CLI | latest | `npm i -g firebase-tools` — **not currently installed** |
| FlutterFire CLI | latest | `dart pub global activate flutterfire_cli` |

> Your machine currently has Python 3.14, which **cannot install TensorFlow**.
> Install 3.11 alongside it and point the AI server's venv at that.

## 1. Firebase project (Spark plan — free, no card)

1. Create a project at <https://console.firebase.google.com>.
2. **Stay on the Spark plan.** Do not upgrade to Blaze; nothing here needs it.
3. Enable **Authentication → Email/Password**.
4. Create a **Firestore database** in production mode.
5. Register an Android app; package name `health.zmen.zmen_mobile`.

Then wire the app up:

```bash
cd apps/mobile
flutterfire configure
```

This writes `lib/firebase_options.dart`, which is **gitignored** — it holds
project identifiers. Every teammate runs it themselves.

Deploy the rules and indexes:

```bash
cd firebase
firebase deploy --only firestore:rules,firestore:indexes
```

## 2. AI server, locally

```bash
cd services/ai-server
py -3.11 -m venv .venv
source .venv/Scripts/activate      # Git Bash on Windows
pip install -r requirements.txt
cp .env.example .env               # then fill it in
python main.py
```

Docs at <http://127.0.0.1:8000/docs>, health at `/health`.

For a phone on another network, set `ENABLE_NGROK=true` and supply
`NGROK_AUTH_TOKEN` — the tunnel hook from the original server is preserved.

### Auth during development

Every inference route requires a Firebase ID token. To bypass while testing with
curl, set `REQUIRE_AUTH=false` in `.env`. **Never deploy with that set** — the
server would be an open endpoint burning your free CPU quota.

## 3. Deploying the AI server free (Hugging Face Spaces)

1. Create a Space → SDK **Docker** → hardware **CPU basic (free)**.
2. Push `services/ai-server/` to it, with a `Dockerfile` on `python:3.11-slim`
   listening on port 7860.
3. Add `FIREBASE_PROJECT_ID` and `GEMINI_API_KEY` as **Repository secrets**, not
   plain variables.
4. Point the app at the Space URL.

The Space sleeps when idle and takes 30-60s to wake. See `docs/USER_FLOWS.md`
for the warm-up call.

## 4. Gemini key (free tier, no card)

Create an API key at <https://aistudio.google.com/app/apikey> and set it as
`GEMINI_API_KEY` on the server only.

## 5. Flutter app

```bash
cd apps/mobile
flutter pub get
flutter run
```

Point it at your AI server with a dart-define:

```bash
flutter run --dart-define=AI_SERVER_URL=https://your-space.hf.space
```

## Verifying

```bash
cd apps/mobile && flutter analyze && flutter test
cd services/ai-server && python -m compileall app main.py
```

## Firestore emulator

Develop against the emulator to avoid burning daily quota:

```bash
cd firebase && firebase emulators:start
```

## Secrets — never commit

`firebase_options.dart`, `.env`, `google-services.json`, any Gemini or ngrok
token. All covered by `.gitignore`; check `git status` before every commit.
