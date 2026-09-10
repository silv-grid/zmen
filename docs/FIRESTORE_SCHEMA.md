# Firestore Schema

Ported from the MongoDB collections specified in
`docs/legacy-backend-core-spec.md` section 5.

## Design change from the original

The MongoDB design keyed every collection by `user_email` and left ownership as
an application-layer check. That is fragile — one forgotten `where` clause leaks
another user's medical records.

Firestore is restructured so **ownership is the path**:

```text
/users/{uid}
  ├── uro_assessments/{docId}
  ├── uro_strip_scans/{docId}
  ├── pro_assessments/{docId}
  ├── history/{entryId}
  └── chat_messages/{messageId}
/care_content/{docId}
```

`{uid}` is the Firebase Auth UID, not the email. Emails change; UIDs do not.
A query rooted at `/users/{uid}` cannot return another user's data, and the
security rules enforce `request.auth.uid == uid` at every level.

## `/users/{uid}`

```json
{
  "uid": "abc123",
  "email": "user@example.com",
  "displayName": "Juan Dela Cruz",
  "dateOfBirth": "1998-04-12",
  "createdAt": "<serverTimestamp>",
  "updatedAt": "<serverTimestamp>"
}
```

No password field — Firebase Auth owns credentials. The legacy `hashed_password`
column disappears entirely, and with it the bcrypt dependency.

## `/users/{uid}/uro_assessments/{docId}`

Questionnaire result. Written by the app after local scoring.

```json
{
  "assessmentType": "health_assessment",
  "answers": { "freq": "sometimes", "stream": "slightly_weak", "night": "once",
               "pain": "mild_discomfort", "blood": "never", "family": "no_known_history" },
  "breakdown": [
    { "questionId": "freq", "questionText": "How often do you experience frequent urination?",
      "questionWeight": 14.0, "choiceId": "sometimes", "choiceLabel": "Sometimes",
      "choiceScore": 0.45, "weightedPoints": 6.3 }
  ],
  "scorePercentage": 32.5,
  "riskLevel": "Medium",
  "riskFlags": ["blood_in_urine_reported"],
  "scoringVersion": "uro-assessment-v1",
  "createdAt": "<serverTimestamp>"
}
```

`breakdown` is stored in full and denormalised on purpose. It lets the History
detail screen explain *why* a score came out the way it did without recomputing,
and it keeps old records readable after `scoringVersion` changes.

## `/users/{uid}/uro_strip_scans/{docId}`

**Blocked** — the AI pipeline that produces this does not exist yet. Schema is
recorded so the app can be written against it:

```json
{
  "assessmentType": "strip_scan",
  "stripScorePercentage": 48.25,
  "stripRiskLevel": "Mild",
  "parameterScores": [
    { "parameter": "Leukocytes", "value": "Trace", "unit": "cells/uL",
      "severityScore": 25, "weight": 0.3, "weightedScore": 7.5,
      "isNormal": false, "matchConfidence": 0.848, "detectedColorHex": "#DED9E3" }
  ],
  "abnormalCount": 3,
  "abnormalParameters": ["Leukocytes", "Nitrite", "Blood"],
  "flags": ["UTI-like pattern flag"],
  "scoringVersion": "uro-strip-v1",
  "createdAt": "<serverTimestamp>"
}
```

## `/users/{uid}/pro_assessments/{docId}`

```json
{
  "assessmentType": "pro_assessment",
  "classificationResult": "Normal",
  "metrics": [
    { "parameter": "Sperm Concentration", "value": "61.0 Million/mL",
      "numericValue": 61.0, "unit": "Million/mL", "status": "Normal",
      "isNormal": true, "reference": ">= 16 Million/mL (WHO 2021)" }
  ],
  "abnormalCount": 1,
  "abnormalParameters": ["pH Level"],
  "viscosityLabel": "Normal",
  "viscosityValue": 10.0,
  "rawInputs": { "phLevel": "7", "spermConcentration": "61",
                 "viscosityValue": 10.0, "volumeMl": 2.5 },
  "scoringVersion": "pro-assessment-v1",
  "createdAt": "<serverTimestamp>"
}
```

`rawInputs` preserves exactly what went into the model. If the classifier is
retrained, old predictions can be replayed against the new one.

## `/users/{uid}/history/{entryId}`

The legacy design stored history as **one document per user with an `entries`
array**. That is a MongoDB habit and it breaks on Firestore: documents cap at
1 MiB, the whole array is re-read on every open, and appending rewrites the
entire document.

Here each entry is its own document:

```json
{
  "entryType": "uro_assessment",
  "title": "ZMEN URO Assessment",
  "result": "Mild Risk (38.8%)",
  "resultBadge": "mild",
  "sourceCollection": "uro_assessments",
  "sourceId": "<docId of the full record>",
  "createdAt": "<serverTimestamp>"
}
```

Paginated with `orderBy('createdAt', descending: true).limit(20)`, so the History
screen reads 20 documents regardless of how long the user has been enrolled.
`sourceId` links to the full record for the detail screen.

Written client-side in the same `WriteBatch` as the assessment itself, so a
record and its timeline entry either both land or neither does.

## `/care_content/{docId}`

Editorial content for the Care tab — doctors, articles, tips, kit info. Shared
across all users, world-readable to signed-in clients, never client-writable.

```json
{
  "category": "doctor | article | tip | kit_info",
  "title": "…",
  "body": "…",
  "specialty": "Urology",
  "publishedAt": "<serverTimestamp>"
}
```

## Indexes

Subcollection queries filtered only by `createdAt` use automatic single-field
indexes. The composite indexes in `firebase/firestore.indexes.json` cover:

- `history` filtered by `entryType` and ordered by `createdAt` — the History
  screen's per-flow filter tabs.
- `care_content` filtered by `category` and ordered by `publishedAt`.

## Field naming

Firestore fields are `lowerCamelCase`, unlike the legacy `snake_case`. This
matches Dart conventions and avoids a mapping layer in every model class. The
legacy docs use snake_case throughout — expect the mismatch when cross-reading.
