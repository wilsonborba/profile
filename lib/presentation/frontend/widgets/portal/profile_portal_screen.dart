import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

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
/// `Legal & Privacy`) with exact original `asodya_logo.png`, top-bar shared
/// `AsodyaUserAvatar`, `Support` and admin-gated `Admin` shortcuts, Rule 29
/// single-line version stamp, Carbon `O11` unsaved-changes guard, and
/// canonical [AsodyaFooter].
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
        title: 'Identity',
        items: <AsodyaWorkspaceNavItem>[
          AsodyaWorkspaceNavItem(
            id: ProfileSection.account.id,
            label: ProfileSection.account.label,
            icon: AsodyaIcons.user,
            route: ProfileSection.account.route,
            tooltip: 'Account and Profile',
          ),
          AsodyaWorkspaceNavItem(
            id: ProfileSection.avatar.id,
            label: ProfileSection.avatar.label,
            icon: AsodyaIcons.userAvatar,
            route: ProfileSection.avatar.route,
            tooltip: 'Shared Avatar',
          ),
        ],
      ),
      AsodyaSidebarSection(
        id: 'workspace',
        title: 'Workspace',
        items: <AsodyaWorkspaceNavItem>[
          AsodyaWorkspaceNavItem(
            id: ProfileSection.apps.id,
            label: ProfileSection.apps.label,
            icon: AsodyaIcons.apps,
            route: ProfileSection.apps.route,
            badgeLabel: activeApps > 0 ? '$activeApps' : null,
            tooltip: 'Connected Apps',
          ),
          AsodyaWorkspaceNavItem(
            id: ProfileSection.legal.id,
            label: ProfileSection.legal.label,
            icon: AsodyaIcons.shield,
            route: ProfileSection.legal.route,
            badgeLabel: pendingLegal > 0 ? '$pendingLegal' : null,
            tooltip: 'Legal and Privacy Consent',
          ),
        ],
      ),
    ];
  }

  AsodyaSidebarStatusCard _buildSidebarStatusCard(
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    if (legalStatus == null) {
      return AsodyaSidebarStatusCard(
        title: 'Session active',
        subtitle: profile.email,
        tone: AsodyaSemanticTone.info,
      );
    }
    final int pendingCount = legalStatus.pendingDocuments.length;
    if (pendingCount > 0) {
      return AsodyaSidebarStatusCard(
        title: 'Action recommended',
        subtitle: '$pendingCount consent record(s) pending',
        tone: AsodyaSemanticTone.warning,
        onTap: () => _navigateToSection(ProfileSection.legal),
      );
    }
    return const AsodyaSidebarStatusCard(
      title: 'Account synced',
      subtitle: 'Legal records and preferences current',
      tone: AsodyaSemanticTone.success,
    );
  }

  Widget _buildMetricStrip(
    BuildContext context,
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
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
                label: 'Account Level',
                value: profile.accessLevel == 1 ? 'Admin' : 'Member',
                hint: 'Tier ${profile.accessLevel}',
                icon: showTileIcon ? AsodyaIcons.shield : null,
                accentEdge: AsodyaAccentEdge.top,
                accentColor: colors.brandPurple,
                onTap: () => _navigateToSection(ProfileSection.account),
              ),
              AsodyaMetricTile(
                label: 'Connected Apps',
                value: '${profile.connectedApps.length}',
                hint: '$activeApps active',
                icon: showTileIcon ? AsodyaIcons.apps : null,
                onTap: () => _navigateToSection(ProfileSection.apps),
              ),
              AsodyaMetricTile(
                label: 'Legal Status',
                value: legalStatus == null
                    ? 'Syncing'
                    : (legalStatus.allAccepted ? 'Current' : '$pendingLegal'),
                hint: legalStatus?.allAccepted == true ? 'Verified' : 'Pending',
                icon: showTileIcon ? AsodyaIcons.document : null,
                onTap: () => _navigateToSection(ProfileSection.legal),
              ),
              AsodyaMetricTile(
                label: 'Avatar Status',
                value: profile.hasAvatar ? 'Active' : 'Initials',
                hint: profile.hasAvatar ? 'Synced' : 'Upload photo',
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
        final AsodyaUserProfile shellUser = _handler.buildShellUser(profile);
        final LegalConsentStatus? legalStatus = widget.controller.legalStatus;
        final List<AsodyaSidebarSection> sidebarSections =
            _buildSidebarSections(profile, legalStatus);

        return AsodyaWorkspaceShell(
          app: AsodyaAppId.profile,
          sidebarSections: sidebarSections,
          activeItemId: _activeSection.id,
          proportionalSidebar: true,
          useEndDrawer: true,
          sidebarStatusCard: _buildSidebarStatusCard(profile, legalStatus),
          title: _activeSection.title,
          user: shellUser,
          accessLevel: profile.accessLevel,
          avatarUrlOverride: shellUser.effectiveAvatarUrl,
          version: widget.controller.versionInfo.version,
          deployedAt: widget.controller.versionInfo.deployedAt,
          apiBaseUrl: widget.controller.settings.apiBaseUrl,
          avatarImageProviderOverride: widget.avatarImageProviderOverride,
          showEcosystemShortcuts: true,
          showThemeToggle: true,
          onSelectItem: _handleSelectNavItem,
          onLogoTap: () => _navigateToSection(ProfileSection.account),
          onProfileTap: () => _navigateToSection(ProfileSection.account),
          onOpenUri: _handler.openExternalUri,
          onToggleTheme: () => _handleToggleTheme(context),
          onSignOut: _handler.signOut,
          body: _buildScrollableBody(context, profile, legalStatus),
        );
      },
    );
  }

  Widget _buildScrollableBody(
    BuildContext context,
    UserProfile profile,
    LegalConsentStatus? legalStatus,
  ) {
    final Widget? feedbackBanner = _buildFeedbackBanner();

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
                          _buildMetricStrip(context, profile, legalStatus),
                          const SizedBox(height: AsodyaSpacing.xl),
                          if (feedbackBanner != null) ...<Widget>[
                            feedbackBanner,
                            const SizedBox(height: AsodyaSpacing.lg),
                          ],
                          _buildActiveSection(profile),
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

  Widget? _buildFeedbackBanner() {
    final ApiException? error = widget.controller.lastError;
    if (error != null) {
      return ProfileFeedbackBanner.error(
        key: const ValueKey<String>('portal_feedback_error'),
        error: error,
        onDismiss: _handler.clearMessages,
      );
    }

    final List<ProfileValidationError> validationErrors =
        widget.controller.validationErrors;
    if (validationErrors.isNotEmpty) {
      return ProfileFeedbackBanner.validation(
        key: const ValueKey<String>('portal_feedback_validation'),
        errors: validationErrors,
        onDismiss: _handler.clearMessages,
      );
    }

    final ApiMessage? success = widget.controller.lastFeedbackMessage;
    if (success != null) {
      return ProfileFeedbackBanner.success(
        key: const ValueKey<String>('portal_feedback_success'),
        message: success,
        onDismiss: _handler.clearMessages,
      );
    }

    return null;
  }

  Widget _buildActiveSection(UserProfile profile) {
    switch (_activeSection) {
      case ProfileSection.account:
        return ProfileAccountSection(
          key: _accountKey,
          profile: profile,
          handler: _handler,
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
          isUploading: widget.controller.isUploadingAvatar,
          avatarVersion: widget.controller.avatarVersion,
          avatarImageProviderOverride: widget.avatarImageProviderOverride,
        );
      case ProfileSection.apps:
        return ProfileConnectedAppsSection(
          connectedApps: profile.connectedApps,
          handler: _handler,
          isLoading: widget.controller.isLoadingProfile,
        );
      case ProfileSection.legal:
        return ProfileLegalConsentSection(
          legalStatus: widget.controller.legalStatus,
          handler: _handler,
          isUpdating: widget.controller.isUpdatingLegal,
        );
    }
  }
}
