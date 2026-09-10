# Scoring Rules

> **Read this before presenting any number in the UI as a health result.**

Three independent scoring paths feed the app. Two are deterministic arithmetic;
one is a trained model.

## Validation status — read first

| Rule set | Where it lives | Validated? |
|---|---|---|
| URO questionnaire weights | `lib/features/uro/domain/uro_scoring.dart` | **No — placeholders** |
| URO strip severity/weights | not implemented | **No — pipeline missing** |
| pH threshold tree | `app/services/ph_service.py` | **No — uncalibrated** |
| Sperm concentration formula | `app/services/sperm_service.py` | Preserved from original |
| Normal/BPH classifier | `models/random_forest_huawei.onnx` | Trained; provenance unknown |
| WHO reference ranges | `docs/legacy-backend-core-spec.md` | Yes — WHO 2021 |

Only the WHO reference ranges have a citable source. Everything else is either
inherited without provenance or invented as a placeholder. The app must carry the
"screening support only, not a diagnosis" disclaimer on every result surface, and
your writeup should be honest that these thresholds are not clinically validated.

## 1. URO questionnaire

Six weighted symptom dimensions. Each answer carries a `choiceScore` from 0.0
(no symptom) to 1.0 (worst), multiplied by the question's weight:

```text
weightedPoints = questionWeight × choiceScore
scorePercentage = Σ weightedPoints        (weights sum to 100)
```

| Question | id | Weight |
|---|---|---|
| Frequent urination | `freq` | 14 |
| Stream quality | `stream` | 18 |
| Nocturia | `night` | 16 |
| Pain or burning | `pain` | 20 |
| Blood in urine | `blood` | 20 |
| Family history | `family` | 12 |

**Only `freq = 14` is real.** It is the one weight preserved in the legacy
spec's worked example (section 5.2). The other five, and every `choiceScore`,
are placeholders chosen so weights sum to 100 and severity increases
monotonically. They are marked `TODO(calibration)` in the source. Reconcile them
against the original backend or a validated instrument such as the IPSS before
treating output as meaningful.

### Tiers

```text
score < 30            → Low
30 ≤ score < 60       → Medium
score ≥ 60            → High
```

### Flag escalation

Certain answers indicate something that a middling total score would hide — a
user reporting frequent haematuria scores only 20 points if everything else is
clean, which would read as "Low". So flags lift the tier by exactly one, and
never lower it:

| Flag | Triggered by |
|---|---|
| `blood_in_urine_reported` | `blood` = occasionally or frequently |
| `severe_pain_reported` | `pain` = severe |
| `obstructive_stream_reported` | `stream` = very weak |

## 2. URO strip — NOT IMPLEMENTED

The legacy spec describes this in detail but **no such code exists** in the AI
server. Specified behaviour, for whoever builds it:

- Detect strip ROI, segment 10 reagent pads
- Extract robust pad colour (median of central region, HSV-masked)
- Convert RGB → CIELAB, match nearest reference level per analyte
- Per-pad confidence from LAB distance
- Severity per parameter × clinical weight (weights sum to 1.0)
- Four tiers: Low / Mild / Moderate / High

Building it needs a **reference colour chart** — the manufacturer's printed
swatch values for each analyte at each level. That data is not in either repo and
must be sourced from the physical test kit before any of this can be written.

### Combined URO score

```text
combined = assessment × 0.60 + strip × 0.40
```

With no strip scan, the assessment is used at full weight. Implemented and tested
in `UroScoring.combined`.

## 3. PRO

Three inputs → one classification.

```text
pH strip image    → /zmen-pro/detect-ph/     → phLevel
semen microscopy  → /zmen-pro/sperm-count/   → concentration
viscosity         → entered by hand
                  → /zmen-pro/predict/       → "Normal" | "BPH"
```

### Concentration formula

```text
perUl = (detectionCount × 20) / (0.2 × 0.1)
concentration = round((perUl × 1000) / 1_000_000)     // millions per mL
```

`20` is the chamber dilution factor and `0.2 × 0.1` mm² the counting-grid field
area. Preserved exactly from the original `detector.py`.

**Note a real bug inherited from the original:** the formula uses
`num_detections` — the raw count — while `valid_detections` (those above the 0.3
confidence threshold) is computed and then only printed. So low-confidence
detections inflate the concentration. The refactored service returns both counts
so this can be corrected once someone decides which is intended; the reported
`concentration` still uses the original field to avoid silently changing results.

### Classifier

ONNX random forest over `[concentration, viscosity, phLevel]` → `0 = Normal`,
`1 = BPH`. 31 KB, trained elsewhere; no training script or dataset is in either
repo, so it cannot currently be retrained or audited.

### WHO 2021 reference ranges

Used for per-metric Normal/Abnormal status independently of the classifier:

| Parameter | Reference |
|---|---|
| Sperm concentration | ≥ 16 Million/mL |
| pH | ≥ 7.2 |
| Volume | ≥ 1.4 mL |

### Risk mapping

```text
classifier "Normal" → Low
classifier "BPH"    → High
```

There is no Medium tier — the model is binary and outputs no probability, so
there is nothing to threshold. Do not invent one.
