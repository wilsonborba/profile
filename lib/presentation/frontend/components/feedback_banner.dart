import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/profile_strings.dart';
import '../../../core/utils/api_envelope.dart';
import '../../../domain/models/profile_validation.dart';

/// Structured Rule 28 Option 2 feedback banner displaying a semantic left
/// stripe (`0px` corners per `AS3.RULE.02`), machine code badge, message text,
/// and optional field validation details.
class ProfileFeedbackBanner extends StatelessWidget {
  const ProfileFeedbackBanner({
    super.key,
    required this.tone,
    required this.code,
    required this.text,
    this.strings = ProfileStrings.en,
    this.validationErrors = const <ProfileValidationError>[],
    this.onDismiss,
    this.maxWidth = AsodyaSpacing.contentMaxWidth,
  });

  /// Builds a danger banner from an [ApiException].
  factory ProfileFeedbackBanner.error({
    Key? key,
    required ApiException error,
    ProfileStrings strings = ProfileStrings.en,
    VoidCallback? onDismiss,
  }) {
    return ProfileFeedbackBanner(
      key: key,
      tone: AsodyaBadgeTone.danger,
      code: error.code,
      text: error.text,
      strings: strings,
      onDismiss: onDismiss,
    );
  }

  /// Builds a warning banner from client-side [ProfileValidationError] items.
  factory ProfileFeedbackBanner.validation({
    Key? key,
    required List<ProfileValidationError> errors,
    ProfileStrings strings = ProfileStrings.en,
    VoidCallback? onDismiss,
  }) {
    final ProfileValidationError first = errors.first;
    return ProfileFeedbackBanner(
      key: key,
      tone: AsodyaBadgeTone.warning,
      code: first.code,
      text: errors.length == 1
          ? strings.localizeValidation(first.field, first.message)
          : strings.fixHighlightedFields(errors.length),
      strings: strings,
      validationErrors: errors,
      onDismiss: onDismiss,
    );
  }

  /// Builds a success banner from a structured Option 2 [ApiMessage].
  factory ProfileFeedbackBanner.success({
    Key? key,
    required ApiMessage message,
    ProfileStrings strings = ProfileStrings.en,
    VoidCallback? onDismiss,
  }) {
    return ProfileFeedbackBanner(
      key: key,
      tone: AsodyaBadgeTone.success,
      code: message.code,
      text: message.text,
      strings: strings,
      onDismiss: onDismiss,
    );
  }

  final AsodyaBadgeTone tone;
  final String code;
  final String text;
  final ProfileStrings strings;
  final List<ProfileValidationError> validationErrors;
  final VoidCallback? onDismiss;
  final double maxWidth;

  AsodyaIconData get _icon {
    switch (tone) {
      case AsodyaBadgeTone.success:
        return AsodyaIcons.checkCircle;
      case AsodyaBadgeTone.warning:
      case AsodyaBadgeTone.caution:
        return AsodyaIcons.warning;
      case AsodyaBadgeTone.danger:
        return AsodyaIcons.error;
      case AsodyaBadgeTone.info:
      case AsodyaBadgeTone.neutral:
        return AsodyaIcons.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension ext = AsodyaThemeExtension.of(context);
    final AsodyaSemanticColorSet semantic = ext.colors.semantic.forTone(tone);
    final TextTheme textTheme = Theme.of(context).textTheme;

    return AsodyaCard(
      accentEdge: AsodyaAccentEdge.left,
      accentColor: semantic.accent,
      maxWidth: maxWidth,
      backgroundColor: semantic.restFill,
      borderColor: semantic.border,
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.lg,
        vertical: AsodyaSpacing.md,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AsodyaIcon(
              _icon,
              size: 18,
              color: semantic.accent,
            ),
          ),
          const SizedBox(width: AsodyaSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Wrap(
                  spacing: AsodyaSpacing.sm,
                  runSpacing: AsodyaSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      text,
                      style: textTheme.bodyMedium?.copyWith(
                        color: semantic.restInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    AsodyaBadge(
                      label: code,
                      tone: tone,
                    ),
                  ],
                ),
                if (validationErrors.length > 1) ...<Widget>[
                  const SizedBox(height: AsodyaSpacing.xs),
                  for (final ProfileValidationError error in validationErrors)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${error.field}: ${strings.localizeValidation(error.field, error.message)}',
                        style: textTheme.bodySmall?.copyWith(
                          color: semantic.restInk,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
          if (onDismiss != null) ...<Widget>[
            const SizedBox(width: AsodyaSpacing.sm),
            IconButton(
              tooltip: strings.dismissMessage,
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: AsodyaIcon(
                AsodyaIcons.close,
                size: 16,
                color: semantic.restInk,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
