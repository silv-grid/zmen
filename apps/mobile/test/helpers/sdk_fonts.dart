import 'dart:io';

import 'package:flutter/services.dart';

/// Files taken from the Flutter SDK cache, by family. Names are the lowercase
/// spelling the harness always used; the lookup ignores case because the cache
/// ships `MaterialIcons-Regular.otf` and Linux file systems are case-sensitive.
const sdkFonts = <String, List<String>>{
  'Roboto': [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
    'roboto-black.ttf',
  ],
  'MaterialIcons': ['materialicons-regular.otf'],
};

/// Locates `artifacts/material_fonts` in the Flutter SDK cache, relative to the
/// running Dart executable. The layout differs between SDK installs, so several
/// candidates are tried. Returns null if none exists.
Directory? findMaterialFontsDir() {
  final exe = Directory(File(Platform.resolvedExecutable).parent.path);
  for (final base in [
    exe.parent.parent,
    exe.parent.parent.parent,
    exe.parent,
  ]) {
    final dir = Directory('${base.path}/artifacts/material_fonts');
    if (dir.existsSync()) return dir;
  }
  return null;
}

/// Finds [name] in [dir] ignoring case. Throws if there is no such file.
File resolveFontFile(Directory dir, String name) {
  final wanted = name.toLowerCase();
  for (final entity in dir.listSync()) {
    if (entity is! File) continue;
    final base = entity.uri.pathSegments.last;
    if (base.toLowerCase() == wanted) return entity;
  }
  throw StateError('Font file $name not found in ${dir.path}');
}

/// Registers Roboto and the Material icon font from the SDK cache.
///
/// Throws if the cache or any listed file is missing: a silent fallback
/// renders boxes that look like a rendering bug rather than a missing font.
/// Call it once from `setUpAll`, outside any fake-async zone.
Future<void> loadSdkFonts({Directory? fontsDir}) async {
  final dir = fontsDir ?? findMaterialFontsDir();
  if (dir == null) {
    throw StateError('Flutter SDK material_fonts directory not found.');
  }
  for (final MapEntry(key: family, value: names) in sdkFonts.entries) {
    final loader = FontLoader(family);
    for (final name in names) {
      final bytes = resolveFontFile(dir, name).readAsBytesSync();
      // Synchronous read wrapped in a completed Future: testWidgets runs in
      // a fake-async zone where real async I/O never settles.
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }
}
