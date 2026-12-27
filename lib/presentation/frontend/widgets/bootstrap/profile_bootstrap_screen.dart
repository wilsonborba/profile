import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../domain/models/auth_session.dart';
import '../../../../domain/services/profile_controller.dart';
import '../../handlers/profile_bootstrap_handler.dart';
import '../../handlers/profile_portal_handler.dart';
import '../portal/profile_portal_screen.dart';

/// Auth-First gate screen for `profile.asodya.com`.
///
/// Enforces `AS3.AUTH.GATE.01`:
/// - Unauthenticated visits wait calmly on [AsodyaPortalAuthGate] until the
///   user clicks Sign In (never auto-redirecting on initial load).
/// - Session checks and errors render inline within [AsodyaPortalAuthGate]
///   alongside the theme-paired Class-1 focus scene and Rule 29 [AsodyaFooter].
/// - Authenticated sessions render [ProfilePortalScreen] directly.
class ProfileBootstrapScreen extends StatefulWidget {
  const ProfileBootstrapScreen({
    super.key,
    required this.controller,
    this.launchUri,
    this.origin,
    this.initialSection,
    this.avatarImageProviderOverride,
  });

  static const Key gateSceneKey = ValueKey<String>('profile_gate_scene');
  static const String lightSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_02_focus_laptop_light.jpg';
  static const String darkSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_02_focus_laptop_dark.jpg';

  final ProfileController controller;
  final Uri? launchUri;
  final String? origin;
  final ProfileSection? initialSection;
  final ImageProvider? avatarImageProviderOverride;

  @override
  State<ProfileBootstrapScreen> createState() => _ProfileBootstrapScreenState();
}

class _ProfileBootstrapScreenState extends State<ProfileBootstrapScreen> {
  late final ProfileBootstrapHandler _handler;

  @override
  void initState() {
    super.initState();
    _handler = ProfileBootstrapHandler(widget.controller);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handler.initialize(
        launchUri: widget.launchUri,
        origin: widget.origin,
      );
    });
  }

  ProfileSection _resolveInitialSection() {
    if (widget.initialSection != null) {
      return widget.initialSection!;
    }
    final String path = (widget.launchUri?.path ?? '').trim().toLowerCase();
    if (path.endsWith('/avatar')) {
      return ProfileSection.avatar;
    }
    if (path.endsWith('/apps')) {
      return ProfileSection.apps;
    }
    if (path.endsWith('/legal')) {
      return ProfileSection.legal;
    }
    return ProfileSection.account;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, _) {
        final AuthSessionState session = widget.controller.session;
        if (session.status == AuthSessionStatus.authenticated &&
            widget.controller.profile != null) {
          return ProfilePortalScreen(
            controller: widget.controller,
            initialSection: _resolveInitialSection(),
            avatarImageProviderOverride: widget.avatarImageProviderOverride,
          );
        }

        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        final bool isChecking = session.status == AuthSessionStatus.checking;
        final bool isError = session.status == AuthSessionStatus.error;
        final String? errorText = isError
            ? ((session.errorMessage != null &&
                      session.errorMessage!.trim().isNotEmpty)
                  ? session.errorMessage!.trim()
                  : 'The profile service is temporarily unavailable.')
            : null;

        return AsodyaPortalAuthGate(
          app: AsodyaAppId.profile,
          headline: 'Your Asodya Account',
          description:
              'Manage your shared profile, avatar, connected apps, and legal consent in one place.',
          version: widget.controller.versionInfo.version,
          deployedAt: widget.controller.versionInfo.deployedAt,
          isCheckingSession: isChecking,
          errorMessage: errorText,
          secondaryLabel: isError ? 'Retry' : 'Back to asodya.com',
          onSecondaryAction: isError ? _handler.refresh : null,
          onSignIn: _handler.signIn,
          onToggleTheme: () =>
              widget.controller.toggleThemeMode(currentlyDark: isDark),
          onOpenUri: _handler.openExternalUri,
          visual: Image.asset(
            isDark
                ? ProfileBootstrapScreen.darkSceneAsset
                : ProfileBootstrapScreen.lightSceneAsset,
            key: ProfileBootstrapScreen.gateSceneKey,
            fit: BoxFit.contain,
            semanticLabel: 'Profile account workspace illustration',
          ),
        );
      },
    );
  }
}
