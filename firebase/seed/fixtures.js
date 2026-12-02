// Fixture data for the seeded test user (ELE-79). No network code here.
//
// EMULATOR-ONLY credentials. They only mean anything inside the local Auth
// emulator (demo-zmen); never create this account anywhere else.
//
// Shapes follow docs/FIRESTORE_SCHEMA.md and what
// ProAssessmentRepository.save writes (lib/data/repositories/
// pro_assessment_repository.dart:58-78, historyData at :86-104).
'use strict';

const UID = 'seed-test-user';
const EMAIL = 'tester@zmen.test';
const PASSWORD = 'zmen-test-123';
const DISPLAY_NAME = 'Test Patient';

const DAY_MS = 24 * 60 * 60 * 1000;

// abnormalParameters come from WhoReference.buildMetrics
// (lib/features/test/domain/who_reference.dart:10-27): 'Sperm Concentration'
// is abnormal below 16, 'pH Level' below 7.2, collected in that order by
// finished_test_page.dart:47-50. Note pH 8.1 is NOT abnormal there (>= 7.2),
// so the outlier carries no abnormal parameter.
//
// classificationResult is the ONNX model's output (SCORING.md section 3) and
// cannot be derived here; these are fixture values, 'Normal' or 'BPH' only
// (classifier_service.py:7). resultBadge follows RiskLevel.fromClassification
// (lib/data/models/risk_level.dart:19-27): Normal -> low, BPH -> high.
const ASSESSMENTS = [
  { n: 1, daysAgo: 35, ph: 7.3, conc: 62.0, visc: 45.0, result: 'Normal', abnormal: [] },
  { n: 2, daysAgo: 28, ph: 7.0, conc: 58.0, visc: 44.0, result: 'Normal', abnormal: ['pH Level'] },
  // Viscosity phase skipped: explicit null, as the schema allows.
  { n: 3, daysAgo: 21, ph: 7.2, conc: 64.0, visc: null, result: 'Normal', abnormal: [] },
  // pH outlier.
  { n: 4, daysAgo: 14, ph: 8.1, conc: 55.0, visc: 50.0, result: 'Normal', abnormal: [] },
  { n: 5, daysAgo: 7, ph: 7.5, conc: 12.0, visc: 46.0, result: 'BPH', abnormal: ['Sperm Concentration'] },
  { n: 6, daysAgo: 2, ph: 7.3, conc: 63.0, visc: 45.0, result: 'Normal', abnormal: [] },
];

const BADGE = { Normal: 'low', BPH: 'high' };

function userDoc(now) {
  return { uid: UID, email: EMAIL, displayName: DISPLAY_NAME, createdAt: now, updatedAt: now };
}

function assessmentDoc(a, now) {
  return {
    assessmentType: 'pro_assessment',
    classificationResult: a.result,
    phLevel: a.ph,
    spermConcentration: a.conc,
    viscosity: a.visc,
    abnormalCount: a.abnormal.length,
    abnormalParameters: a.abnormal,
    scoringVersion: 'pro-assessment-v1',
    createdAt: new Date(now.getTime() - a.daysAgo * DAY_MS),
  };
}

function historyDoc(a, now) {
  return {
    entryType: 'pro_assessment',
    title: 'ZMEN PRO Assessment',
    result: a.result,
    resultBadge: BADGE[a.result],
    sourceCollection: 'pro_assessments',
    sourceId: `seed-pa-${a.n}`,
    phLevel: a.ph,
    spermConcentration: a.conc,
    viscosity: a.visc,
    createdAt: new Date(now.getTime() - a.daysAgo * DAY_MS),
  };
}

// [documentPath, data] pairs, parents before children.
function allDocs(now = new Date()) {
  const docs = [[`users/${UID}`, userDoc(now)]];
  for (const a of ASSESSMENTS) {
    docs.push([`users/${UID}/pro_assessments/seed-pa-${a.n}`, assessmentDoc(a, now)]);
    docs.push([`users/${UID}/history/seed-h-${a.n}`, historyDoc(a, now)]);
  }
  return docs;
}

module.exports = { UID, EMAIL, PASSWORD, DISPLAY_NAME, ASSESSMENTS, allDocs };
