import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'page_back_button.dart';

enum TopBarLeading { back, close, none }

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
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final leadingWidget = switch (leading) {
      TopBarLeading.back => PageBackButton(onPressed: onLeading),
      TopBarLeading.close => HeaderIconButton(
        icon: Icons.close,
        tooltip: 'Close',
        onPressed: onLeading ?? () => Navigator.of(context).maybePop(),
      ),
      TopBarLeading.none => null,
    };

    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: leadingWidget == null ? 0 : 56,
      leading: leadingWidget == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: AppSpacing.xxs),
              child: leadingWidget,
            ),
      titleSpacing: leadingWidget == null ? AppSpacing.pageGutter : 0,
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: [
        ...?actions,
        const SizedBox(width: AppSpacing.xs),
      ],
    );
  }
}
