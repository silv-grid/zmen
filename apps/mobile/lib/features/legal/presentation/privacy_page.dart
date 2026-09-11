import 'package:flutter/material.dart';

import 'legal_scaffold.dart';

/// Matches `Privacy_Page`. The copy describes what this build actually does
/// with data rather than generic boilerplate — Firebase Auth, two Firestore
/// collections, a stateless AI server, and OpenStreetMap for the hospital
/// finder. Keep it in sync with `docs/ARCHITECTURE.md` if that changes.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'Privacy',
      subtitle: 'How we handle your health data',
      sections: [
        (
          'What we collect',
          'Your email and display name through Firebase Authentication, and '
              'the results of any ZMEN test you complete: pH level, sperm '
              'concentration estimate, the viscosity value you enter, and the '
              'resulting classification.',
        ),
        (
          'What we do not collect',
          'Scan photos are never stored. They are sent to the ZMEN AI server, '
              'analysed in memory, and discarded — only the resulting numbers '
              'are saved. Your device location, used by the hospital finder, '
              'is sent to OpenStreetMap to search for nearby facilities and is '
              'never stored by this app.',
        ),
        (
          'Who else is involved',
          'Firebase (Google) holds authentication and your test history. The '
              'ZMEN AI server receives scan images only for the duration of '
              'the analysis. OpenStreetMap receives your coordinates only when '
              'you open the hospital finder.',
        ),
        (
          'Your data, your control',
          'Test records are yours. There is no ad network, no analytics SDK, '
              'and nothing is sold — this is a student project with no '
              'monetisation.',
        ),
        (
          'Medical disclaimer',
          'Screening support only. Not a diagnosis. Results come from models '
              'that have not been clinically validated, and should never '
              'replace consultation with a licensed clinician.',
        ),
      ],
    );
  }
}
