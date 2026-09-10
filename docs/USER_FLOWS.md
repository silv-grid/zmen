# User Flow

One flow in this build: ZMEN PRO. No accounts, no navigation beyond it — the
app opens straight into the first screen.

## Screen map

| Screen | Legacy reference | Status |
|---|---|---|
| `PhStripScanScreen` | `pro/PhStripScanScreen.js` | Real camera capture, real `/detect-ph/` call |
| `SemenScanScreen` | `pro/SemenScanScreen.js` | Real camera capture, real `/sperm-count/` call |
| `ViscosityInputScreen` | `pro/ViscosityInputScreen.js` | Real slider, real `/predict/` call. Motility dropped — the classifier never consumed it |
| `ProResultsScreen` | `pro/ProResultsScreen.js` | Real classification + WHO metric statuses, no invented arithmetic |

Everything else from the legacy app — URO, Care, History, Chatbot, Profile,
auth — is out of scope for this build (`docs/ARCHITECTURE.md` §1).

## Flow

```text
Launch
  → PhStripScan
      capture photo
      → POST /zmen-pro/detect-ph/     → phLevel
  → SemenScan
      capture photo
      → POST /zmen-pro/sperm-count/   → concentration
  → ViscosityInput
      slider entry
      → POST /zmen-pro/predict/       → classification (Normal | BPH)
  → ProResults
      classification + risk tier
      + per-metric WHO Normal/Abnormal status
      "Retake PRO Flow" → back to PhStripScan
```

State (`ProFlowState`) is carried forward screen to screen via constructor
parameters so a failure at step 3 does not discard the pH and semen results
from steps 1-2. Nothing is persisted once the flow completes or is abandoned —
there is no backend to persist it to.

## Waking the server

The AI server sleeps on the free tier. `PhStripScanScreen` fires
`GET /health` in `initState` so the container wakes while the user positions
the strip, rather than the first real request hanging for 30-60s.

## Error handling

Each screen surfaces `AiClientException.message` inline rather than crashing
or silently failing — a timed-out request (likely a cold start) gets a message
suggesting retry; a 400 from the server (e.g. "Uploaded file is empty" or an
unparseable pH result) is shown as-is so the user knows to retake the photo.
