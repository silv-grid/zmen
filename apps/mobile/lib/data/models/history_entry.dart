import 'package:cloud_firestore/cloud_firestore.dart';

/// One row in `/users/{uid}/history`. One document per entry — not the
/// legacy MongoDB design's single array, which would hit Firestore's 1MiB
/// document cap and rewrite itself on every append.
///
/// The metric fields are null on entries written before docs/DESIGN.md §7 D7;
/// use [hasMetrics] and `ProAssessmentRepository.withMetrics` to fill them
/// from the full assessment record.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.title,
    required this.result,
    required this.resultBadge,
    required this.sourceId,
    required this.createdAt,
    this.phLevel,
    this.spermConcentration,
    this.viscosity,
  });

  factory HistoryEntry.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    return HistoryEntry.fromData(
      doc.id,
      data,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  factory HistoryEntry.fromData(
    String id,
    Map<String, dynamic> data, {
    DateTime? createdAt,
  }) {
    return HistoryEntry(
      id: id,
      title: data['title'] as String? ?? 'Assessment',
      result: data['result'] as String? ?? '',
      resultBadge: data['resultBadge'] as String? ?? 'unknown',
      sourceId: data['sourceId'] as String? ?? id,
      createdAt: createdAt,
      phLevel: (data['phLevel'] as num?)?.toDouble(),
      spermConcentration: (data['spermConcentration'] as num?)?.toDouble(),
      viscosity: (data['viscosity'] as num?)?.toDouble(),
    );
  }

  final String id;
  final String title;
  final String result;
  final String resultBadge;
  final String sourceId;
  final DateTime? createdAt;
  final double? phLevel;
  final double? spermConcentration;

  /// Null both on old entries and when the user skipped the viscosity phase.
  final double? viscosity;

  /// False for entries that predate the metric fields. Viscosity is not part
  /// of the check because null is a legitimate "skipped" value.
  bool get hasMetrics => phLevel != null && spermConcentration != null;

  /// Fills the metrics from the full `pro_assessments` document. Returns this
  /// entry unchanged when it already has metrics or [assessment] is null.
  HistoryEntry mergeAssessment(Map<String, dynamic>? assessment) {
    if (hasMetrics || assessment == null) return this;
    return HistoryEntry(
      id: id,
      title: title,
      result: result,
      resultBadge: resultBadge,
      sourceId: sourceId,
      createdAt: createdAt,
      phLevel: (assessment['phLevel'] as num?)?.toDouble(),
      spermConcentration: (assessment['spermConcentration'] as num?)
          ?.toDouble(),
      viscosity: (assessment['viscosity'] as num?)?.toDouble(),
    );
  }
}
