import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/history_entry.dart';

/// Persists a completed PRO assessment and its history-timeline entry
/// together, so a partial write can't leave one without the other
/// (docs/FIRESTORE_SCHEMA.md).
class ProAssessmentRepository {
  ProAssessmentRepository({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String? get _uid => _auth.currentUser?.uid;

  Future<void> save({
    required String classificationResult,
    required double phLevel,
    required double spermConcentration,
    required double viscosity,
    required int abnormalCount,
    required List<String> abnormalParameters,
  }) async {
    final uid = _uid;
    if (uid == null) {
      throw StateError('Cannot save an assessment while signed out.');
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
      'entryType': 'pro_assessment',
      'title': 'ZMEN PRO Assessment',
      'result': classificationResult,
      'resultBadge': classificationResult == 'Normal' ? 'low' : 'high',
      'sourceCollection': 'pro_assessments',
      'sourceId': assessmentRef.id,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  Stream<List<HistoryEntry>> watchHistory({int limit = 20}) {
    final uid = _uid;
    if (uid == null) return const Stream.empty();

    return _firestore
        .collection('users')
        .doc(uid)
        .collection('history')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => [for (final doc in snap.docs) HistoryEntry.fromDoc(doc)]);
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
