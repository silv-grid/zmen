import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// White card: radius 24, soft shadow, padding 16 (`docs/DESIGN.md` §3).
/// Ported from `Card.js`.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.cardPadding),
    this.onTap,
    this.shadows,
    @Deprecated('Cards use one soft shadow; this flag is ignored')
    this.elevated = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// Overrides [AppShadows.card] for a design that calls for a flatter card.
  final List<BoxShadow>? shadows;

  /// Kept so existing call sites compile. Ignored: the design has one shadow.
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppSpacing.radiusCard);
    final body = Padding(padding: padding, child: child);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        borderRadius: radius,
        boxShadow: shadows ?? AppShadows.card,
      ),
      child: SizedBox(
        width: double.infinity,
        child: onTap == null
            ? body
            : Material(
                type: MaterialType.transparency,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: InkWell(onTap: onTap, child: body),
              ),
      ),
    );
  }
}
