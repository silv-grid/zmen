import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';

/// A topic of the Help & Testing Guide.
enum HelpTopic {
  beforeYouBegin,
  testingPh,
  samplePhoto,
  viscosity,
  results,
  photoTips,
  findingCare,
}

/// The Help & Testing Guide (ELE-138, user decision): text topics that expand
/// in place, instead of the placeholder video tutorials.
///
/// Every step repeats what the app already says elsewhere (the pre-test
/// protocol, the phase pages and their guides, the report, `SCORING.md`):
/// no new medical advice belongs here.
class HelpPage extends StatefulWidget {
  const HelpPage({super.key, this.initialTopic});

  /// Expanded and scrolled into view on open (the phase guides link here).
  final HelpTopic? initialTopic;

  static const title = 'Help & Testing Guide';

  static const topics = <HelpTopic, (IconData, String, List<String>)>{
    HelpTopic.beforeYouBegin: (
      Icons.calendar_today_outlined,
      'Before you begin',
      [
        'Refrain from ejaculation for 2 to 5 days before collecting the '
            'sample.',
        'Collect the entire sample directly into the sterile specimen '
            'container provided in your kit.',
        'Let the sample liquefy at room temperature for 15-30 minutes before '
            'dipping the strip.',
        'Prepare a flat surface with neutral white lighting.',
        'Confirm that you meet the abstinence period and have your kit ready, '
            'then start the test.',
      ],
    ),
    HelpTopic.testingPh: (
      Icons.science_outlined,
      'Testing pH',
      [
        'Dip the pH strip into the specimen for 1 second and tap off excess '
            'liquid.',
        'Lay the calibration card flat in bright, even light.',
        'Place the wet strip inside the scan area on the card.',
        'Keep the whole card and strip inside the frame, with no glare or '
            'shadow, and tap Capture.',
        'Tap Continue to read the pH. If it cannot be read, retake the photo '
            'with even lighting and the full strip visible.',
      ],
    ),
    HelpTopic.samplePhoto: (
      Icons.photo_camera_outlined,
      'The semen sample photo',
      [
        'Attach the USB Digital Microscope included with your ZMEN Kit.',
        'Tap Capture to take the photo, or Gallery to choose one.',
        'Tap Continue to estimate the sperm concentration. If no estimate '
            'comes back, retake the photo.',
      ],
    ),
    HelpTopic.viscosity: (
      Icons.opacity_outlined,
      'Viscosity',
      [
        'This step is optional, but completing it gives a more accurate '
            'result.',
        'Set the viscosity on the 0-100 slider.',
        'Tap Finish Test, or Skip This Step to leave viscosity out.',
      ],
    ),
    HelpTopic.results: (
      Icons.assignment_outlined,
      'Reading your results',
      [
        'Your report shows one of three results: Normal Screening Result, '
            'BPH Flagged, or Result could not be classified.',
        'BPH Flagged is not a diagnosis. Consider discussing it with a '
            'doctor.',
        'If the result could not be classified, consider repeating the test, '
            'and talk to a doctor if you are concerned.',
        'Each metric is compared with the WHO 2021 reference on its own: pH '
            '7.2 or higher, sperm concentration 16 million per mL or higher.',
        'Viscosity is shown on a 0-100 scale, or as Not recorded if you '
            'skipped it.',
        'Your results are saved to History.',
      ],
    ),
    HelpTopic.photoTips: (
      Icons.light_mode_outlined,
      'Tips for clear photos',
      [
        'Use bright, even, neutral white light on a flat surface.',
        'Keep the whole card and strip inside the frame, with no glare or '
            'shadow.',
        'If camera access is off, allow it in your device settings, or tap '
            'Gallery to choose a photo.',
      ],
    ),
    HelpTopic.findingCare: (
      Icons.local_hospital_outlined,
      'Finding a hospital or doctor',
      [
        'Open the Care tab to see hospitals and clinics near you on a map.',
        'Search by facility name, or use the filters: All Nearby, Urology, '
            'General Hospital and Fertility.',
        'Tap Call or Directions on a facility.',
        'On a report, Find Nearby Urologists & Clinics opens the same list.',
        'Always consult a certified urologist or fertility specialist for '
            'clinical interpretation.',
      ],
    ),
  };

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  final _initialKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    if (widget.initialTopic != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _initialKey.currentContext;
        if (target == null || !target.mounted) return;
        final tile = target.findRenderObject() as RenderBox?;
        final viewport =
            Scrollable.of(target).context.findRenderObject() as RenderBox?;
        if (tile == null || viewport == null) return;
        // Only scroll when the topic starts in the lower half: a topic near
        // the top is already in view, and the intro stays readable.
        final top = tile.localToGlobal(Offset.zero, ancestor: viewport).dy;
        if (top > viewport.size.height / 2) {
          Scrollable.ensureVisible(target, alignment: 0.05);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final entries = HelpPage.topics.entries.toList();

    return Scaffold(
      appBar: const AppTopBar(title: HelpPage.title),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageGutter,
            AppSpacing.md,
            AppSpacing.pageGutter,
            AppSpacing.xxl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How to prepare, take each test and read your report. Tap a '
                'topic to open it.',
                style: AppTypography.body.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: AppSpacing.md,
                          endIndent: AppSpacing.md,
                          color: scheme.surfaceContainer,
                        ),
                      _TopicTile(
                        key: entries[i].key == widget.initialTopic
                            ? _initialKey
                            : null,
                        topic: entries[i].key,
                        icon: entries[i].value.$1,
                        title: entries[i].value.$2,
                        steps: entries[i].value.$3,
                        initiallyExpanded:
                            entries[i].key == widget.initialTopic,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.cardGap),
              const InfoNote(
                icon: Icons.shield_outlined,
                iconColor: AppColors.primary,
                text:
                    'Screening support only, not a diagnosis. Please talk to '
                    'a doctor about your results.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({
    super.key,
    required this.topic,
    required this.icon,
    required this.title,
    required this.steps,
    required this.initiallyExpanded,
  });

  final HelpTopic topic;
  final IconData icon;
  final String title;
  final List<String> steps;
  final bool initiallyExpanded;

  static const _iconSize = 40.0;

  /// Room for the title: the card width less the tile padding, the chevron
  /// (24) and ListTile's 16 px gaps, and the icon when shown.
  static double _titleRoom(double width, {required bool withIcon}) =>
      width -
      2 * AppSpacing.md -
      24 -
      AppSpacing.md -
      (withIcon ? _iconSize + AppSpacing.md : 0);

  /// Whether every word of every topic title fits on a line of [room], so
  /// all topics show or drop their icon together.
  static bool _wordsFit(BuildContext context, double room) {
    final scaler = MediaQuery.textScalerOf(context);
    final words = HelpPage.topics.values.expand((t) => t.$2.split(' '));
    return words.every((word) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: AppTypography.titleSmall),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final fits = painter.width <= room;
      painter.dispose();
      return fits;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => _tile(
        context,
        // The icon goes before any word would break (Viscosity at 320 x2.0).
        showIcon: _wordsFit(
          context,
          _titleRoom(constraints.maxWidth, withIcon: true),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, {required bool showIcon}) {
    // Its own Material, so the ink shows on the white card.
    return Material(
      type: MaterialType.transparency,
      child: Theme(
        // No ExpansionTile borders; the card's dividers separate the topics.
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: PageStorageKey(topic),
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xxs,
          ),
          childrenPadding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.md,
          ),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          iconColor: AppColors.primary,
          collapsedIconColor: AppColors.onSurfaceVariant,
          leading: showIcon
              ? IconCircle(
                  icon: icon,
                  tone: IconCircleTone.tonal,
                  size: _iconSize,
                )
              : null,
          title: Text(title, style: AppTypography.titleSmall),
          children: [
            for (var i = 0; i < steps.length; i++)
              // The number is inline rather than in a column of its own, so
              // the step keeps the full width: at 320 x2.0 a hanging column
              // would split long words such as "concentration".
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${i + 1}.  ',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      TextSpan(text: steps[i]),
                    ],
                  ),
                  style: AppTypography.body,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// An inline link from a phase guide to its Help & Testing Guide topic
/// (ELE-138: replaces "Watch the … tutorial here" with no video behind it).
class HelpTopicLink extends StatelessWidget {
  const HelpTopicLink({super.key, required this.topic, required this.label});

  final HelpTopic topic;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => HelpPage(initialTopic: topic),
          ),
        ),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          textStyle: AppTypography.body.copyWith(fontWeight: FontWeight.w600),
          alignment: Alignment.centerLeft,
        ),
        icon: const Icon(Icons.menu_book_outlined, size: 20),
        label: Text(label),
      ),
    );
  }
}
