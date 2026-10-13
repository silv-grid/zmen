import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Text field with an optional label above it.
///
/// The login and sign-up screens label their fields with the placeholder
/// alone, matching the FlutterFlow design, so [label] is omitted there rather
/// than passed as an empty string that would reserve blank vertical space.
class AppInputField extends StatelessWidget {
  const AppInputField({
    super.key,
    required this.controller,
    this.label,
    this.placeholder,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.errorText,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.enabled = true,
    this.prefixIcon,
    this.suffixIcon,
    this.readOnly = false,
    this.helperText,
    this.card = false,
    this.multiline = false,
  });

  final TextEditingController controller;
  final String? label;
  final String? placeholder;
  final bool obscureText;
  final TextInputType keyboardType;
  final String? errorText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final bool enabled;

  /// Leading icon inside the field (Edit Profile).
  final IconData? prefixIcon;

  /// Trailing widget inside the field, such as a lock on a read-only value.
  final Widget? suffixIcon;

  /// Shows the value but ignores input; the field stays focusable for
  /// selecting and screen readers, unlike [enabled] = false.
  final bool readOnly;

  /// Small note under the field.
  final String? helperText;

  /// Borderless white card styling used by Edit Profile. The default outlined
  /// style is what login and signup render.
  final bool card;

  /// Grows with the text instead of scrolling a single line.
  final bool multiline;

  @override
  Widget build(BuildContext context) {
    final labelText = label;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (labelText != null && labelText.isNotEmpty) ...[
            Text(
              labelText,
              style: AppTypography.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
          ],
          // A field labelled only by its placeholder exposes no accessible
          // name — a screen reader announces a bare edit box. The visible
          // label is used when there is one, and the placeholder stands in
          // when there is not, so login and sign-up are still navigable.
          Semantics(
            textField: true,
            label: labelText?.isNotEmpty ?? false ? labelText : placeholder,
            child: TextField(
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              autofillHints: autofillHints,
              enabled: enabled,
              readOnly: readOnly,
              minLines: 1,
              maxLines: multiline ? null : 1,
              style: AppTypography.body,
              decoration: InputDecoration(
                hintText: placeholder,
                prefixIcon: prefixIcon == null
                    ? null
                    : Icon(
                        prefixIcon,
                        size: card ? 20 : null,
                        color: card
                            ? context.zmen.navInactive
                            : AppColors.onSurfaceVariant,
                      ),
                suffixIcon: card && suffixIcon != null
                    ? IconTheme(
                        data: IconThemeData(
                          size: 20,
                          color: context.zmen.navInactive,
                        ),
                        child: suffixIcon!,
                      )
                    : suffixIcon,
                contentPadding: card
                    ? const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 13,
                      )
                    : null,
                border: card ? _cardBorder : null,
                enabledBorder: card ? _cardBorder : null,
                focusedBorder: card
                    ? _cardOutline(AppColors.primary, 1.6)
                    : null,
                disabledBorder: card ? _cardBorder : null,
                errorBorder: card ? _cardOutline(AppColors.error, 1) : null,
                focusedErrorBorder: card
                    ? _cardOutline(AppColors.error, 1.6)
                    : null,
                // The theme's placeholder colour must clear 4.5:1 like any
                // other text, so it uses the secondary text token.
                hintStyle: AppTypography.body.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
                errorText: errorText,
              ),
            ),
          ),
          if (helperText != null) ...[
            const SizedBox(height: AppSpacing.xxs),
            Text(helperText!, style: AppTypography.caption),
          ],
        ],
      ),
    );
  }

  static OutlineInputBorder _cardOutline(Color color, double width) =>
      OutlineInputBorder(
        borderRadius: _cardRadius,
        borderSide: BorderSide(color: color, width: width),
      );

  static const _cardRadius = BorderRadius.all(Radius.circular(AppSpacing.xxs));

  static const _cardBorder = OutlineInputBorder(
    borderRadius: _cardRadius,
    borderSide: BorderSide.none,
  );
}
