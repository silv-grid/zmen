import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Colour tokens from `docs/DESIGN.md` §1.1 that have no Material 3 role.
/// Read them with `context.zmen`.
@immutable
class ZmenColors extends ThemeExtension<ZmenColors> {
  const ZmenColors({
    required this.primaryAction,
    required this.primarySoft,
    required this.navInactive,
    required this.errorSoft,
    required this.tertiaryContainerSoft,
    required this.chartPh,
    required this.chartOutlier,
    required this.statusOk,
    required this.statusOkContainer,
    required this.online,
    required this.calendarPast,
  });

  static const light = ZmenColors(
    primaryAction: AppColors.primaryAction,
    primarySoft: AppColors.primarySoft,
    navInactive: AppColors.navInactive,
    errorSoft: AppColors.errorSoft,
    tertiaryContainerSoft: AppColors.tertiaryContainerSoft,
    chartPh: AppColors.chartPh,
    chartOutlier: AppColors.chartOutlier,
    statusOk: AppColors.statusOk,
    statusOkContainer: AppColors.statusOkContainer,
    online: AppColors.online,
    calendarPast: AppColors.calendarPast,
  );

  /// Test FAB, Capture, Call Telehealth, Today circle, Test Now card.
  final Color primaryAction;

  /// Call / Verified Patient icon background.
  final Color primarySoft;

  /// Inactive bottom-nav icon and label.
  final Color navInactive;

  /// Log Out button background.
  final Color errorSoft;

  /// Call a Doctor icon background (est.).
  final Color tertiaryContainerSoft;

  /// pH trend line and dot.
  final Color chartPh;

  /// Out-of-range chart point.
  final Color chartOutlier;

  /// Home "Normal" / "Optimal" chip text and icon.
  final Color statusOk;

  /// Home "Normal" / "Optimal" chip fill.
  final Color statusOkContainer;

  /// Avatar presence dot.
  final Color online;

  /// Home calendar circle for a past test day.
  final Color calendarPast;

  @override
  ZmenColors copyWith({
    Color? primaryAction,
    Color? primarySoft,
    Color? navInactive,
    Color? errorSoft,
    Color? tertiaryContainerSoft,
    Color? chartPh,
    Color? chartOutlier,
    Color? statusOk,
    Color? statusOkContainer,
    Color? online,
    Color? calendarPast,
  }) => ZmenColors(
    primaryAction: primaryAction ?? this.primaryAction,
    primarySoft: primarySoft ?? this.primarySoft,
    navInactive: navInactive ?? this.navInactive,
    errorSoft: errorSoft ?? this.errorSoft,
    tertiaryContainerSoft: tertiaryContainerSoft ?? this.tertiaryContainerSoft,
    chartPh: chartPh ?? this.chartPh,
    chartOutlier: chartOutlier ?? this.chartOutlier,
    statusOk: statusOk ?? this.statusOk,
    statusOkContainer: statusOkContainer ?? this.statusOkContainer,
    online: online ?? this.online,
    calendarPast: calendarPast ?? this.calendarPast,
  );

  @override
  ZmenColors lerp(ThemeExtension<ZmenColors>? other, double t) {
    if (other is! ZmenColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return ZmenColors(
      primaryAction: mix(primaryAction, other.primaryAction),
      primarySoft: mix(primarySoft, other.primarySoft),
      navInactive: mix(navInactive, other.navInactive),
      errorSoft: mix(errorSoft, other.errorSoft),
      tertiaryContainerSoft: mix(
        tertiaryContainerSoft,
        other.tertiaryContainerSoft,
      ),
      chartPh: mix(chartPh, other.chartPh),
      chartOutlier: mix(chartOutlier, other.chartOutlier),
      statusOk: mix(statusOk, other.statusOk),
      statusOkContainer: mix(statusOkContainer, other.statusOkContainer),
      online: mix(online, other.online),
      calendarPast: mix(calendarPast, other.calendarPast),
    );
  }
}

extension ZmenColorsContext on BuildContext {
  /// The custom colour tokens of the current theme.
  ZmenColors get zmen => Theme.of(this).extension<ZmenColors>()!;
}
