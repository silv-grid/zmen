import 'package:cloud_firestore/cloud_firestore.dart';

/// One row in `/users/{uid}/history`. One document per entry — not the
/// legacy MongoDB design's single array, which would hit Firestore's 1MiB
/// document cap and rewrite itself on every append.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.title,
    required this.result,
    required this.resultBadge,
    required this.sourceId,
    required this.createdAt,
  });

  factory HistoryEntry.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    return HistoryEntry(
      id: doc.id,
      title: data['title'] as String? ?? 'Assessment',
      result: data['result'] as String? ?? '',
      resultBadge: data['resultBadge'] as String? ?? 'unknown',
      sourceId: data['sourceId'] as String? ?? doc.id,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  final String id;
  final String title;
  final String result;
  final String resultBadge;
  final String sourceId;
  final DateTime? createdAt;
}
