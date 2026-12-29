import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/profile_strings.dart';
import '../../../../domain/models/auth_session.dart';
import '../../../../domain/services/profile_controller.dart';
import '../../handlers/profile_bootstrap_handler.dart';
import '../../handlers/profile_portal_handler.dart';
import '../portal/profile_portal_screen.dart';

/// Auth-First gate screen for `profile.asodya.com`.
///
/// Enforces `AS3.AUTH.GATE.01` and `AS3.CHROME.MATRIX.01`:
/// - Unauthenticated visits wait calmly on [AsodyaPortalAuthGate] until the
///   user clicks Sign In (never auto-redirecting on initial load).
/// - Session checks and errors render inline within [AsodyaPortalAuthGate]
///   alongside the theme-paired transparent RGBA WebP focus scene and Rule 29
///   [AsodyaFooter].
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
      'lib/presentation/frontend/assets/scenes/c1_02_focus_laptop_light.webp';
  static const String darkSceneAsset =
      'lib/presentation/frontend/assets/scenes/c1_02_focus_laptop_dark.webp';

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
  late final Uri _capturedLaunchUri;

  @override
  void initState() {
    super.initState();
    _handler = ProfileBootstrapHandler(widget.controller);
    _capturedLaunchUri =
        widget.launchUri ?? widget.controller.currentPlatformUri;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handler.initialize(
        launchUri: _capturedLaunchUri,
        origin: widget.origin,
      );
    });
  }

  ProfileSection _resolveInitialSection() {
    if (widget.initialSection != null) {
      return widget.initialSection!;
    }
    final String path = _capturedLaunchUri.path.trim().toLowerCase();
    if (path.endsWith('/avatar')) {
      return ProfileSection.avatar;
    }
    if (path.endsWith('/apps')) {
      return ProfileSection.apps;
    }
    if (path.endsWith('/legal')) {
      return ProfileSection.legal;
    }
    if (path.endsWith('/account')) {
      return ProfileSection.account;
    }
    final String? saved = widget.controller.readSavedSectionId();
    if (saved != null && saved.isNotEmpty) {
      return ProfileSection.fromId(saved);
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

        final ProfileStrings s = widget.controller.strings;
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        final bool isChecking = session.status == AuthSessionStatus.checking;
        final bool isError = session.status == AuthSessionStatus.error;
        final String? errorText = isError
            ? ((session.errorMessage != null &&
                      session.errorMessage!.trim().isNotEmpty)
                  ? session.errorMessage!.trim()
                  : s.serviceUnavailable)
            : null;

        return AsodyaPortalAuthGate(
          app: AsodyaAppId.profile,
          headline: s.gateHeadline,
          description: s.gateDescription,
          signInLabel: s.signIn,
          checkingLabel: s.checkingSession,
          version: widget.controller.versionInfo.version,
          deployedAt: widget.controller.versionInfo.deployedAt,
          isCheckingSession: isChecking,
          errorMessage: errorText,
          secondaryLabel: isError ? s.retry : s.backToAsodya,
          onSecondaryAction: isError ? _handler.refresh : null,
          onSignIn: _handler.signIn,
          activeLanguageCode: widget.controller.languageCode,
          languageOptions: AsodyaLanguageOption.defaults,
          onSelectLanguage: widget.controller.setLanguage,
          onToggleTheme: () =>
              widget.controller.toggleThemeMode(currentlyDark: isDark),
          onOpenUri: _handler.openExternalUri,
          visual: Image.asset(
            isDark
                ? ProfileBootstrapScreen.darkSceneAsset
                : ProfileBootstrapScreen.lightSceneAsset,
            key: ProfileBootstrapScreen.gateSceneKey,
            fit: BoxFit.contain,
            semanticLabel: s.gateVisualSemanticLabel,
          ),
        );
      },
    );
  }
}
