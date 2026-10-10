import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Bottom navigation: Home, History, [Test FAB], Care, Settings.
///
/// Presentation only. [onTabSelected] receives 0..3 for the four tabs (the
/// FAB is not a tab) and [onTestPressed] fires for the FAB. Routing is the
/// caller's job.
class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    required this.onTestPressed,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onTestPressed;

  static const barHeight = 64.0;
  static const fabSize = 56.0;

  /// How far the FAB rises above the bar.
  static const fabRise = 20.0;

  static const _items = [
    (icon: Icons.home_outlined, active: Icons.home, label: 'Home'),
    (icon: Icons.history_outlined, active: Icons.history, label: 'History'),
    (
      icon: Icons.medical_services_outlined,
      active: Icons.medical_services,
      label: 'Care',
    ),
    (icon: Icons.settings_outlined, active: Icons.settings, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget tab(int i) => Expanded(
      child: _NavItem(
        icon: _items[i].icon,
        activeIcon: _items[i].active,
        label: _items[i].label,
        selected: i == currentIndex,
        onTap: () => onTabSelected(i),
      ),
    );

    // The FAB sits inside this widget's own bounds (a transparent strip above
    // the bar) so its raised part still receives taps.
    return SizedBox(
      height: barHeight + fabRise + bottomInset,
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: DecoratedBox(
              key: const ValueKey('bottom-nav-bar'),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                border: Border(
                  top: BorderSide(
                    color: scheme.surfaceContainerHighest,
                    width: 0.5,
                  ),
                ),
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottomInset),
                child: SizedBox(
                  height: barHeight,
                  child: Row(
                    children: [
                      tab(0),
                      tab(1),
                      const SizedBox(width: fabSize + AppSpacing.md),
                      tab(2),
                      tab(3),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: _TestFab(onPressed: onTestPressed),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? Theme.of(context).colorScheme.primary
        : context.zmen.navInactive;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(selected ? activeIcon : icon, size: 24, color: color),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontFamily: AppTypography.bodyFamily,
                fontSize: 11,
                height: 1.2,
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TestFab extends StatelessWidget {
  const _TestFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fill = context.zmen.primaryAction;

    return Semantics(
      button: true,
      label: 'Start a test',
      onTap: onPressed,
      excludeSemantics: true,
      child: DecoratedBox(
        key: const ValueKey('bottom-nav-fab'),
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: fill.withValues(alpha: 0.30),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: const SizedBox.square(
              dimension: BottomNav.fabSize,
              child: Icon(
                Icons.science_outlined,
                size: 26,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
