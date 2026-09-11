import 'package:flutter/material.dart';

import 'legal_scaffold.dart';

/// Matches `TermsConditions_Page`.
class TermsPage extends StatelessWidget {
  const TermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const LegalScaffold(
      title: 'Terms and Conditions',
      subtitle: 'Usage and responsibility',
      sections: [
        (
          'Screening support, not diagnosis',
          'ZMEN is a screening support platform and not a substitute for '
              'clinical diagnosis. Always consult licensed professionals for '
              'medical decisions, and seek immediate care for emergency '
              'conditions.',
        ),
        (
          'Accuracy depends on your input',
          'Results are only as good as the images and values you provide. '
              'Poor lighting, an unclear sample, or a mis-entered value will '
              'change the outcome. Follow the in-app guides before testing.',
        ),
        (
          'Model limitations',
          'The classification model is binary and reports no confidence '
              'score. Sperm motility and volume are not measured at all. Do '
              'not read more into a result than it contains.',
        ),
        (
          'Your responsibilities',
          'Keep your account credentials private, use the testing kit as '
              'directed, and do not rely on ZMEN as your only source of '
              'health information.',
        ),
      ],
    );
  }
}
