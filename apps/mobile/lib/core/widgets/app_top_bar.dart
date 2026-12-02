import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'page_back_button.dart';

/// [backChevron] is the "<" variant (Reminders.png); [back] is the arrow.
enum TopBarLeading { back, backChevron, close, none }

/// Bar height, measured from the ui/ PNGs at phone width.
const double _barHeight = 64;

/// Page header: back arrow (or close X in the test flow) and a left-aligned
/// title, with optional trailing actions. Styling comes from the theme's
/// `appBarTheme` (surface background, 1 px bottom shadow).
///
/// With [TopBarLeading.back] and no [onLeading], the arrow pops the enclosing
/// navigator and is hidden when there is nothing to pop (see
/// [PageBackButton]).
class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    super.key,
    required this.title,
    this.leading = TopBarLeading.back,
    this.onLeading,
    this.actions,
  });

  final String title;
  final TopBarLeading leading;
  final VoidCallback? onLeading;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(_barHeight);

  @override
  Widget build(BuildContext context) {
    final leadingWidget = switch (leading) {
      TopBarLeading.back => PageBackButton(onPressed: onLeading),
      TopBarLeading.backChevron => PageBackButton(
        onPressed: onLeading,
        icon: Icons.arrow_back_ios_new,
      ),
      TopBarLeading.close => HeaderIconButton(
        icon: Icons.close,
        tooltip: 'Close',
        onPressed: onLeading ?? () => Navigator.of(context).maybePop(),
      ),
      TopBarLeading.none => null,
    };

    final bar = AppBar(
      automaticallyImplyLeading: false,
      // The edge is the soft fade below, not the theme's hairline.
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: _barHeight,
      leadingWidth: leadingWidget == null ? 0 : 68,
      leading: leadingWidget == null
          ? null
          : Padding(
              // The PNGs put the arrow glyph about 4 dp left of the chevron
              // and the close X.
              padding: EdgeInsets.only(
                left: leading == TopBarLeading.back
                    ? AppSpacing.sm
                    : AppSpacing.md,
              ),
              child: leadingWidget,
            ),
      titleSpacing: leadingWidget == null ? AppSpacing.pageGutter : 0,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        ...?actions,
        const SizedBox(width: AppSpacing.xs),
      ],
    );

    // ui/ PNGs: the bar fades into the page over about 6 px (darkest step
    // about 2% below the page color), with no hairline.
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: bar,
    );
  }
}
