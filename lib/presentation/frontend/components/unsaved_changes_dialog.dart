import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../core/i18n/profile_strings.dart';

/// User decision from the Carbon unsaved changes guard (`O11`).
enum UnsavedChangesDecision {
  save,
  discard,
  stay,
}

/// Shows the Carbon-pattern explicit Save / Discard / Stay modal dialog (`O11`)
/// when leaving the Account form with unsaved edits.
Future<UnsavedChangesDecision> showUnsavedChangesDialog(
  BuildContext context, {
  ProfileStrings strings = ProfileStrings.en,
}) async {
  final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
  final TextTheme textTheme = Theme.of(context).textTheme;

  final UnsavedChangesDecision? decision =
      await showDialog<UnsavedChangesDecision>(
        context: context,
        builder: (BuildContext dialogContext) {
          return Dialog(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AsodyaSpacing.dialogMaxWidth,
              ),
              child: Padding(
                padding: const EdgeInsets.all(AsodyaSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        AsodyaIcon(
                          AsodyaIcons.warning,
                          size: 20,
                          color: colors.semantic.warning.accent,
                        ),
                        const SizedBox(width: AsodyaSpacing.sm),
                        Expanded(
                          child: Text(
                            strings.unsavedDialogTitle,
                            style: textTheme.titleLarge?.copyWith(
                              color: colors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AsodyaSpacing.md),
                    Text(
                      strings.unsavedDialogBody,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AsodyaSpacing.xl),
                    Wrap(
                      spacing: AsodyaSpacing.sm,
                      runSpacing: AsodyaSpacing.sm,
                      alignment: WrapAlignment.end,
                      children: <Widget>[
                        AsodyaButton(
                          key: const ValueKey<String>('unsaved_stay_button'),
                          label: strings.stayButton,
                          variant: AsodyaButtonVariant.ghost,
                          onPressed: () => Navigator.of(dialogContext).pop(
                            UnsavedChangesDecision.stay,
                          ),
                        ),
                        AsodyaButton(
                          key: const ValueKey<String>('unsaved_discard_button'),
                          label: strings.discard,
                          variant: AsodyaButtonVariant.secondary,
                          onPressed: () => Navigator.of(dialogContext).pop(
                            UnsavedChangesDecision.discard,
                          ),
                        ),
                        AsodyaButton(
                          key: const ValueKey<String>('unsaved_save_button'),
                          label: strings.saveChanges,
                          variant: AsodyaButtonVariant.primary,
                          onPressed: () => Navigator.of(dialogContext).pop(
                            UnsavedChangesDecision.save,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

  return decision ?? UnsavedChangesDecision.stay;
}

/// Shows a Fluent destructive confirmation dialog (`A10`) before removing the
/// user's shared avatar across all Asodya applications.
Future<bool> showConfirmRemoveAvatarDialog(
  BuildContext context, {
  ProfileStrings strings = ProfileStrings.en,
}) async {
  final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
  final TextTheme textTheme = Theme.of(context).textTheme;

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AsodyaSpacing.dialogMaxWidth,
          ),
          child: Padding(
            padding: const EdgeInsets.all(AsodyaSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    AsodyaIcon(
                      AsodyaIcons.delete,
                      size: 20,
                      color: colors.semantic.danger.accent,
                    ),
                    const SizedBox(width: AsodyaSpacing.sm),
                    Expanded(
                      child: Text(
                        strings.removeAvatarDialogTitle,
                        style: textTheme.titleLarge?.copyWith(
                          color: colors.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AsodyaSpacing.md),
                Text(
                  strings.removeAvatarDialogBody,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.inkMuted,
                  ),
                ),
                const SizedBox(height: AsodyaSpacing.xl),
                Wrap(
                  spacing: AsodyaSpacing.sm,
                  runSpacing: AsodyaSpacing.sm,
                  alignment: WrapAlignment.end,
                  children: <Widget>[
                    AsodyaButton(
                      key: const ValueKey<String>('remove_avatar_cancel'),
                      label: strings.cancelButton,
                      variant: AsodyaButtonVariant.secondary,
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                    ),
                    AsodyaButton(
                      key: const ValueKey<String>('remove_avatar_confirm'),
                      label: strings.removeAvatar,
                      variant: AsodyaButtonVariant.danger,
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  return confirmed ?? false;
}
