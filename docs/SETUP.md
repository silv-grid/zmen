# Setup

## Prerequisites

| Tool | Version | Notes |
|---|---|---|
| Flutter | 3.x stable | `flutter doctor` should be clean for Android |
| Python | **3.11** | Not 3.12+. TensorFlow 2.18 has no wheels above 3.11 |

> Your machine currently has Python 3.14, which **cannot install TensorFlow**.
> Install 3.11 alongside it and point the AI server's venv at that.

There is no Firebase CLI, no Node dependency, no cloud project to create —
this build has no backend beyond the AI server itself.

## 1. AI server, locally

```bash
cd services/ai-server
py -3.11 -m venv .venv
source .venv/Scripts/activate      # Git Bash on Windows
pip install -r requirements.txt
cp .env.example .env               # set API_KEY to a long random string
python main.py
```

Docs at <http://127.0.0.1:8000/docs>, health at `/health`.

For a phone on another network, set `ENABLE_NGROK=true` and supply
`NGROK_AUTH_TOKEN` in `.env` — the tunnel hook from the original server is
preserved.

### The API key

Every `/zmen-pro/*` route requires an `X-API-Key` header matching `API_KEY` in
`.env`. There are no user accounts in this app, so this is abuse prevention on
a public free host, not authentication — see `docs/ARCHITECTURE.md` §5.

To bypass while testing with curl: set `REQUIRE_API_KEY=false` in `.env`.
**Never deploy with that false** — the server would be open to anyone.

```bash
curl -X POST http://127.0.0.1:8000/zmen-pro/detect-ph/ \
  -H "X-API-Key: <your API_KEY>" \
  -F "file=@strip.jpg"
```

## 2. Deploying the AI server free (Hugging Face Spaces)

1. Create a Space → SDK **Docker** → hardware **CPU basic (free)**, no card
   required.
2. Push `services/ai-server/` to it, with a `Dockerfile` on `python:3.11-slim`
   listening on port 7860.
3. Add `API_KEY` as a **Repository secret**, not a plain variable.
4. Note the Space URL — you'll pass it to the Flutter app as `AI_SERVER_URL`.

The Space sleeps when idle and takes 30-60s to wake; the app already accounts
for this (`docs/USER_FLOWS.md`).

## 3. Flutter app

```bash
cd apps/mobile
flutter pub get
flutter run \
  --dart-define=AI_SERVER_URL=https://your-space.hf.space \
  --dart-define=AI_SERVER_API_KEY=<the same API_KEY as the server>
```

Against a local server instead of a Space:

```bash
flutter run \
  --dart-define=AI_SERVER_URL=http://10.0.2.2:8000 \
  --dart-define=AI_SERVER_API_KEY=<your local API_KEY>
```

(`10.0.2.2` is the Android emulator's alias for the host machine's
`localhost`; use your LAN IP for a physical device.)

## Verifying

```bash
cd apps/mobile && flutter analyze && flutter test
cd services/ai-server && python -m compileall app main.py
```

## Secrets — never commit

`.env`, any `API_KEY` value, any ngrok token. Covered by `.gitignore`; check
`git status` before every commit. `AI_SERVER_API_KEY` is baked into the
Flutter binary via `--dart-define` at build time, not stored in source.
