import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/user_profile.dart';
import '../../components/profile_section_header.dart';
import '../../handlers/profile_portal_handler.dart';

/// Connected Apps section displaying live `connected_apps` from
/// `GET /user/profile/v1/` with locked [AsodyaLogo] icons plus quick launch
/// links across the Asodya ecosystem (`Oryzelo`, `Tasks`, `Supports`, etc.).
class ProfileConnectedAppsSection extends StatelessWidget {
  const ProfileConnectedAppsSection({
    super.key,
    required this.connectedApps,
    required this.handler,
    required this.isLoading,
  });

  final List<ConnectedAppSummary> connectedApps;
  final ProfilePortalHandler handler;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final int activeCount = connectedApps
        .where((ConnectedAppSummary app) => app.hasActivity)
        .length;
    final List<EcosystemAppEntry> quickLaunch =
        ProfilePortalHandler.remainingQuickLaunchApps(connectedApps);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ProfileSectionHeader(
          title: ProfileSection.apps.title,
          subtitle: ProfileSection.apps.subtitle,
          badge: AsodyaBadge(
            key: const ValueKey<String>('connected_apps_count_badge'),
            label: '$activeCount active',
            tone: activeCount > 0
                ? AsodyaBadgeTone.success
                : AsodyaBadgeTone.neutral,
            showDot: true,
          ),
          trailing: AsodyaButton(
            key: const ValueKey<String>('connected_apps_refresh_button'),
            label: 'Refresh',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            loading: isLoading,
            leading: AsodyaIcon(
              AsodyaIcons.refresh,
              size: 14,
              color: colors.inkPrimary,
            ),
            onPressed: isLoading ? null : handler.refreshAll,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xl),
        if (connectedApps.isEmpty)
          AsodyaEmptyState(
            key: const ValueKey<String>('connected_apps_empty_state'),
            state: AsodyaVisualState.emptyProjects,
            size: AsodyaStateSize.compact,
            title: 'No connected app activity yet',
            body:
                'Sign into any Asodya application below to see live session activity here.',
          )
        else
          Wrap(
            spacing: AsodyaSpacing.lg,
            runSpacing: AsodyaSpacing.lg,
            children: <Widget>[
              for (final ConnectedAppSummary app in connectedApps)
                _ConnectedAppCard(app: app, handler: handler),
            ],
          ),
        if (quickLaunch.isNotEmpty) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.xxl),
          Text(
            'Quick Launch',
            style: textTheme.titleMedium?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            'Open other Asodya applications directly using your shared session.',
            style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Wrap(
            spacing: AsodyaSpacing.lg,
            runSpacing: AsodyaSpacing.lg,
            children: <Widget>[
              for (final EcosystemAppEntry entry in quickLaunch)
                _QuickLaunchAppCard(entry: entry, handler: handler),
            ],
          ),
        ],
      ],
    );
  }
}

class _ConnectedAppCard extends StatelessWidget {
  const _ConnectedAppCard({
    required this.app,
    required this.handler,
  });

  final ConnectedAppSummary app;
  final ProfilePortalHandler handler;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AsodyaAppId? appId = ProfilePortalHandler.resolveAppId(app.appId);
    final Uri? launchUri = ProfilePortalHandler.resolveConnectedAppUri(app);
    final String displayTitle = app.name.isNotEmpty
        ? app.name
        : (appId?.displayName ?? app.appId);
    final String hostText = launchUri?.host ?? (appId?.subdomain ?? app.appId);

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 348),
      child: AsodyaCard(
        key: ValueKey<String>('connected_app_card_${app.appId}'),
        accentEdge: AsodyaAccentEdge.top,
        accentColor: app.hasActivity ? colors.brandPurple : colors.brandCyan,
        maxWidth: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (appId != null)
                  AsodyaLogo(appId, size: 34)
                else
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: colors.surfaceL2,
                      borderRadius: AsodyaRadius.controlBorder,
                    ),
                    alignment: Alignment.center,
                    child: AsodyaIcon(
                      AsodyaIcons.apps,
                      size: 18,
                      color: colors.brandPurple,
                    ),
                  ),
                const SizedBox(width: AsodyaSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      AsodyaTruncatedText(
                        displayTitle,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      AsodyaTruncatedText(
                        hostText,
                        style: AsodyaTypography.monoStyle(
                          fontSize: 11,
                          color: colors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AsodyaSpacing.xs),
                AsodyaBadge(
                  label: app.hasActivity
                      ? 'Active'
                      : (app.isActive ? 'Available' : 'Inactive'),
                  tone: app.hasActivity
                      ? AsodyaBadgeTone.success
                      : (app.isActive
                            ? AsodyaBadgeTone.info
                            : AsodyaBadgeTone.neutral),
                  showDot: app.hasActivity,
                ),
              ],
            ),
            const SizedBox(height: AsodyaSpacing.md),
            Divider(height: 1, color: colors.border),
            const SizedBox(height: AsodyaSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Sessions',
                  style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                ),
                Text(
                  '${app.sessionCount}',
                  style: AsodyaTypography.monoStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.inkPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AsodyaSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Last activity',
                  style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                ),
                const SizedBox(width: AsodyaSpacing.sm),
                Flexible(
                  child: AsodyaTruncatedText(
                    ProfilePortalHandler.formatDateTime(app.lastSeenAt),
                    style: AsodyaTypography.monoStyle(
                      fontSize: 11,
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (launchUri != null) ...<Widget>[
              const SizedBox(height: AsodyaSpacing.lg),
              AsodyaButton(
                key: ValueKey<String>('open_connected_app_${app.appId}'),
                label: 'Open $displayTitle',
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                trailing: AsodyaIcon(
                  AsodyaIcons.externalLink,
                  size: 13,
                  color: colors.inkPrimary,
                ),
                onPressed: () => handler.openExternalUri(launchUri),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickLaunchAppCard extends StatelessWidget {
  const _QuickLaunchAppCard({
    required this.entry,
    required this.handler,
  });

  final EcosystemAppEntry entry;
  final ProfilePortalHandler handler;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 348),
      child: AsodyaCard(
        key: ValueKey<String>('quick_launch_card_${entry.appId.slug}'),
        accentEdge: AsodyaAccentEdge.left,
        accentColor: colors.brandCyan,
        maxWidth: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                AsodyaLogo(entry.appId, size: 32),
                const SizedBox(width: AsodyaSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.name,
                        style: textTheme.titleSmall?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        entry.origin.host,
                        style: AsodyaTypography.monoStyle(
                          fontSize: 11,
                          color: colors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AsodyaSpacing.sm),
            Text(
              entry.description,
              style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: AsodyaSpacing.md),
            AsodyaButton(
              key: ValueKey<String>('quick_launch_open_${entry.appId.slug}'),
              label: 'Launch ${entry.name}',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              trailing: AsodyaIcon(
                AsodyaIcons.externalLink,
                size: 13,
                color: colors.inkPrimary,
              ),
              onPressed: () => handler.openExternalUri(entry.origin),
            ),
          ],
        ),
      ),
    );
  }
}
