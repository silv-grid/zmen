// ELE-85 QA: cleartext to local emulator hosts is allowed in debug builds only.
// Plain file reads, paths relative to apps/mobile (the test runner's cwd).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _src = 'android/app/src';
const _hosts = {'10.0.2.2', 'localhost', '127.0.0.1'};

String _read(String path) => File(path).readAsStringSync();

/// Manifest text with XML comments removed.
String _manifest(String flavor) =>
    _read('$_src/$flavor/AndroidManifest.xml')
        .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

String _config() => _read('$_src/debug/res/xml/network_security_config.xml')
    .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

void main() {
  group('ELE-85 debug network security config', () {
    test('debug manifest references the config', () {
      expect(
        _manifest('debug'),
        contains('android:networkSecurityConfig="@xml/network_security_config"'),
      );
    });

    test('domain set is exactly the three emulator hosts', () {
      final domains = RegExp(r'<domain\b[^>]*>\s*([^<\s]+)\s*</domain>')
          .allMatches(_config())
          .map((m) => m.group(1)!)
          .toList();
      expect(domains.toSet(), _hosts);
      expect(domains.length, _hosts.length, reason: 'no duplicates');
    });

    test('only one domain-config, and it permits cleartext', () {
      final cfg = _config();
      final dc = RegExp(r'<domain-config\b([^>]*)>').allMatches(cfg).toList();
      expect(dc.length, 1);
      expect(dc.single.group(1), contains('cleartextTrafficPermitted="true"'));
    });

    test('base-config forbids cleartext', () {
      final base =
          RegExp(r'<base-config\b([^>]*)>').firstMatch(_config());
      expect(base, isNotNull);
      expect(base!.group(1), contains('cleartextTrafficPermitted="false"'));
      expect(base.group(1), isNot(contains('cleartextTrafficPermitted="true"')));
    });

    test('no domain includes subdomains', () {
      final cfg = _config();
      expect(cfg, isNot(contains('includeSubdomains="true"')));
      for (final m in RegExp(r'<domain(?=\s)([^>]*)>').allMatches(cfg)) {
        expect(m.group(1), contains('includeSubdomains="false"'));
      }
    });
  });

  group('ELE-85 main and profile stay clean', () {
    for (final flavor in ['main', 'profile']) {
      test('$flavor manifest has no cleartext or network config attribute', () {
        final m = _manifest(flavor);
        expect(m, isNot(contains('networkSecurityConfig')));
        expect(m, isNot(contains('usesCleartextTraffic')));
      });

      test('no network_security_config.xml under src/$flavor', () {
        final dir = Directory('$_src/$flavor');
        final found = dir
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('network_security_config.xml'));
        expect(found, isEmpty);
      });
    }

    test('network_security_config.xml exists only under src/debug', () {
      final found = Directory(_src)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('network_security_config.xml'))
          .map((f) => f.path)
          .toList();
      expect(found.length, 1);
      expect(found.single, startsWith('$_src/debug/'));
    });

    test('usesCleartextTraffic appears nowhere under android/app/src', () {
      final hits = Directory(_src)
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => latin1.decode(f.readAsBytesSync()).contains('usesCleartextTraffic'))
          .map((f) => f.path)
          .toList();
      expect(hits, isEmpty);
    });
  });
}
