import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/bundled_fonts.dart';

const _sample = 'Hamburgefonstiv 0123456789';

double _width(String family, FontWeight weight) {
  final painter = TextPainter(
    text: TextSpan(
      text: _sample,
      style: TextStyle(fontFamily: family, fontSize: 32, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  return painter.width;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Set<String> loaded;
  setUpAll(() async {
    loaded = await loadBundledFonts();
  });

  test('registers the families the theme asks for', () {
    expect(loaded, containsAll(requiredBundledFonts));
  });

  // Unregistered families fall back to the flutter_test font (Ahem), so a
  // registered family only measures differently if its glyphs really loaded.
  group('loaded fonts render with their own glyphs', () {
    test('each family differs from an unregistered one', () {
      final fallback = _width('NotARegisteredFamily', FontWeight.w400);
      for (final family in requiredBundledFonts) {
        expect(
          _width(family, FontWeight.w400),
          isNot(fallback),
          reason: family,
        );
      }
    });

    test('PlusJakartaSans and Inter differ from each other', () {
      expect(
        _width('PlusJakartaSans', FontWeight.w400),
        isNot(_width('Inter', FontWeight.w400)),
      );
    });
  });

  group('declared weights resolve to different files', () {
    test('Inter 400 vs 700', () {
      expect(
        _width('Inter', FontWeight.w700),
        isNot(_width('Inter', FontWeight.w400)),
      );
    });

    test('PlusJakartaSans 400 vs 800', () {
      expect(
        _width('PlusJakartaSans', FontWeight.w800),
        isNot(_width('PlusJakartaSans', FontWeight.w400)),
      );
    });
  });
}
