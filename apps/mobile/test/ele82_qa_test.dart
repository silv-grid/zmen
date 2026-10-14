import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/facility_actions.dart';

// ELE-82 QA gap tests for telUri.
void main() {
  group('ELE-82 QA telUri', () {
    const cases = <String, String>{
      // The extension cut must not fire on an x inside a word.
      'Fax 0917 123 4567': 'tel:09171234567',
      'Dr Max 0917 123 4567': 'tel:09171234567',
      // Separator without spaces, and leading whitespace before the plus.
      '+63 2 1234;+63 2 5678': 'tel:+6321234',
      '0917 123 4567,0918 765 4321': 'tel:09171234567',
      '  +63 2 1234': 'tel:+6321234',
      // An extension glued to the number still cuts, and a later number is
      // not reached through it.
      '0917 123 4567x12; 0918 765 4321': 'tel:09171234567',
      '+63 2 8123 4567 EXT. 5 / 0918 765 4321': 'tel:+63281234567',
      // A plus after the first digit is dropped, only a leading one is kept.
      '+63 2+8123': 'tel:+6328123',
    };
    cases.forEach((input, expected) {
      test('"$input" -> $expected', () {
        expect(telUri(input).toString(), expected);
      });
    });

    test('null when only separators, plus signs or an extension remain', () {
      expect(telUri('+'), isNull);
      expect(telUri('x 12'), isNull);
      expect(telUri('n/a / none, ext 4'), isNull);
      expect(telUri(''), isNull);
      expect(telUri(null), isNull);
    });
  });
}
