import 'package:flutter/material.dart';

import '../../../core/theme/theme.dart';
import '../../../core/widgets/widgets.dart';
import 'ph_test_page.dart';

/// Matches `ui/test/Reminders.png`: the pre-test protocol, four reminder cards,
/// a confirmation checkbox that unlocks "I'm Ready to Start", and the
/// not-a-diagnosis footer.
class StartTestPage extends StatefulWidget {
  const StartTestPage({super.key});

  @override
  State<StartTestPage> createState() => _StartTestPageState();
}

class _StartTestPageState extends State<StartTestPage> {
  bool _confirmed = false;

  static const _reminders = [
    _Reminder(
      icon: Icons.calendar_today_outlined,
      title: 'Abstinence Window',
      body:
          'Refrain from ejaculation for 2 to 5 days prior to sample '
          'collection for clinically representative concentration.',
      tag: 'Critical',
      tone: ChipTone.critical,
    ),
    _Reminder(
      icon: Icons.science_outlined,
      title: 'Clean Collection',
      body:
          'Collect the entire sample directly into the sterile specimen '
          'container provided in your kit.',
      tag: 'Step 1',
    ),
    _Reminder(
      icon: Icons.hourglass_bottom_outlined,
      title: 'Liquefaction Time',
      body:
          'Allow sample to liquefy at room temperature for 15-30 minutes '
          'before initiating strip immersion.',
      tag: '15-30m',
    ),
    _Reminder(
      icon: Icons.light_mode_outlined,
      title: 'Lighting & Environment',
      body:
          'Prepare a flat surface with neutral white lighting to ensure '
          'accurate computer-vision strip reading.',
      tag: 'Optical',
    ),
  ];

  void _begin() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PhTestPage()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const AppTopBar(
        title: 'Test',
        leading: TopBarLeading.backChevron,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            _gutter,
            AppSpacing.xs,
            _gutter,
            AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppChip.tag(
                label: 'PRE-TEST PROTOCOL',
                tone: ChipTone.primary,
                icon: Icons.checklist_rtl,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text('Before You Begin', style: AppTypography.heading),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Ensure accurate screening by reviewing these standard '
                'pre-test preparation steps.',
                style: AppTypography.body.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              for (final reminder in _reminders) ...[
                _ReminderCard(reminder: reminder),
                const SizedBox(height: _cardGap),
              ],
              const SizedBox(height: AppSpacing.xs),
              _ConfirmRow(
                value: _confirmed,
                onChanged: (v) => setState(() => _confirmed = v),
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: "I'm Ready to Start",
                icon: Icons.arrow_forward,
                iconTrailing: true,
                onPressed: _confirmed ? _begin : null,
              ),
              const SizedBox(height: AppSpacing.md),
              const _Disclaimer(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Reminder {
  const _Reminder({
    required this.icon,
    required this.title,
    required this.body,
    required this.tag,
    this.tone = ChipTone.neutral,
  });

  final IconData icon;
  final String title;
  final String body;
  final String tag;
  final ChipTone tone;
}

// The PNG's side margin and card gap, measured at 393 wide.
const _gutter = 26.0;
const _cardGap = 13.0;

// The PNG's cards are almost flat.
final _flatShadow = <BoxShadow>[
  BoxShadow(
    color: const Color(0xFF111C2D).withValues(alpha: 0.03),
    offset: const Offset(0, 2),
    blurRadius: 10,
  ),
];

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({required this.reminder});

  final _Reminder reminder;

  @override
  Widget build(BuildContext context) {
    // With large text there is no room for the chip beside the title, and the
    // title would break mid-word, so the chip moves above it.
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.15;
    final title = Text(
      reminder.title,
      style: AppTypography.subheading.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    );
    return AppCard(
      shadows: _flatShadow,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconCircle(icon: reminder.icon),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (stacked) ...[
                  AppChip.tag(label: reminder.tag, tone: reminder.tone),
                  const SizedBox(height: AppSpacing.xxs),
                  title,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: title),
                      const SizedBox(width: AppSpacing.xs),
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xxs),
                        child: AppChip.tag(
                          label: reminder.tag,
                          tone: reminder.tone,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 2),
                Text(
                  reminder.body,
                  style: AppTypography.body.copyWith(
                    fontSize: 13,
                    height: 1.45,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfirmRow extends StatelessWidget {
  const _ConfirmRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        onTap: () => onChanged(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              // The design's box is a filled lavender circle about 24 dp wide;
              // Material's is 18, hence the scale.
              Transform.scale(
                scale: 1.3,
                child: Checkbox(
                  value: value,
                  onChanged: (v) => onChanged(v ?? false),
                  side: BorderSide.none,
                  fillColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? AppColors.primary
                        : AppColors.surfaceContainerHighest,
                  ),
                  shape: const CircleBorder(),
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              Expanded(
                child: Text(
                  'I confirm I meet the abstinence period and have my kit '
                  'ready.',
                  style: AppTypography.caption.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.shield_outlined,
          size: 14,
          color: AppColors.onSurfaceVariant,
        ),
        const SizedBox(width: AppSpacing.xxs),
        Flexible(
          child: Text(
            'Screening support only. Not a medical diagnosis.',
            textAlign: TextAlign.center,
            style: AppTypography.caption,
          ),
        ),
      ],
    );
  }
}
