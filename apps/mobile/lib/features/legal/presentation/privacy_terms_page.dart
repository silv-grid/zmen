import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// Matches `ui/others/Privacy and Terms.png`: a highlights card, five numbered
/// sections and a Return button. Replaces the separate Privacy and Terms pages.
///
/// The PNG's copy is not the source of truth (`docs/DESIGN.md` D9). Every
/// sentence here describes what this build does: scan photos go to the AI
/// server and are not saved (`ai_client.dart`, `zmen_pro.py`), only derived
/// numbers reach Firestore (`pro_assessment_repository.dart`), and the
/// location goes to Overpass (`overpass_facility_repository.dart`). Keep it in
/// sync with those files, and do not add a claim the code cannot back.
class PrivacyTermsPage extends StatelessWidget {
  const PrivacyTermsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageGutter,
                  AppSpacing.xs,
                  AppSpacing.pageGutter,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const PageBackButton(),
                        const SizedBox(width: AppSpacing.xs),
                        Text('Privacy And Terms', style: AppTypography.body),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    const AppChip.tag(label: 'LEGAL', tone: ChipTone.primary),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Privacy Policy & Terms of Service',
                      style: AppTypography.headingMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        const Icon(
                          Icons.schedule,
                          size: 14,
                          color: AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Text(
                          'Last updated: October 2026',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const _Highlights(),
                    const SizedBox(height: AppSpacing.md),
                    const _Section(
                      number: 1,
                      icon: Icons.gavel_outlined,
                      title: 'Scope and Medical Disclaimer',
                      body:
                          'ZMEN is a screening support tool. It is not a '
                          'diagnosis. Results come from a pH strip photo, a '
                          'microscope photo used to estimate concentration, '
                          'and a viscosity value you enter. They cannot '
                          'replace a clinician.',
                      bullets: [
                        'Each value is marked Normal or Abnormal against '
                            'WHO 2021 reference ranges (concentration at '
                            'least 16 million/mL, pH at least 7.2).',
                        'The classification is binary and gives no '
                            'confidence score. Motility and volume are not '
                            'measured.',
                      ],
                      callout:
                          'If a result is outside the normal range, talk to a '
                          'doctor. Seek emergency care for urgent symptoms.',
                    ),
                    const _Section(
                      number: 2,
                      icon: Icons.lock_outline,
                      title: 'Data We Collect',
                      body:
                          'Your email and display name are held by Firebase '
                          '(Google), in Authentication and in your user '
                          'record.',
                      tiles: [
                        (
                          Icons.analytics_outlined,
                          'Results',
                          'pH level, sperm concentration, viscosity value, '
                              'classification, the list of out-of-range '
                              'values, and a timestamp. Stored under your '
                              'account in Firestore.',
                        ),
                        (
                          Icons.hub_outlined,
                          'Services involved',
                          'Firebase, the ZMEN AI server, and OpenStreetMap '
                              '(see Section 4).',
                        ),
                      ],
                      footnote:
                          'The app includes no advertising or analytics SDK.',
                    ),
                    const _Section(
                      number: 3,
                      icon: Icons.science_outlined,
                      title: 'Using the Test Responsibly',
                      body:
                          'Results depend on your photos and values. Poor '
                          'lighting, an unclear sample or a mistyped value '
                          'will change the outcome. Follow the in-app guides '
                          'before testing.',
                      checks: [
                        'Refrain from ejaculation for 2 to 5 days before '
                            'collecting a sample.',
                        'Collect the sample in the sterile container from '
                            'your kit.',
                        'Keep your account credentials private.',
                        'Do not rely on ZMEN as your only source of health '
                            'information.',
                      ],
                    ),
                    const _Section(
                      number: 4,
                      icon: Icons.location_on_outlined,
                      title: 'Location and Nearby Facilities',
                      body:
                          'When you open the hospital finder, the app asks '
                          'Android for your location, with your permission. '
                          'It sends your location to OpenStreetMap\'s '
                          'Overpass service to find hospitals and clinics '
                          'nearby. The request carries your location rounded '
                          'to about 100 m.',
                      bullets: [
                        'Map tiles are loaded from OpenStreetMap\'s tile '
                            'servers. Like any website, those servers '
                            'receive your IP address and the map area you '
                            'view.',
                        'If your address is empty when you edit your '
                            'profile and location is already allowed, the '
                            'app may send your location, rounded to about '
                            '10 m, to OpenStreetMap\'s Nominatim service to '
                            'fill in your address. The address is only saved '
                            'if you tap Save.',
                        'ZMEN does not store your location or the facility '
                            'results.',
                      ],
                    ),
                    const _Section(
                      number: 5,
                      icon: Icons.folder_outlined,
                      title: 'Your Data',
                      body:
                          'Your results are saved to your account and shown '
                          'in History. You can log out from Settings. The '
                          'app currently has no option to delete your '
                          'account or your saved results.',
                    ),
                    const SizedBox(height: AppSpacing.md),
                    const _Footer(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageGutter,
                AppSpacing.xs,
                AppSpacing.pageGutter,
                AppSpacing.md,
              ),
              child: PrimaryButton(
                label: 'Return',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Highlights extends StatelessWidget {
  const _Highlights();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          boxShadow: AppShadows.card,
          border: Border(top: BorderSide(color: scheme.primary, width: 4)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconCircle(
                    icon: Icons.verified_user,
                    tone: IconCircleTone.primary,
                    size: 40,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Key Privacy Highlights',
                          style: AppTypography.body.copyWith(
                            fontFamily: AppTypography.headingFamily,
                            fontWeight: FontWeight.w600,
                            fontSize: 17,
                          ),
                        ),
                        Text(
                          'Our core commitment',
                          style: AppTypography.caption,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const _Tile(
                icon: Icons.no_photography_outlined,
                title: 'Scan photos are analyzed, not stored',
                body:
                    'Photos of your pH strip and sample are sent to the ZMEN '
                    'AI server for analysis. The server reads each photo in '
                    'memory and returns numbers. This app and the ZMEN server '
                    'code do not save them. Your phone\'s own gallery may '
                    'still keep the original.',
              ),
              const SizedBox(height: AppSpacing.xs),
              const _Tile(
                icon: Icons.analytics_outlined,
                title: 'Only numbers are saved',
                body:
                    'Your account stores the results: pH level, sperm '
                    'concentration, the viscosity value you entered, the '
                    'classification, and which values were outside range.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tinted sub-block: icon, small bold title, caption-sized body.
class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppSpacing.radiusInner),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 16, color: scheme.primary),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      title,
                      style: AppTypography.button.copyWith(
                        color: scheme.primary,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                body,
                style: AppTypography.caption.copyWith(
                  color: AppColors.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Typed record for a sub-block: icon, title, body.
typedef _TileSpec = (IconData, String, String);

class _Section extends StatelessWidget {
  const _Section({
    required this.number,
    required this.icon,
    required this.title,
    required this.body,
    this.bullets = const [],
    this.checks = const [],
    this.tiles = const [],
    this.callout,
    this.footnote,
  });

  final int number;
  final IconData icon;
  final String title;
  final String body;
  final List<String> bullets;
  final List<String> checks;
  final List<_TileSpec> tiles;
  final String? callout;
  final String? footnote;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bodyStyle = AppTypography.body.copyWith(fontSize: 14);
    final smallStyle = AppTypography.caption.copyWith(
      color: AppColors.onSurface,
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 16, color: scheme.primary),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'SECTION $number',
                  style: AppTypography.overline.copyWith(color: scheme.primary),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text('$number. $title', style: AppTypography.titleSmall),
            const SizedBox(height: AppSpacing.xs),
            Text(body, style: bodyStyle),
            if (tiles.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              for (final (tileIcon, tileTitle, tileBody) in tiles) ...[
                _Tile(icon: tileIcon, title: tileTitle, body: tileBody),
                const SizedBox(height: AppSpacing.xs),
              ],
            ],
            for (final text in bullets) ...[
              const SizedBox(height: AppSpacing.xs),
              _Bullet(
                icon: Icons.circle,
                size: 6,
                text: text,
                style: smallStyle,
              ),
            ],
            for (final text in checks) ...[
              const SizedBox(height: AppSpacing.xs),
              _Bullet(
                icon: Icons.check_circle_outline,
                size: 16,
                text: text,
                style: smallStyle,
              ),
            ],
            if (callout != null) ...[
              const SizedBox(height: AppSpacing.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    child: Text(
                      callout!,
                      style: smallStyle.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
            if (footnote != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(footnote!, style: smallStyle),
            ],
          ],
        ),
      ),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet({
    required this.icon,
    required this.size,
    required this.text,
    required this.style,
  });

  final IconData icon;
  final double size;
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: SizedBox(
            width: 16,
            child: Icon(icon, size: size, color: primary),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: style)),
      ],
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          const IconCircle(
            icon: Icons.health_and_safety_outlined,
            tone: IconCircleTone.soft,
            size: 48,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'ZMEN is a student project. Screening support only, not a '
            'diagnosis.',
            textAlign: TextAlign.center,
            style: AppTypography.caption,
          ),
        ],
      ),
    );
  }
}
