import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/profile_strings.dart';
import '../../../../core/utils/api_envelope.dart';
import '../../../../domain/models/legal_consent_status.dart';
import '../../../../domain/models/profile_validation.dart';
import '../../../../domain/models/user_profile.dart';
import '../../../../domain/services/profile_controller.dart';
import '../../components/feedback_banner.dart';
import '../../components/unsaved_changes_dialog.dart';
import '../../handlers/profile_portal_handler.dart';
import 'account_section.dart';
import 'avatar_section.dart';
import 'connected_apps_section.dart';
import 'legal_consent_section.dart';

/// Authenticated Profile workspace portal built on [AsodyaWorkspaceShell].
///
/// Renders four dedicated sections (`Account`, `Avatar`, `Connected Apps`,
/// `Legal & Privacy`) using locked `asodya_logo.png` portal branding, bottom-left
/// expandable account, language (`EN`/`PT`/`TH`), and theme controls, admin-gated
/// ecosystem shortcuts, Rule 29 version stamps, Carbon `O11` unsaved-changes guard,
/// and canonical [AsodyaFooter].
class ProfilePortalScreen extends StatefulWidget {
  const ProfilePortalScreen({
    super.key,
    required this.controller,
    this.initialSection = ProfileSection.account,
    this.avatarImageProviderOverride,
  });

  final ProfileController controller;
  final ProfileSection initialSection;
  final ImageProvider? avatarImageProviderOverride;

  @override
  State<ProfilePortalScreen> createState() => _ProfilePortalScreenState();
}

class _ProfilePortalScreenState extends State<ProfilePortalScreen> {
  final GlobalKey<ProfileAccountSectionState> _accountKey =
      GlobalKey<ProfileAccountSectionState>();

