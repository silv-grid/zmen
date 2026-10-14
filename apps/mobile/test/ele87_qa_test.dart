import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:zmen_mobile/data/services/location_fix_resolver.dart';

/// Scripted step: a fix, null (last-known only) or an error to throw.
typedef _Step = Object?;

/// Step that never completes.
class _Hang {
  const _Hang();
}

const _tiny = Duration(milliseconds: 50);

class _Harness {
  _Harness({List<_Step> current = const [], List<_Step> lastKnown = const []})
    : _current = [...current],
      _lastKnown = [...lastKnown];

  final List<_Step> _current;
  final List<_Step> _lastKnown;
  final calls = <String>[];

  LocationFixResolver get resolver => LocationFixResolver(
    currentTimeout: _tiny,
    lastKnownTimeout: _tiny,
    current: ({required forceLocationManager}) async {
      calls.add('current($forceLocationManager)');
      final step = _current.removeAt(0);
      if (step is _Hang) return Completer<LocationFix>().future;
      if (step is Object && step is! LocationFix) throw step;
      return step as LocationFix;
    },
    lastKnown: ({required forceLocationManager}) async {
      calls.add('lastKnown($forceLocationManager)');
      final step = _lastKnown.removeAt(0);
      if (step is _Hang) return Completer<LocationFix?>().future;
      if (step is Object && step is! LocationFix) throw step;
      return step as LocationFix?;
    },
  );
}

void main() {
  const manila = (lat: 14.5995, lon: 120.9842);
  const other = (lat: 1.5, lon: -2.5);

  test('total failure calls current/lastKnown in the documented order',
      () async {
    final h = _Harness(
      current: [StateError('a'), StateError('b')],
      lastKnown: [null, null],
    );
    await expectLater(h.resolver.resolve(), throwsA(isA<StateError>()));
    expect(h.calls, [
      'current(false)',
      'lastKnown(false)',
      'current(true)',
      'lastKnown(true)',
    ]);
  });

  test('first error is rethrown even when later errors differ', () async {
    final h = _Harness(
      current: [ArgumentError('first'), TimeoutException('second')],
      lastKnown: [null, null],
    );
    await expectLater(
      h.resolver.resolve(),
      throwsA(isA<ArgumentError>().having((e) => e.message, 'm', 'first')),
    );
  });

  test('first error keeps its original stack trace', () async {
    final h = _Harness(
      current: [StateError('x'), StateError('y')],
      lastKnown: [null, null],
    );
    try {
      await h.resolver.resolve();
      fail('should throw');
    } on StateError catch (e, s) {
      expect(e.message, 'x');
      expect(s.toString(), isNotEmpty);
    }
  });

  test('last-known hit on step 2 makes no LocationManager calls', () async {
    final h = _Harness(current: [StateError('a')], lastKnown: [manila]);
    expect(await h.resolver.resolve(), manila);
    expect(h.calls, ['current(false)', 'lastKnown(false)']);
  });

  test('permission denied on the LocationManager retry is rethrown at once',
      () async {
    final h = _Harness(
      current: [StateError('a'), PermissionDeniedException('no')],
      lastKnown: [null],
    );
    await expectLater(
      h.resolver.resolve(),
      throwsA(isA<PermissionDeniedException>()),
    );
    expect(h.calls, ['current(false)', 'lastKnown(false)', 'current(true)']);
  });

  test('service disabled on the first attempt is rethrown at once', () async {
    final h = _Harness(current: [const LocationServiceDisabledException()]);
    await expectLater(
      h.resolver.resolve(),
      throwsA(isA<LocationServiceDisabledException>()),
    );
    expect(h.calls, ['current(false)']);
  });

  test('null last-known then LocationManager current returns that fix',
      () async {
    final h = _Harness(
      current: [StateError('a'), other],
      lastKnown: [null],
    );
    expect(await h.resolver.resolve(), other);
    expect(h.calls, ['current(false)', 'lastKnown(false)', 'current(true)']);
  });

  test('a fix from the first current is returned unchanged', () async {
    final h = _Harness(current: [manila]);
    final fix = await h.resolver.resolve();
    expect(fix.lat, 14.5995);
    expect(fix.lon, 120.9842);
    expect(h.calls, ['current(false)']);
  });

  test('a throwing last-known counts as no fix', () async {
    final h = _Harness(
      current: [StateError('a'), other],
      lastKnown: [StateError('cache boom')],
    );
    expect(await h.resolver.resolve(), other);
    expect(h.calls, ['current(false)', 'lastKnown(false)', 'current(true)']);
  });

  test('last-known on the LocationManager step is returned last', () async {
    final h = _Harness(
      current: [StateError('a'), StateError('b')],
      lastKnown: [null, manila],
    );
    expect(await h.resolver.resolve(), manila);
    expect(h.calls.last, 'lastKnown(true)');
  });

  group('timeouts', () {
    const guard = Timeout(Duration(seconds: 5));

    test('hanging last-known at step 2 still lets LocationManager succeed',
        () async {
      final h = _Harness(
        current: [StateError('a'), other],
        lastKnown: [const _Hang()],
      );
      expect(await h.resolver.resolve(), other);
      expect(h.calls, ['current(false)', 'lastKnown(false)', 'current(true)']);
    }, timeout: guard);

    test('hanging first current: its TimeoutException is the first error',
        () async {
      final h = _Harness(
        current: [const _Hang(), StateError('later')],
        lastKnown: [null, null],
      );
      await expectLater(
        h.resolver.resolve(),
        throwsA(isA<TimeoutException>()),
      );
      expect(h.calls.length, 4);
    }, timeout: guard);

    test('hanging first current then a fix on retry returns the fix',
        () async {
      final h = _Harness(current: [const _Hang(), manila], lastKnown: [null]);
      expect(await h.resolver.resolve(), manila);
    }, timeout: guard);

    test('everything hangs: TimeoutException in bounded time', () async {
      final h = _Harness(
        current: [const _Hang(), const _Hang()],
        lastKnown: [const _Hang(), const _Hang()],
      );
      await expectLater(
        h.resolver.resolve(),
        throwsA(isA<TimeoutException>()),
      );
    }, timeout: guard);

    test('default durations are 12 s and 3 s', () {
      final r = LocationFixResolver(
        current: ({required forceLocationManager}) async => manila,
        lastKnown: ({required forceLocationManager}) async => null,
      );
      expect(r.currentTimeout, const Duration(seconds: 12));
      expect(r.lastKnownTimeout, const Duration(seconds: 3));
    });
  });
}
