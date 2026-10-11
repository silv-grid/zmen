import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/history_entry.dart';
import '../models/risk_level.dart';
import '../services/firebase_status.dart';

/// Persists a completed test and its history-timeline entry together, so a
/// partial write cannot leave one without the other
/// (docs/FIRESTORE_SCHEMA.md).
///
/// Every method degrades quietly when Firebase is not configured: reads yield
/// an empty stream and writes throw a message the UI can show. That keeps the
/// app demoable before `flutterfire configure` has been run.
class ProAssessmentRepository {
  ProAssessmentRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _injectedFirestore = firestore,
      _injectedAuth = auth;

  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuth? _injectedAuth;

  bool get _available => FirebaseStatus.isReady || _injectedFirestore != null;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;

  String? get _uid => _available ? _auth.currentUser?.uid : null;

  Future<void> save({
    required String classificationResult,
    required double phLevel,
    required double spermConcentration,
    // Null when the user skipped the optional viscosity phase. Persisting 0
    // instead would make a skipped step indistinguishable from a real reading
    // once the report is reopened from History.
    required double? viscosity,
    required int abnormalCount,
    required List<String> abnormalParameters,
  }) async {
    if (!_available) {
      throw StateError(FirebaseStatus.notConfiguredMessage);
    }

    final uid = _uid;
    if (uid == null) {
      throw StateError('Cannot save a result while signed out.');
    }

    final userDoc = _firestore.collection('users').doc(uid);
    final assessmentRef = userDoc.collection('pro_assessments').doc();
    final historyRef = userDoc.collection('history').doc();

    final batch = _firestore.batch();
    batch.set(assessmentRef, {
      'assessmentType': 'pro_assessment',
      'classificationResult': classificationResult,
      'phLevel': phLevel,
      'spermConcentration': spermConcentration,
      'viscosity': viscosity,
      'abnormalCount': abnormalCount,
      'abnormalParameters': abnormalParameters,
      'scoringVersion': 'pro-assessment-v1',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(historyRef, {
      ...historyData(
        classificationResult: classificationResult,
        phLevel: phLevel,
        spermConcentration: spermConcentration,
        viscosity: viscosity,
        sourceId: assessmentRef.id,
      ),
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  /// The history document minus `createdAt`. The metric values are copied
  /// from the assessment so History and Home need no second read.
  @visibleForTesting
  static Map<String, dynamic> historyData({
    required String classificationResult,
    required double phLevel,
    required double spermConcentration,
    required double? viscosity,
    required String sourceId,
  }) {
    return {
      'entryType': 'pro_assessment',
      'title': 'ZMEN PRO Assessment',
      'result': classificationResult,
      'resultBadge': RiskLevel.fromClassification(classificationResult).badge,
      'sourceCollection': 'pro_assessments',
      'sourceId': sourceId,
      'phLevel': phLevel,
      'spermConcentration': spermConcentration,
      'viscosity': viscosity,
    };
  }

  /// Returns [entry] with its metrics filled in. Entries written before the
  /// metric fields existed fall back to [getAssessment] on `sourceId`; entries
  /// that already have them are returned as-is without a read.
  Future<HistoryEntry> withMetrics(HistoryEntry entry) async {
    if (entry.hasMetrics) return entry;
    return entry.mergeAssessment(await getAssessment(entry.sourceId));
  }

  Stream<List<HistoryEntry>> watchHistory({int limit = 20}) {
    final uid = _uid;
    if (uid == null) return Stream.value(const <HistoryEntry>[]);

    return _firestore
        .collection('users')
        .doc(uid)
        .collection('history')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => [for (final doc in snap.docs) HistoryEntry.fromDoc(doc)],
        );
  }

  Future<Map<String, dynamic>?> getAssessment(String id) async {
    final uid = _uid;
    if (uid == null) return null;

    final doc = await _firestore
        .collection('users')
        .doc(uid)
        .collection('pro_assessments')
        .doc(id)
        .get();
    return doc.data();
  }
}
