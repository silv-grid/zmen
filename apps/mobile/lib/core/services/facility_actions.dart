import 'package:flutter/material.dart';

import '../../features/doctor/domain/facility.dart';
import 'app_services.dart';

/// Opens [uri] with another app. True when something handled it.
typedef UriLauncher = Future<bool> Function(Uri uri);

/// `tel:` URI for [phone]: digits and a leading or inner `+` only. Null when
/// nothing dialable is left, in which case nothing should launch.
Uri? telUri(String? phone) {
  final number = phone?.replaceAll(RegExp(r'[^\d+]'), '');
  if (number == null || number.isEmpty) return null;
  return Uri(scheme: 'tel', path: number);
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
