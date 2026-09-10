import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/features/uro/domain/uro_scoring.dart';

void main() {
  group('UroScoring', () {
    test('question weights sum to 100', () {
      final total = UroScoring.questions.fold<double>(
        0,
        (sum, question) => sum + question.weight,
      );
      expect(total, 100);
    });

    test('all-best answers score zero and land in the low tier', () {
      final answers = {
        for (final question in UroScoring.questions)
          question.id: question.choices.first.id,
      };

      final result = UroScoring.score(answers);

      expect(result.scorePercentage, 0);
      expect(result.riskLevel.label, 'Low');
      expect(result.riskFlags, isEmpty);
    });

    test('all-worst answers score 100 and land in the high tier', () {
      final answers = {
        for (final question in UroScoring.questions)
          question.id: question.choices.last.id,
      };

      final result = UroScoring.score(answers);

      expect(result.scorePercentage, 100);
      expect(result.riskLevel.label, 'High');
    });

    test('a severe indicator escalates the tier by one', () {
      // Otherwise-clean answers, but blood reported frequently.
      final answers = {
        for (final question in UroScoring.questions)
          question.id: question.choices.first.id,
      }..['blood'] = 'frequently';

      final result = UroScoring.score(answers);

      expect(result.riskFlags, contains('blood_in_urine_reported'));
      // 20 points alone is a "low" score, but the flag lifts it to medium.
      expect(result.riskLevel.label, 'Medium');
    });

    test('combined score falls back to assessment-only without a strip', () {
      expect(UroScoring.combined(assessmentScore: 40), 40);
      expect(
        UroScoring.combined(assessmentScore: 40, stripScore: 60),
        closeTo(48, 0.001),
      );
    });
  });
}
