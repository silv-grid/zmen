import '../../../data/models/risk_level.dart';
import 'uro_scoring.dart';

/// One selectable answer. [score] is a 0.0-1.0 severity fraction that gets
/// multiplied by the owning question's weight.
class UroChoice {
  const UroChoice({required this.id, required this.label, required this.score});

  final String id;
  final String label;
  final double score;
}

class UroQuestion {
  const UroQuestion({
    required this.id,
    required this.text,
    required this.weight,
    required this.choices,
  });

  final String id;
  final String text;

  /// Points this question contributes at maximum severity. Weights across all
  /// questions sum to 100.
  final double weight;
  final List<UroChoice> choices;
}

class UroBreakdownItem {
  const UroBreakdownItem({
    required this.questionId,
    required this.questionText,
    required this.questionWeight,
    required this.choiceId,
    required this.choiceLabel,
    required this.choiceScore,
    required this.weightedPoints,
  });

  final String questionId;
  final String questionText;
  final double questionWeight;
  final String choiceId;
  final String choiceLabel;
  final double choiceScore;
  final double weightedPoints;

  Map<String, dynamic> toMap() => {
    'question_id': questionId,
    'question_text': questionText,
    'question_weight': questionWeight,
    'choice_id': choiceId,
    'choice_label': choiceLabel,
    'choice_score': choiceScore,
    'weighted_points': weightedPoints,
  };
}

class UroAssessmentResult {
  const UroAssessmentResult({
    required this.answers,
    required this.breakdown,
    required this.scorePercentage,
    required this.riskLevel,
    required this.riskFlags,
  });

  final Map<String, String> answers;
  final List<UroBreakdownItem> breakdown;
  final double scorePercentage;
  final RiskLevel riskLevel;
  final List<String> riskFlags;

  Map<String, dynamic> toMap() => {
    'assessment_type': 'health_assessment',
    'answers': answers,
    'breakdown': [for (final item in breakdown) item.toMap()],
    'score_percentage': scorePercentage,
    'risk_level': riskLevel.label,
    'risk_flags': riskFlags,
    'scoring_version': UroScoring.version,
  };
}
