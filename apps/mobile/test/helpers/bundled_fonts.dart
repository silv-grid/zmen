import 'dart:convert';

import 'package:flutter/services.dart';

/// Families the app's theme asks for. Loading fails loudly without them.
const requiredBundledFonts = {'PlusJakartaSans', 'Inter'};

/// Registers every font the app bundles under `assets/fonts/`, one
/// `FontLoader` per family, and returns the family names it loaded.
///
/// The families and files come from `FontManifest.json`, which `flutter test`
/// builds from the `fonts:` section of `pubspec.yaml`, so nothing here
/// duplicates the pubspec. `FontLoader` has no weight argument: the weight of
/// each file comes from the font itself.
///
/// Call it once from `setUpAll`, outside any fake-async zone.
Future<Set<String>> loadBundledFonts({AssetBundle? bundle}) async {
  final assets = bundle ?? rootBundle;
  final manifest =
      json.decode(await assets.loadString('FontManifest.json')) as List;

  final loaded = <String>{};
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    final files = [
      for (final font in (entry['fonts'] as List).cast<Map<String, dynamic>>())
        if ((font['asset'] as String).startsWith('assets/fonts/'))
          font['asset'] as String,
    ];
    if (files.isEmpty) continue;

    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(assets.load(file));
    }
    await loader.load();
    loaded.add(family);
  }

  final missing = requiredBundledFonts.difference(loaded);
  if (missing.isNotEmpty) {
    throw StateError(
      'FontManifest.json has no bundled font for: ${missing.join(', ')}',
    );
  }
  return loaded;
}