  late final ProfilePortalHandler _handler;
  late ProfileSection _activeSection;
  bool _accountHasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    _handler = ProfilePortalHandler(widget.controller);
    _activeSection = widget.initialSection;
  }

  List<AsodyaSidebarSection> _buildSidebarSections(
    ProfileStrings s,
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    final int pendingLegal = legalStatus?.pendingDocuments.length ?? 0;
    final int activeApps = profile.connectedApps
        .where((ConnectedAppSummary app) => app.hasActivity)
        .length;
    return <AsodyaSidebarSection>[
      AsodyaSidebarSection(
        id: 'identity',
        title: s.sidebarIdentityTitle,
        items: <AsodyaWorkspaceNavItem>[
          AsodyaWorkspaceNavItem(
            id: ProfileSection.account.id,
            label: s.sectionLabel(ProfileSection.account.id),
            icon: AsodyaIcons.user,
            route: ProfileSection.account.route,
            tooltip: s.sectionTitle(ProfileSection.account.id),
          ),
          AsodyaWorkspaceNavItem(
            id: ProfileSection.avatar.id,
            label: s.sectionLabel(ProfileSection.avatar.id),
            icon: AsodyaIcons.userAvatar,
            route: ProfileSection.avatar.route,
            tooltip: s.sectionTitle(ProfileSection.avatar.id),
          ),
        ],
      ),
      AsodyaSidebarSection(
        id: 'workspace',
        title: s.sidebarWorkspaceTitle,
        items: <AsodyaWorkspaceNavItem>[
          AsodyaWorkspaceNavItem(
            id: ProfileSection.apps.id,
            label: s.sectionLabel(ProfileSection.apps.id),
            icon: AsodyaIcons.apps,
            route: ProfileSection.apps.route,
            badgeLabel: activeApps > 0 ? '$activeApps' : null,
            tooltip: s.sectionTitle(ProfileSection.apps.id),
          ),
          AsodyaWorkspaceNavItem(
            id: ProfileSection.legal.id,
            label: s.sectionLabel(ProfileSection.legal.id),
            icon: AsodyaIcons.shield,
            route: ProfileSection.legal.route,
            badgeLabel: pendingLegal > 0 ? '$pendingLegal' : null,
            tooltip: s.sectionTitle(ProfileSection.legal.id),
          ),
        ],
      ),
    ];
  }

  AsodyaSidebarStatusCard _buildSidebarStatusCard(
    ProfileStrings s,
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    if (legalStatus == null) {
      return AsodyaSidebarStatusCard(
        title: s.statusSessionActive,
        subtitle: profile.email,
        tone: AsodyaSemanticTone.info,
      );
    }
    final int pendingCount = legalStatus.pendingDocuments.length;
    if (pendingCount > 0) {
      return AsodyaSidebarStatusCard(
        title: s.statusActionRecommended,
        subtitle: s.statusPendingConsent(pendingCount),
        tone: AsodyaSemanticTone.warning,
        onTap: () => _navigateToSection(ProfileSection.legal),
      );
    }
    return AsodyaSidebarStatusCard(
      title: s.statusAccountSynced,
      subtitle: s.statusAccountSyncedSubtitle,
      tone: AsodyaSemanticTone.success,
    );
  }

  Widget _buildMetricStrip(
    BuildContext context,
    ProfileStrings s,
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    final int activeApps = profile.connectedApps
        .where((ConnectedAppSummary app) => app.hasActivity)
        .length;
    final int pendingLegal = legalStatus?.pendingDocuments.length ?? 0;

    return KeyedSubtree(
      key: const ValueKey<String>('profile_dashboard_metrics'),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          final bool showTileIcon = width >= 520;
          return AsodyaMetricStrip(
            compactBreakpoint: 880.0,
            tiles: <AsodyaMetricTile>[
              AsodyaMetricTile(
                label: s.metricAccountRole,
                value: profile.accessLevel == 1 ? s.roleAdmin : s.roleMember,
                hint: profile.accessLevel == 1
                    ? s.roleFullAccessHint
                    : s.roleStandardAccessHint,
                icon: showTileIcon ? AsodyaIcons.shield : null,
                onTap: () => _navigateToSection(ProfileSection.account),
              ),
              AsodyaMetricTile(
                label: s.metricConnectedApps,
                value: '${profile.connectedApps.length}',
                hint: s.activeAppsHint(activeApps),
                icon: showTileIcon ? AsodyaIcons.apps : null,
                onTap: () => _navigateToSection(ProfileSection.apps),
              ),
              AsodyaMetricTile(
                label: s.metricLegalStatus,
                value: legalStatus == null
                    ? s.syncing
                    : (legalStatus.allAccepted ? s.current : '$pendingLegal'),
                hint: legalStatus?.allAccepted == true ? s.verified : s.pending,
                icon: showTileIcon ? AsodyaIcons.document : null,
                onTap: () => _navigateToSection(ProfileSection.legal),
              ),
              AsodyaMetricTile(
                label: s.metricAvatarStatus,
                value: profile.hasAvatar ? s.avatarActive : s.initials,
                hint: profile.hasAvatar ? s.avatarSyncedHint : s.uploadPhotoHint,
                icon: showTileIcon ? AsodyaIcons.userAvatar : null,
                onTap: () => _navigateToSection(ProfileSection.avatar),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _navigateToSection(ProfileSection target) async {
    if (target == _activeSection) {
      return;
    }

    if (_activeSection == ProfileSection.account && _accountHasUnsavedChanges) {
      final UnsavedChangesDecision decision = await showUnsavedChangesDialog(
        context,
        strings: widget.controller.strings,
      );
      if (!mounted || decision == UnsavedChangesDecision.stay) {
        return;
      }
      if (decision == UnsavedChangesDecision.save) {
        final bool saved =
            await _accountKey.currentState?.savePendingChanges() ?? false;
        if (!saved || !mounted) {
          return;
        }
      } else if (decision == UnsavedChangesDecision.discard) {
        _accountKey.currentState?.discardPendingChanges();
        _accountHasUnsavedChanges = false;
      }
    }

    _handler.clearMessages();
    widget.controller.persistSection(target.id, target.route);
    setState(() {
      _activeSection = target;
    });
  }

  void _handleSelectNavItem(AsodyaWorkspaceNavItem item) {
    _navigateToSection(ProfileSection.fromId(item.id));
  }

  void _handleToggleTheme(BuildContext context) {
    final bool currentlyDark = AsodyaThemeExtension.of(context).isDark;
    _handler.toggleTheme(currentlyDark: currentlyDark);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, _) {
        final UserProfile? profile = widget.controller.profile;
        if (profile == null) {
          return const SizedBox.shrink();
        }
        final ProfileStrings s = widget.controller.strings;
        final AsodyaUserProfile shellUser = _handler.buildShellUser(profile);
        final LegalConsentStatus? legalStatus = widget.controller.legalStatus;
        final List<AsodyaSidebarSection> sidebarSections =
            _buildSidebarSections(s, profile, legalStatus);

        return AsodyaWorkspaceShell(
          app: AsodyaAppId.profile,
          sidebarSections: sidebarSections,
          activeItemId: _activeSection.id,
          proportionalSidebar: true,
          useEndDrawer: true,
          sidebarStatusCard: _buildSidebarStatusCard(s, profile, legalStatus),
          title: s.sectionTitle(_activeSection.id),
          user: shellUser,
          accessLevel: profile.accessLevel,
          avatarUrlOverride: shellUser.effectiveAvatarUrl,
          version: widget.controller.versionInfo.version,
          deployedAt: widget.controller.versionInfo.deployedAt,
          apiBaseUrl: widget.controller.settings.apiBaseUrl,
          avatarImageProviderOverride: widget.avatarImageProviderOverride,
          showEcosystemShortcuts: true,
          showThemeToggle: true,
          activeLanguageCode: widget.controller.languageCode,
          languageOptions: AsodyaLanguageOption.defaults,
          onSelectLanguage: widget.controller.setLanguage,
          onSelectItem: _handleSelectNavItem,
          onLogoTap: () => _navigateToSection(ProfileSection.account),
          onProfileTap: () => _navigateToSection(ProfileSection.account),
          onOpenUri: _handler.openExternalUri,
          onToggleTheme: () => _handleToggleTheme(context),
          onSignOut: _handler.signOut,
          body: _buildScrollableBody(context, s, profile, legalStatus),
        );
      },
    );
  }

  Widget _buildScrollableBody(
    BuildContext context,
    ProfileStrings s,
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    final Widget? feedbackBanner = _buildFeedbackBanner(s);

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool isMobile = AsodyaSpacing.isMobile(
          constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width,
        );
        final EdgeInsets contentPadding = EdgeInsets.symmetric(
          horizontal: isMobile ? AsodyaSpacing.lg : AsodyaSpacing.xxl,
          vertical: isMobile ? AsodyaSpacing.lg : AsodyaSpacing.xl,
        );

        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight.isFinite
                  ? constraints.maxHeight
                  : 0,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AsodyaSpacing.contentMaxWidth,
                    ),
                    child: Padding(
                      padding: contentPadding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _buildMetricStrip(context, s, profile, legalStatus),
                          const SizedBox(height: AsodyaSpacing.xl),
                          if (feedbackBanner != null) ...<Widget>[
                            feedbackBanner,
                            const SizedBox(height: AsodyaSpacing.lg),
                          ],
                          _buildActiveSection(s, profile),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: AsodyaSpacing.xxl),
                  child: AsodyaFooter(
                    app: AsodyaAppId.profile,
                    version: widget.controller.versionInfo.version,
                    deployedAt: widget.controller.versionInfo.deployedAt,
                    onOpenUri: _handler.openExternalUri,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget? _buildFeedbackBanner(ProfileStrings s) {
    final ApiException? error = widget.controller.lastError;
    if (error != null) {
      return ProfileFeedbackBanner.error(
        key: const ValueKey<String>('portal_feedback_error'),
        error: error,
        strings: s,
        onDismiss: _handler.clearMessages,
      );
    }

    final List<ProfileValidationError> validationErrors =
        widget.controller.validationErrors;
    if (validationErrors.isNotEmpty) {
      return ProfileFeedbackBanner.validation(
        key: const ValueKey<String>('portal_feedback_validation'),
        errors: validationErrors,
        strings: s,
        onDismiss: _handler.clearMessages,
      );
    }

    final ApiMessage? success = widget.controller.lastFeedbackMessage;
    if (success != null) {
      return ProfileFeedbackBanner.success(
        key: const ValueKey<String>('portal_feedback_success'),
        message: success,
        strings: s,
        onDismiss: _handler.clearMessages,
      );
    }

    return null;
  }

  Widget _buildActiveSection(ProfileStrings s, UserProfile profile) {
    switch (_activeSection) {
      case ProfileSection.account:
        return ProfileAccountSection(
          key: _accountKey,
          profile: profile,
          handler: _handler,
          strings: s,
          isSaving: widget.controller.isSavingProfile,
          avatarImageProviderOverride: widget.avatarImageProviderOverride,
          onNavigateToAvatar: () => _navigateToSection(ProfileSection.avatar),
          onDirtyChanged: (bool dirty) {
            if (_accountHasUnsavedChanges != dirty) {
              setState(() => _accountHasUnsavedChanges = dirty);
            }
          },
        );
      case ProfileSection.avatar:
        return ProfileAvatarSection(
          profile: profile,
          handler: _handler,
          strings: s,
          isUploading: widget.controller.isUploadingAvatar,
          avatarVersion: widget.controller.avatarVersion,
          avatarImageProviderOverride: widget.avatarImageProviderOverride,
        );
      case ProfileSection.apps:
        return ProfileConnectedAppsSection(
          connectedApps: profile.connectedApps,
          handler: _handler,
          strings: s,
          isLoading: widget.controller.isLoadingProfile,
        );
      case ProfileSection.legal:
        return ProfileLegalConsentSection(
          legalStatus: widget.controller.legalStatus,
          handler: _handler,
          strings: s,
          isUpdating: widget.controller.isUpdatingLegal,
        );
    }
  }
}
