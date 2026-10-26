import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zmen_mobile/core/theme/theme.dart';
import 'package:zmen_mobile/core/widgets/widgets.dart';
import 'package:zmen_mobile/features/auth/presentation/login_page.dart';
import 'package:zmen_mobile/features/auth/presentation/signup_page.dart';

import 'helpers/bundled_fonts.dart';
import 'helpers/fake_app_services.dart';

/// ELE-137 (QA): app name "ZMEN", launcher icon resources that resolve, and
/// the upright ZMEN lockup (painted mark + PJS 800 word) on Login and Sign Up.
const _res = 'android/app/src/main/res';

/// The `@drawable/x` / `@mipmap/x` references in [xml].
Iterable<(String, String)> _refs(String xml) => RegExp(
  r'@(drawable|mipmap)/([a-z0-9_]+)',
).allMatches(xml).map((m) => (m.group(1)!, m.group(2)!));

/// Whether some `res/<type>*/<name>.(xml|png)` exists.
bool _resourceExists(String type, String name) => Directory(_res)
    .listSync()
    .whereType<Directory>()
    .where((d) => d.uri.pathSegments.reversed.elementAt(1).startsWith(type))
    .any(
      (d) =>
          File('${d.path}/$name.xml').existsSync() ||
          File('${d.path}/$name.png').existsSync(),
    );

/// Width and height from a PNG's IHDR chunk.
(int, int) _pngSize(String path) {
  final b = File(path).readAsBytesSync();
  expect(b.sublist(1, 4), 'PNG'.codeUnits, reason: '$path is a PNG');
  int u32(int o) => (b[o] << 24) | (b[o + 1] << 16) | (b[o + 2] << 8) | b[o + 3];
  return (u32(16), u32(20));
}

Future<void> _pump(
  WidgetTester tester,
  Widget page, {
  Size size = const Size(393, 852),
  double scale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => fakeServicesBuilder(
        context,
        MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
      ),
      home: page,
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadBundledFonts);

  group('Android resources', () {
    test('the app is labelled "ZMEN" and uses @mipmap/ic_launcher', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      expect(manifest, contains('android:label="ZMEN"'));
      expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
    });

    test('the adaptive icon has background, foreground and monochrome, and '
        'every reference resolves', () {
      final xml = File(
        '$_res/mipmap-anydpi-v26/ic_launcher.xml',
      ).readAsStringSync();
      for (final layer in ['background', 'foreground', 'monochrome']) {
        expect(xml, contains('<$layer android:drawable='), reason: layer);
      }
      final refs = _refs(xml).toList();
      expect(refs, hasLength(3));
      for (final (type, name) in refs) {
        expect(_resourceExists(type, name), isTrue, reason: '@$type/$name');
      }
    });

    test('the vector layers are 108 dp, foreground and monochrome scaled 0.8 '
        'about the centre', () {
      for (final name in [
        'ic_launcher_background',
        'ic_launcher_foreground',
        'ic_launcher_monochrome',
      ]) {
        final xml = File('$_res/drawable-v26/$name.xml').readAsStringSync();
        expect(xml, startsWith('<?xml'));
        expect(xml, contains('android:viewportWidth="108"'), reason: name);
        expect(xml.trimRight(), endsWith('</vector>'), reason: name);
        if (name != 'ic_launcher_background') {
          for (final attr in [
            'android:pivotX="54"',
            'android:pivotY="54"',
            'android:scaleX="0.8"',
            'android:scaleY="0.8"',
          ]) {
            expect(xml, contains(attr), reason: '$name $attr');
          }
        }
      }
      final bg = File(
        '$_res/drawable-v26/ic_launcher_background.xml',
      ).readAsStringSync();
      expect(bg, contains('#FF14907F'));
      expect(bg, contains('#FF005E55'));
    });

    test('the legacy PNGs are the standard launcher sizes', () {
      const sizes = {
        'mdpi': 48,
        'hdpi': 72,
        'xhdpi': 96,
        'xxhdpi': 144,
        'xxxhdpi': 192,
      };
      for (final MapEntry(key: density, value: px) in sizes.entries) {
        expect(
          _pngSize('$_res/mipmap-$density/ic_launcher.png'),
          (px, px),
          reason: density,
        );
      }
    });
  });

  group('lockup', () {
    for (final (name, page) in [
      ('Login', const LoginPage()),
      ('Sign Up', const SignUpPage()),
    ]) {
      testWidgets('$name: one 34 px lockup, upright, no underline', (
        tester,
      ) async {
        await _pump(tester, page);
        final logo = find.byType(ZmenLogo);
        expect(logo, findsOneWidget);
        expect(tester.widget<ZmenLogo>(logo).fontSize, 34);
        expect(
          find.descendant(of: logo, matching: find.byType(ZmenMark)),
          findsOneWidget,
        );
        final word = tester.widget<Text>(
          find.descendant(of: logo, matching: find.text('ZMEN')),
        );
        final style = word.style!;
        expect(style.fontStyle ?? FontStyle.normal, FontStyle.normal);
        expect(style.decoration ?? TextDecoration.none, TextDecoration.none);
        expect(style.fontWeight, FontWeight.w800);
        expect(style.fontFamily, AppTypography.headingFamily);
        expect(style.color, AppColors.primary);
        // No leftover underline bar or italic wordmark anywhere in the logo.
        for (final t in tester.widgetList<Text>(
          find.descendant(of: logo, matching: find.byType(Text)),
        )) {
          expect(t.style?.fontStyle, isNot(FontStyle.italic));
        }
        expect(
          find.descendant(of: logo, matching: find.byType(Divider)),
          findsNothing,
        );
      });
    }

    for (final (w, h, scale) in [
      (320.0, 700.0, 1.0),
      (320.0, 700.0, 2.0),
      (393.0, 852.0, 1.5),
    ]) {
      testWidgets('Sign Up at ${w.toInt()} x$scale: the lockup fits, mark '
          'left of the word', (tester) async {
        await _pump(tester, const SignUpPage(), size: Size(w, h), scale: scale);
        expect(tester.takeException(), isNull);
        final logo = tester.getRect(find.byType(ZmenLogo));
        expect(logo.left, greaterThanOrEqualTo(0));
        expect(logo.right, lessThanOrEqualTo(w));
        final mark = tester.getRect(find.byType(ZmenMark));
        final word = tester.getRect(find.text('ZMEN'));
        expect(mark.right, lessThanOrEqualTo(word.left));
        expect(mark.center.dy, closeTo(word.center.dy, word.height / 2));
      });
    }
  });
}
