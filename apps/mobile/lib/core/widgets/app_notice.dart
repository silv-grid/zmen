import 'package:flutter/material.dart';

import '../theme/theme.dart';

enum AppNoticeKind { error, info }

/// The message each messenger is showing right now, so a repeat of it is
/// ignored. Cleared when the notice closes.
final _showing = Expando<_Shown>('app-notice');

class _Shown {
  const _Shown(this.message);

  final String message;
}

/// Hides the notice now and forgets it, so the same message can be shown again
/// right away. Call it when a new attempt starts, so a stale error does not
/// outlive the action it belonged to.
void hideAppNotice(BuildContext context) {
  final messenger = ScaffoldMessenger.of(context);
  _showing[messenger] = null;
  messenger.hideCurrentSnackBar();
}

/// Hides the notice of a page that is being disposed, so it does not linger
/// over the page it returns to. Deferred a frame, and skipped when the
/// messenger goes with it (the whole app closing), which would otherwise
/// finish the exit animation on a disposed messenger.
void hideAppNoticeAfterDispose(ScaffoldMessengerState? messenger) {
  if (messenger == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (messenger.mounted) messenger.hideCurrentSnackBar();
  });
}

/// A compact floating notice for a request failure or a short status
/// (`docs/DESIGN.md` §5, ELE-107). Field validation stays under its field, and
/// full-page empty or permission states stay in the page.
///
/// Call it from a state change (a catch block, a listener), never from
/// `build`. The same message while it is on screen is ignored, so a rebuild
/// cannot stack copies; a different message replaces the current one.
/// [actionLabel] and [onAction] add an action such as Retry. The notice is a
/// live region, so a screen reader announces it, and it can be swiped away or
/// closed with its icon.
void showAppNotice(
  BuildContext context,
  String message, {
  AppNoticeKind kind = AppNoticeKind.error,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.of(context);
  if (_showing[messenger]?.message == message) return;

  final scheme = Theme.of(context).colorScheme;
  final isError = kind == AppNoticeKind.error;
  // At a large text size the action drops under the message instead of
  // squeezing it into a narrow column beside the close icon.
  final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
  final foreground = isError
      ? scheme.onErrorContainer
      : scheme.onInverseSurface;

  messenger.hideCurrentSnackBar();
  final shown = _Shown(message);
  _showing[messenger] = shown;
  final controller = messenger.showSnackBar(
    SnackBar(
      key: Key(isError ? 'app-notice-error' : 'app-notice-info'),
      behavior: SnackBarBehavior.floating,
      backgroundColor: isError ? scheme.errorContainer : scheme.onSurface,
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.pageGutter,
        0,
        AppSpacing.pageGutter,
        AppSpacing.sm,
      ),
      duration: Duration(seconds: actionLabel == null ? 5 : 8),
      dismissDirection: DismissDirection.horizontal,
      actionOverflowThreshold: largeText ? 0.1 : 0.25,
      showCloseIcon: true,
      persist: false,
      closeIconColor: foreground,
      content: Row(
        children: [
          if (isError) ...[
            ExcludeSemantics(
              child: Icon(Icons.error_outline, size: 20, color: scheme.error),
            ),
            const SizedBox(width: AppSpacing.xs),
          ],
          Expanded(
            child: Text(
              message,
              style: AppTypography.body.copyWith(
                fontSize: 14,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
      action: actionLabel == null
          ? null
          : SnackBarAction(
              label: actionLabel,
              textColor: isError ? scheme.onErrorContainer : null,
              onPressed: onAction ?? () {},
            ),
    ),
  );
  controller.closed.then((_) {
    if (identical(_showing[messenger], shown)) _showing[messenger] = null;
  });
}
