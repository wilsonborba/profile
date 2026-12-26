import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

/// Calm Fluent + Carbon section header used at the top of each Profile portal view.
class ProfileSectionHeader extends StatelessWidget {
  const ProfileSectionHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.badge,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? badge;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Wrap(
      spacing: AsodyaSpacing.lg,
      runSpacing: AsodyaSpacing.md,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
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
                    title,
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  ?badge,
                ],
              ),
              const SizedBox(height: AsodyaSpacing.xs),
              Text(
                subtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
