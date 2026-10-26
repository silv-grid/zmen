# Local test account and images

Account verified in the local demo-zmen emulator on 2026-10-22:

- Email: `tester@zmen.test`
- Password: `zmen-test-123`
- Six history entries, six matching assessments, and one profile already present.
- Includes Normal/BPH fixture results, skipped viscosity, and varying pH values.

These credentials are emulator-only.
Run `npm run seed` from `firebase/` if you restart an emulator without seeded data.

Images were copied to the running Android emulator at `/sdcard/Pictures/ZmenTest` and registered with the media scanner.
In ZMEN, select Gallery during the corresponding test phase.
Use the original images without cropping, rotating, or photographing the screen for deterministic pH results.

| File | Purpose | Observed local result |
|---|---|---|
| ph-6.png | pH phase | 6 |
| ph-7.png | pH phase | 7 |
| ph-8.png | pH phase | 8 |
| ph-unknown.png | Unreadable pH path | Unknown, Please refer to manual checking |
| synthetic-microscopy.png | Semen upload/inference smoke test | 93 raw detections, 0 confident detections, concentration 93 |
| blank-control.png | Blank semen-image control | 100 raw detections, 0 confident detections, concentration 100 |

The microscopy image is AI-generated, not a real specimen or annotated validation sample.
The blank-image result demonstrates the inherited raw-count concentration bug documented in `docs/SCORING.md`.
Neither sperm result establishes accuracy or a real concentration.
Screening support only, not a diagnosis.

Verification used the real server routes and models in a separate FastAPI TestClient process with API-key enforcement disabled only for that process.
All six requests returned HTTP 200; exact pH outputs were asserted.
Evidence: `in-process-results.json`.
The running HTTP server initially returned HTTP 500 because API_KEY was not configured; that evidence is in `observed-results.json`.
No running-server settings were changed.

To configure authentication, create `services/ai-server/.env` from `.env.example`, set `API_KEY` to your own random secret, and restart the server.
Build the app with the same `AI_SERVER_API_KEY` value.
For local-only testing, start the server with `REQUIRE_API_KEY=false .venv/bin/python main.py` from `services/ai-server/`.
Do not disable authentication on a publicly exposed server.

Regenerate pH fixtures from the repository root:

```bash
services/ai-server/.venv/bin/python output/ai-test-images/generate_ph_fixtures.py
```

Verify in a separate local test process:

```bash
services/ai-server/.venv/bin/python output/ai-test-images/verify_local.py --in-process
```

Omit `--in-process` to exercise the running localhost server; that mode expects local API-key enforcement to be disabled.
