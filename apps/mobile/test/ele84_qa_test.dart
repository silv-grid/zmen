import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/services/facility_actions.dart';

/// ELE-84 QA gaps for `telUri`: where the `+` is read from, and that it never
/// leaks in from another segment, an extension or a digit-less segment.
void main() {
  group('ELE-84 QA telUri plus handling', () {
    const cases = <String, String?>{
      // A + after the first digit never counts, in any shape.
      '8123+': 'tel:8123',
      '0 0 +63 2': 'tel:00632',
      '02 8123 +63': 'tel:02812363',
      // A + in a later segment must not leak into the first one.
      '02 8123; +63 2 9999': 'tel:028123',
      '02 8123 / +63': 'tel:028123',
      // A digit-less segment is skipped, with its + (none before a digit).
      '+ n/a; 02 8123': 'tel:028123',
      'n/a; +63 2 8123': 'tel:+6328123',
      // An extension is cut first, so a + that follows it is ignored.
      '8123 x12 +5': 'tel:8123',
      '+63 2 8123 ext 5': 'tel:+6328123',
      // Whitespace and other separators before the +.
      '\t +63 2 8123': 'tel:+6328123',
      '(+63)/(02) 8123': 'tel:+63',
      // Still null when nothing is dialable.
      '+': null,
      '+ n/a': null,
    };
    cases.forEach((input, expected) {
      test('"${input.replaceAll('\t', r'\t')}" -> $expected', () {
        expect(telUri(input)?.toString(), expected);
      });
    });
  });
}
