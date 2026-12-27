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
          AsodyaCanvasSection(
            title: 'Connected Applications',
            lead: 'Active sessions and recent activity linked to your account.',
            showTopDivider: false,
            maxWidth: AsodyaSpacing.cardWideMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < connectedApps.length; i++)
                  _ConnectedAppRow(
                    app: connectedApps[i],
                    handler: handler,
                    showBottomDivider: i < connectedApps.length - 1,
                  ),
              ],
            ),
          ),
        if (quickLaunch.isNotEmpty) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.xxl),
          AsodyaCanvasSection(
            title: 'Quick Launch',
            lead:
                'Open other Asodya applications directly using your shared session.',
            showTopDivider: true,
            maxWidth: AsodyaSpacing.cardWideMaxWidth,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (int i = 0; i < quickLaunch.length; i++)
                  _QuickLaunchAppRow(
                    entry: quickLaunch[i],
                    handler: handler,
                    showBottomDivider: i < quickLaunch.length - 1,
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ConnectedAppRow extends StatelessWidget {
  const _ConnectedAppRow({
    required this.app,
    required this.handler,
    required this.showBottomDivider,
  });

  final ConnectedAppSummary app;
  final ProfilePortalHandler handler;
  final bool showBottomDivider;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final AsodyaAppId? appId = ProfilePortalHandler.resolveAppId(app.appId);
    final Uri? launchUri = ProfilePortalHandler.resolveConnectedAppUri(app);
    final String displayTitle = app.name.isNotEmpty
        ? app.name
        : (appId?.displayName ?? app.appId);
    final String hostText = launchUri?.host ?? (appId?.subdomain ?? app.appId);
    final String lastSeen = ProfilePortalHandler.formatDateTime(app.lastSeenAt);

    return AsodyaHairlineRow(
      key: ValueKey<String>('connected_app_card_${app.appId}'),
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.sm,
        vertical: AsodyaSpacing.md,
      ),
      showBottomDivider: showBottomDivider,
      leading: appId != null
          ? AsodyaLogo(appId, size: 32)
          : Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: colors.surfaceL2,
                borderRadius: AsodyaRadius.controlBorder,
              ),
              alignment: Alignment.center,
              child: AsodyaIcon(
                AsodyaIcons.apps,
                size: 16,
                color: colors.brandPurple,
              ),
            ),
      title: displayTitle,
      subtitle: '$hostText \u00B7 ${app.sessionCount} sessions \u00B7 $lastSeen',
      statusBadge: AsodyaBadge(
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
      trailing: launchUri != null
          ? AsodyaButton(
              key: ValueKey<String>('open_connected_app_${app.appId}'),
              label: 'Open',
              tooltip: 'Open $displayTitle',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              trailing: AsodyaIcon(
                AsodyaIcons.externalLink,
                size: 13,
                color: colors.inkPrimary,
              ),
              onPressed: () => handler.openExternalUri(launchUri),
            )
          : null,
    );
  }
}

class _QuickLaunchAppRow extends StatelessWidget {
  const _QuickLaunchAppRow({
    required this.entry,
    required this.handler,
    required this.showBottomDivider,
  });

  final EcosystemAppEntry entry;
  final ProfilePortalHandler handler;
  final bool showBottomDivider;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;

    return AsodyaHairlineRow(
      key: ValueKey<String>('quick_launch_card_${entry.appId.slug}'),
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.sm,
        vertical: AsodyaSpacing.md,
      ),
      showBottomDivider: showBottomDivider,
      leading: AsodyaLogo(entry.appId, size: 32),
      title: entry.name,
      subtitle: '${entry.origin.host} \u00B7 ${entry.description}',
      trailing: AsodyaButton(
        key: ValueKey<String>('quick_launch_open_${entry.appId.slug}'),
        label: 'Launch',
        tooltip: 'Launch ${entry.name}',
        size: AsodyaButtonSize.small,
        variant: AsodyaButtonVariant.secondary,
        trailing: AsodyaIcon(
          AsodyaIcons.externalLink,
          size: 13,
          color: colors.inkPrimary,
        ),
        onPressed: () => handler.openExternalUri(entry.origin),
      ),
    );
  }
}
