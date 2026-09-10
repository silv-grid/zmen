import '../../../data/models/risk_level.dart';
import 'uro_questionnaire.dart';

/// Weighted questionnaire scoring for the ZMEN URO flow.
///
/// Ported from the scoring described in `docs/legacy-backend-core-spec.md`
/// (sections 5.2 and 12.1). That document records the six symptom dimensions,
/// the `weighted_points = question_weight * choice_score` formula, the
/// Low/Medium/High buckets and the flag-based escalation, but it only preserves
/// one concrete weight (`freq = 14.0`) in its worked example.
///
/// TODO(calibration): the remaining weights and every `choice.score` below are
/// placeholders chosen to be internally consistent (weights sum to 100, scores
/// increase monotonically with symptom severity). They are NOT clinically
/// validated and MUST be reconciled against the original backend implementation
/// or a clinical reference before this is presented as a screening result.
abstract final class UroScoring {
  static const version = 'uro-assessment-v1';

  static const questions = <UroQuestion>[
    UroQuestion(
      id: 'freq',
      text: 'How often do you experience frequent urination?',
      // The one weight preserved verbatim in the legacy spec.
      weight: 14,
      choices: [
        UroChoice(id: 'never', label: 'Never', score: 0),
        UroChoice(id: 'rarely', label: 'Rarely', score: 0.2),
        UroChoice(id: 'sometimes', label: 'Sometimes', score: 0.45),
        UroChoice(id: 'often', label: 'Often', score: 0.75),
        UroChoice(id: 'always', label: 'Always', score: 1),
      ],
    ),
    UroQuestion(
      id: 'stream',
      text: 'How would you describe your urine stream?',
      weight: 18,
      choices: [
        UroChoice(id: 'normal', label: 'Normal', score: 0),
        UroChoice(id: 'slightly_weak', label: 'Slightly weak', score: 0.35),
        UroChoice(id: 'weak', label: 'Weak', score: 0.7),
        UroChoice(id: 'very_weak', label: 'Very weak or intermittent', score: 1),
      ],
    ),
    UroQuestion(
      id: 'night',
      text: 'How many times do you wake at night to urinate?',
      weight: 16,
      choices: [
        UroChoice(id: 'none', label: 'Not at all', score: 0),
        UroChoice(id: 'once', label: 'Once', score: 0.3),
        UroChoice(id: 'twice', label: 'Twice', score: 0.6),
        UroChoice(id: 'three_plus', label: 'Three or more times', score: 1),
      ],
    ),
    UroQuestion(
      id: 'pain',
      text: 'Do you feel pain or burning when urinating?',
      weight: 20,
      choices: [
        UroChoice(id: 'none', label: 'No pain', score: 0),
        UroChoice(id: 'mild_discomfort', label: 'Mild discomfort', score: 0.4),
        UroChoice(id: 'moderate', label: 'Moderate pain', score: 0.75),
        UroChoice(id: 'severe', label: 'Severe pain', score: 1),
      ],
    ),
    UroQuestion(
      id: 'blood',
      text: 'Have you noticed blood in your urine?',
      weight: 20,
      choices: [
        UroChoice(id: 'never', label: 'Never', score: 0),
        UroChoice(id: 'once', label: 'Once', score: 0.6),
        UroChoice(id: 'occasionally', label: 'Occasionally', score: 0.85),
        UroChoice(id: 'frequently', label: 'Frequently', score: 1),
      ],
    ),
    UroQuestion(
      id: 'family',
      text: 'Is there a family history of prostate or urinary conditions?',
      weight: 12,
      choices: [
        UroChoice(
          id: 'no_known_history',
          label: 'No known history',
          score: 0,
        ),
        UroChoice(id: 'distant', label: 'Distant relative', score: 0.5),
        UroChoice(id: 'immediate', label: 'Immediate family', score: 1),
      ],
    ),
  ];

  /// Answers that escalate risk regardless of the numeric score, per the
  /// "flag-based bump logic for severe clinical indicators" in the legacy spec.
  static const _flagRules = <String, ({Set<String> choiceIds, String flag})>{
    'blood': (
      choiceIds: {'occasionally', 'frequently'},
      flag: 'blood_in_urine_reported',
    ),
    'pain': (choiceIds: {'severe'}, flag: 'severe_pain_reported'),
    'stream': (choiceIds: {'very_weak'}, flag: 'obstructive_stream_reported'),
  };

  static UroAssessmentResult score(Map<String, String> answers) {
    final breakdown = <UroBreakdownItem>[];
    final flags = <String>[];
    var total = 0.0;

    for (final question in questions) {
      final choiceId = answers[question.id];
      if (choiceId == null) continue;

      final choice = question.choices.firstWhere(
        (candidate) => candidate.id == choiceId,
        orElse: () => throw ArgumentError(
          'Unknown choice "$choiceId" for question "${question.id}"',
        ),
      );

      final weightedPoints = question.weight * choice.score;
      total += weightedPoints;

      breakdown.add(
        UroBreakdownItem(
          questionId: question.id,
          questionText: question.text,
          questionWeight: question.weight,
          choiceId: choice.id,
          choiceLabel: choice.label,
          choiceScore: choice.score,
          weightedPoints: weightedPoints,
        ),
      );

      final rule = _flagRules[question.id];
      if (rule != null && rule.choiceIds.contains(choice.id)) {
        flags.add(rule.flag);
      }
    }

    return UroAssessmentResult(
      answers: answers,
      breakdown: breakdown,
      scorePercentage: double.parse(total.toStringAsFixed(2)),
      riskLevel: _bucket(total, flags),
      riskFlags: flags,
    );
  }

  static RiskLevel _bucket(double score, List<String> flags) {
    final base = switch (score) {
      < 30 => RiskLevel.low,
      < 60 => RiskLevel.medium,
      _ => RiskLevel.high,
    };

    // A severe clinical indicator lifts the tier by one, never lowers it.
    if (flags.isEmpty) return base;
    return switch (base) {
      RiskLevel.low => RiskLevel.medium,
      RiskLevel.medium => RiskLevel.high,
      _ => base,
    };
  }

  /// Combined URO score: `assessment * 0.60 + strip * 0.40`, falling back to
  /// the assessment at full weight when no strip scan exists.
  /// (Legacy spec section 12.3.)
  static double combined({
    required double assessmentScore,
    double? stripScore,
  }) => stripScore == null
      ? assessmentScore
      : assessmentScore * 0.60 + stripScore * 0.40;
}
