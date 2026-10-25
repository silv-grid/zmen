# Firestore Schema

Scope: PRO assessments and history only. No URO, Care, or Chatbot
collections — see `docs/ARCHITECTURE.md` §1.

## Ownership is the path

```text
/users/{uid}
  ├── pro_assessments/{docId}
  └── history/{entryId}
```

`{uid}` is the Firebase Auth UID. A query rooted at `/users/{uid}` cannot
return another user's data, and `firebase/firestore.rules` enforces
`request.auth.uid == uid` at every level.

## `/users/{uid}`

```json
{
  "uid": "abc123",
  "email": "user@example.com",
  "displayName": "Juan Dela Cruz",
  "age": "34",
  "address": "Quezon City",
  "avatarId": "char-03",
  "createdAt": "<serverTimestamp>",
  "updatedAt": "<serverTimestamp>"
}
```

Created by `AuthRepository.signUp` at signup, edited from the Account screen.
`age`, `address` and `avatarId` are optional and written by Edit Profile through `ProfileRepository.save`.

`avatarId` (ELE-116) is an optional string from the fixed allow-list `char-01` to `char-12` (`kAvatarIds` in `lib/data/models/user_profile.dart`).
The field being absent means the initials avatar.
Clearing the avatar deletes the field; writing `null` is denied by the rules.
Readers map a missing, non-string or unknown id to null, so old clients and old data keep working.
The avatar is saved in the same write as `displayName`, `age` and `address`.

Rules (`firebase/firestore.rules`):

- **Create:** the signed-in owner only, and `data.uid` must equal the path `{uid}` (ELE-75).
  A profile that names another user's UID, or has no `uid` field, is denied.
  Creating the profile does not require a verified email, because signup writes it before the verification step.
- **Update:** the owner only, and `uid` cannot change.
- **Create and update:** if `avatarId` is present it must be a string in the allow-list (ELE-116).
- **Read:** the owner only.
- **Delete:** denied for everyone, so the app has no account deletion.

## `/users/{uid}/pro_assessments/{docId}`

Written by `ProAssessmentRepository.save` when the PRO results screen loads.
Append-only per the security rules — a screening result is never edited or
deleted after the fact.

```json
{
  "assessmentType": "pro_assessment",
  "classificationResult": "Normal",
  "phLevel": 7.2,
  "spermConcentration": 61.0,
  "viscosity": 45.0,
  "abnormalCount": 1,
  "abnormalParameters": ["pH Level"],
  "scoringVersion": "pro-assessment-v1",
  "createdAt": "<serverTimestamp>"
}
```

`viscosity` is an explicit `null` when the user skipped that phase.

## `/users/{uid}/history/{entryId}`

One document per entry, not one array-valued document per user — the
one-document-per-user design in the legacy MongoDB spec would hit Firestore's
1 MiB cap and rewrite the whole array on every append. Written in the same
`WriteBatch` as the assessment it summarizes, so a partial write can't leave
one without the other.

```json
{
  "entryType": "pro_assessment",
  "title": "ZMEN PRO Assessment",
  "result": "Normal",
  "resultBadge": "low",
  "sourceCollection": "pro_assessments",
  "sourceId": "<docId of the full record>",
  "phLevel": 7.2,
  "spermConcentration": 61.0,
  "viscosity": 45.0,
  "createdAt": "<serverTimestamp>"
}
```

The metric fields (ELE-19) are `phLevel` (number), `spermConcentration` (number) and `viscosity` (number or `null`).
They are copies of the values on the
linked `pro_assessments` document (`docs/DESIGN.md` §7 D7), so History cards
and Home trends need no second read. `viscosity` is an explicit `null` when
the user skipped that phase. Entries written before this change have none of
the three fields; `HistoryEntry` parses them as null and `hasMetrics` is
false. `ProAssessmentRepository.withMetrics(entry)` fills them in for such
entries with one `getAssessment(sourceId)` read, and returns entries that
already have them untouched. The security rules do not change: history is
still create-only for a verified owner.

The History screen queries this collection with
`orderBy('createdAt', descending: true).limit(20)` — a fixed-cost read
regardless of how long the user has been enrolled.

## What's not here

No `care_content` — the doctor finder queries OpenStreetMap's Overpass API
live and stores nothing (`docs/ARCHITECTURE.md` §7). No
`chat_messages` — there is no chatbot in this build. No `uro_assessments` /
`uro_strip_scans` — URO is out of scope entirely.

## Field naming

Firestore fields are `lowerCamelCase`. The legacy docs use `snake_case`
throughout — expect the mismatch when cross-reading
`docs/legacy-backend-core-spec.md`.
