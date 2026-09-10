# Scoring & Reference Rules

> **Read this before presenting any number in the UI as a health result.**

PRO is the only flow in this build. Three inputs feed one classification, plus
two independently-referenced metric statuses.

## Validation status — read first

| Rule | Where it lives | Validated? |
|---|---|---|
| pH threshold tree | `app/services/ph_service.py` | **No — uncalibrated** |
| Sperm concentration formula | `app/services/sperm_service.py` | Preserved from original; **has a known bug**, see §2 |
| Normal/BPH classifier | `models/random_forest_huawei.onnx` | Trained; provenance unknown, no training script in either repo |
| WHO reference ranges | `docs/legacy-backend-core-spec.md` | Yes — WHO 2021, the only citable numbers in this flow |

The app must carry the "screening support only, not a diagnosis" disclaimer on
every result surface.

## 1. pH detection

Deterministic threshold tree over four HSV band hues, unchanged from the
original `pHLevel.py` (now `app/services/ph_service.py`):

```text
decode → resize 60x200 → HSV → 4 horizontal bands
       → per-band mode hue
       → threshold tree → pH value or "Unknown"
```

It was tuned against one specific brand of litmus strip under unknown
lighting. There is no calibration data in either repo to validate or retune it.

## 2. Sperm concentration

```text
perUl = (detectionCount × 20) / (0.2 × 0.1)
concentration = round((perUl × 1000) / 1_000_000)     // millions per mL
```

`20` is the chamber dilution factor, `0.2 × 0.1` mm² the counting-grid field
area. Preserved exactly from the original `detector.py`.

**Known bug, inherited on purpose:** the original computes `valid_detections`
(detections above the 0.3 confidence threshold) and then only *prints* it —
`concentration` is derived from `num_detections`, the raw count, which
includes low-confidence detections. The refactored `sperm_service.py` returns
both `num_detections` and `valid_detections` so this can be fixed, but
`concentration` still uses the original field so results don't silently
change underneath anyone comparing against the old server. Decide which is
intended before trusting this in front of a class.

## 3. Classification

ONNX random forest over `[concentration, viscosity, phLevel]` →
`0 = Normal`, `1 = BPH`. 31 KB, trained elsewhere; no training script or
dataset is in either repo, so it cannot currently be retrained or audited.

### Risk mapping

```text
classifier "Normal" → Low
classifier "BPH"    → High
```

There is no Medium tier — the model is binary and outputs no probability, so
there is nothing to threshold. `RiskLevel` in the app only has `low`, `high`,
and `unknown` (for an unparseable result) — do not add a Medium tier without a
model change to back it.

## 4. WHO 2021 reference ranges

Computed independently of the classifier, purely to annotate each measured
value as Normal/Abnormal on the results screen:

| Parameter | Reference |
|---|---|
| Sperm concentration | ≥ 16 Million/mL |
| pH | ≥ 7.2 |

Volume (≥ 1.4 mL in the legacy spec) is dropped — this build never collects a
volume input.

## 5. What's not scored

Motility and image-derived viscosity were never implemented in the original
and are not implemented here; viscosity is entered by hand via a slider
(0-100, matching the legacy UI's range, unitless — the original training data's
scale for this input is unknown).
