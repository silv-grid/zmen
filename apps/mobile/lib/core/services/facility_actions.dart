import 'package:flutter/material.dart';

import '../../features/doctor/domain/facility.dart';
import 'app_services.dart';

/// Opens [uri] with another app. True when something handled it.
typedef UriLauncher = Future<bool> Function(Uri uri);

/// An extension marker (`ext`, `ext.`, `x`) followed by digits. Not preceded
/// by a letter, so a word that merely contains an `x` is left alone.
final _extension = RegExp(r'(?<![a-z])(ext\.?|x)\s*\d', caseSensitive: false);

/// `tel:` URI for the first dialable number in [phone]. OSM `phone` tags often
/// hold several numbers separated by `;`, `,` or `/`, so only the first
/// segment that still has digits is used. An extension (`ext 12`, `x12`) is
/// dropped, and the number keeps digits plus at most one `+`. The `+` is kept
/// only when it comes before the first digit, so `(+63) 2 8123` and
/// `n/a +63 2 8123` stay international while `63+2` loses it. Null when nothing dialable is left, in which case nothing should
/// launch and the Call button is hidden.
Uri? telUri(String? phone) {
  if (phone == null) return null;
  for (final segment in phone.split(RegExp(r'[;,/]'))) {
    final ext = _extension.firstMatch(segment);
    final main = ext == null ? segment : segment.substring(0, ext.start);
    final digits = main.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) continue;
    final plus = main.substring(0, main.indexOf(RegExp(r'\d'))).contains('+')
        ? '+'
        : '';
    return Uri(scheme: 'tel', path: '$plus$digits');
  }
  return null;
}

/// `geo:0,0?q=<lat>,<lon>(<name>)` (hospitals contract section 6). Built as a
/// string because `Uri(queryParameters:)` would also encode the `,` and the
/// parentheses that the label syntax needs.
///
/// `encodeComponent` leaves `(` and `)` alone, so they are escaped by hand: a
/// bare `)` in a name would close the label early.
Uri geoUri(Facility f) {
  final label = Uri.encodeComponent(
    f.name,
  ).replaceAll('(', '%28').replaceAll(')', '%29');
  return Uri.parse('geo:0,0?q=${f.lat},${f.lon}($label)');
}

Future<void> _launch(BuildContext context, Uri uri, String failure) async {
  final launcher = AppServices.of(context).uriLauncher;
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launcher(uri);
  } on Object {
    opened = false;
  }
  if (opened) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(failure)));
}

/// Dials the facility's phone. Does nothing when it has no usable number.
Future<void> callFacility(BuildContext context, Facility f) async {
  final uri = telUri(f.phone);
  if (uri == null) return;
  await _launch(context, uri, "Couldn't open the phone dialer.");
}

/// Opens the maps app on the facility, labelled with its name.
Future<void> directionsToFacility(BuildContext context, Facility f) =>
    _launch(context, geoUri(f), "Couldn't open maps.");

/// Opens the phone's dialer with no number.
Future<void> openDialer(BuildContext context) =>
    _launch(context, Uri.parse('tel:'), "Couldn't open the phone dialer.");
