import 'package:flutter/material.dart';

import 'core/router/auth_gate.dart';
import 'core/services/app_services.dart';
import 'core/services/facility_actions.dart';
import 'core/services/session_address_lookup.dart';
import 'core/theme/theme.dart';
import 'core/widgets/phone_frame.dart';
import 'data/repositories/auth_repository.dart';
import 'data/repositories/pro_assessment_repository.dart';
import 'data/services/firebase_status.dart';
import 'features/doctor/domain/facility_repository.dart';
import 'features/doctor/domain/location_service.dart';
import 'features/profile/domain/address_lookup.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never blocks launch: an unconfigured or unreachable Firebase leaves the
  // app running in a clearly-labelled offline state instead of crashing.
  await FirebaseStatus.ensureInitialised();
  runApp(const ZmenApp());
}

/// The composition root: builds the real services once and shares them with
/// every route through [AppServices].
class ZmenApp extends StatefulWidget {
  const ZmenApp({super.key});

  @override
  State<ZmenApp> createState() => _ZmenAppState();
}

class _ZmenAppState extends State<ZmenApp> {
  final FacilityRepository _facilityRepository =
      AppServices.createRealFacilityRepository();
  final LocationService _locationService =
      AppServices.createRealLocationService();
  final UriLauncher _uriLauncher = AppServices.createRealUriLauncher();
  final ProAssessmentRepository _assessmentRepository =
      AppServices.createRealAssessmentRepository();
  final AddressLookup _addressLookup = SessionAddressLookup(
    AppServices.createRealAddressLookup(),
    sessionKey: () => AuthRepository().currentUser?.uid,
  );

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ZMEN',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // Wraps every route, including pushed pages and dialogs.
      builder: (context, child) => AppServices(
        facilityRepository: _facilityRepository,
        locationService: _locationService,
        uriLauncher: _uriLauncher,
        assessmentRepository: _assessmentRepository,
        addressLookup: _addressLookup,
        child: PhoneFrame(child: child ?? const SizedBox.shrink()),
      ),
      home: const AuthGate(),
    );
  }
}
