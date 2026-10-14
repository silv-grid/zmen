import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:zmen_mobile/data/services/location_fix_resolver.dart';

typedef _Fix = ({double lat, double lon});

const _fix = (lat: 14.5995, lon: 120.9842);

/// Records the calls in order, e.g. `current:false`, `last:true`.
class _Script {
  final calls = <String>[];
  Object? currentFused;
  Object? currentManager;
  Object? lastFused;
  Object? lastManager;

  Future<_Fix> _run(String name, Object? outcome) async {
    calls.add(name);
    if (outcome is _Fix) return outcome;
    if (outcome is Object) throw outcome;
    throw StateError('unscripted');
  }

  LocationFixResolver get resolver => LocationFixResolver(
    current: ({required bool forceLocationManager}) => _run(
      'current:$forceLocationManager',
      forceLocationManager ? currentManager : currentFused,
    ),
    lastKnown: ({required bool forceLocationManager}) async {
      calls.add('last:$forceLocationManager');
      final outcome = forceLocationManager ? lastManager : lastFused;
      if (outcome is _Fix) return outcome;
      if (outcome is Exception) throw outcome;
      return null;
    },
  );
}

void main() {
  test('returns the current fix without any fallback', () async {
    final s = _Script()..currentFused = _fix;
    expect(await s.resolver.resolve(), _fix);
    expect(s.calls, ['current:false']);
  });

  test('timeout then fused last-known returns the last-known fix', () async {
    final s = _Script()
      ..currentFused = TimeoutException('no fix')
      ..lastFused = _fix;
    expect(await s.resolver.resolve(), _fix);
    expect(s.calls, ['current:false', 'last:false']);
  });

  test('fused path fails entirely, LocationManager current succeeds', () async {
    final s = _Script()
      ..currentFused = TimeoutException('no fix')
      ..currentManager = _fix;
    expect(await s.resolver.resolve(), _fix);
    expect(s.calls, ['current:false', 'last:false', 'current:true']);
  });

  test('LocationManager last-known is the final fallback', () async {
    final s = _Script()
      ..currentFused = TimeoutException('no fix')
      ..currentManager = TimeoutException('no fix 2')
      ..lastManager = _fix;
    expect(await s.resolver.resolve(), _fix);
    expect(s.calls, [
      'current:false',
      'last:false',
      'current:true',
      'last:true',
    ]);
  });

  test('a throwing last-known counts as no fix and falls through', () async {
    final s = _Script()
      ..currentFused = TimeoutException('no fix')
      ..lastFused = Exception('boom')
      ..currentManager = _fix;
    expect(await s.resolver.resolve(), _fix);
  });

  test('everything fails: rethrows the first error', () async {
    final first = TimeoutException('first');
    final s = _Script()
      ..currentFused = first
      ..currentManager = Exception('second');
    await expectLater(s.resolver.resolve(), throwsA(same(first)));
    expect(s.calls.length, 4);
  });

  test('permission denied is rethrown at once', () async {
    final s = _Script()
      ..currentFused = const PermissionDeniedException('no')
      ..lastFused = _fix;
    await expectLater(
      s.resolver.resolve(),
      throwsA(isA<PermissionDeniedException>()),
    );
    expect(s.calls, ['current:false']);
  });

  test('services disabled is rethrown at once', () async {
    final s = _Script()
      ..currentFused = const LocationServiceDisabledException()
      ..lastFused = _fix;
    await expectLater(
      s.resolver.resolve(),
      throwsA(isA<LocationServiceDisabledException>()),
    );
    expect(s.calls, ['current:false']);
  });

  test(
    'a fatal error on the LocationManager retry is rethrown at once',
    () async {
      final s = _Script()
        ..currentFused = TimeoutException('no fix')
        ..currentManager = const PermissionDeniedException('no');
      await expectLater(
        s.resolver.resolve(),
        throwsA(isA<PermissionDeniedException>()),
      );
      expect(s.calls, ['current:false', 'last:false', 'current:true']);
    },
  );

  bounded();
}

LocationFixResolver _hanging({
  required Future<LocationFix> Function(bool force) current,
  required Future<LocationFix?> Function(bool force) lastKnown,
  required List<String> calls,
}) => LocationFixResolver(
  current: ({required bool forceLocationManager}) {
    calls.add('current:$forceLocationManager');
    return current(forceLocationManager);
  },
  lastKnown: ({required bool forceLocationManager}) {
    calls.add('last:$forceLocationManager');
    return lastKnown(forceLocationManager);
  },
  currentTimeout: const Duration(milliseconds: 30),
  lastKnownTimeout: const Duration(milliseconds: 30),
);

void bounded() {
  group('bounded waits', () {
    test('a last-known that never completes is treated as no fix', () async {
      final calls = <String>[];
      final r = _hanging(
        calls: calls,
        current: (force) async =>
            force ? _fix : throw TimeoutException('no fix'),
        lastKnown: (_) => Completer<LocationFix?>().future,
      );
      expect(await r.resolve(), _fix);
      expect(calls, ['current:false', 'last:false', 'current:true']);
    });

    test(
      'a current that never completes is cut off and the chain goes on',
      () async {
        final calls = <String>[];
        final r = _hanging(
          calls: calls,
          current: (force) =>
              force ? Future.value(_fix) : Completer<LocationFix>().future,
          lastKnown: (_) async => null,
        );
        expect(await r.resolve(), _fix);
        expect(calls, ['current:false', 'last:false', 'current:true']);
      },
    );

    test('everything hangs: TimeoutException in bounded time', () async {
      final calls = <String>[];
      final r = _hanging(
        calls: calls,
        current: (_) => Completer<LocationFix>().future,
        lastKnown: (_) => Completer<LocationFix?>().future,
      );
      await expectLater(r.resolve(), throwsA(isA<TimeoutException>()));
      expect(calls.length, 4);
    });
  });
}
