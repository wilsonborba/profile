import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../domain/models/auth_session.dart';
import '../../../../domain/services/profile_controller.dart';
import '../../handlers/profile_bootstrap_handler.dart';
import '../../handlers/profile_portal_handler.dart';
import '../portal/profile_portal_screen.dart';

/// Auth-First gate screen for `profile.asodya.com`.
///
/// Enforces zero marketing landing page:
/// - Unauthenticated visits redirect immediately to `auth.asodya.com` via the
///   Fernet `app_context` SSO flow, showing only a calm fallback sign-in state.
/// - Loading and error states render open [AsodyaEmptyState] and bounded
///   [AsodyaCard] surfaces with the Rule 29 single-line version stamp.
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
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;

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

        return Scaffold(
          backgroundColor: colors.canvas,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(
                    top: AsodyaSpacing.xl,
                    left: AsodyaSpacing.xl,
                    right: AsodyaSpacing.xl,
                  ),
                  child: _buildBrandLockup(context, colors),
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AsodyaSpacing.xl),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AsodyaSpacing.cardWideMaxWidth,
                        ),
                        child: _buildAuthGateBody(context, colors, session),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(
                    bottom: AsodyaSpacing.lg,
                    left: AsodyaSpacing.lg,
                    right: AsodyaSpacing.lg,
                  ),
                  child: AsodyaVersionLabel(
                    key: const Key('profile-footer-version'),
                    version: widget.controller.versionInfo.version,
                    deployedAt: widget.controller.versionInfo.deployedAt,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAuthGateBody(
    BuildContext context,
    AsodyaColorTokens colors,
    AuthSessionState session,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    switch (session.status) {
      case AuthSessionStatus.checking:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AsodyaEmptyState(
              key: const ValueKey<String>('auth_gate_loading_state'),
              state: AsodyaVisualState.loading,
              title: 'Verifying account session',
              body:
                  'Checking your Asodya single sign-on session before opening Profile.',
              primaryAction: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: colors.brandPurple,
                ),
              ),
            ),
          ],
        );

      case AuthSessionStatus.unauthenticated:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AsodyaEmptyState(
              key: const ValueKey<String>('auth_gate_unauthenticated_state'),
              state: AsodyaVisualState.security,
              title: 'Sign in required',
              body:
                  'Redirecting to central authentication. Continue below if the browser did not open sign-in.',
              primaryAction: AsodyaButton(
                key: const ValueKey<String>('auth_gate_sign_in_button'),
                label: 'Sign In',
                variant: AsodyaButtonVariant.primary,
                leading: AsodyaIcon(
                  AsodyaIcons.login,
                  size: 16,
                  color: colors.onBrandPurple,
                ),
                onPressed: _handler.signIn,
              ),
            ),
            const SizedBox(height: AsodyaSpacing.lg),
            AsodyaCard(
              accentEdge: AsodyaAccentEdge.left,
              accentColor: colors.brandCyan,
              maxWidth: 440,
              child: Row(
                children: <Widget>[
                  AsodyaIcon(
                    AsodyaIcons.lock,
                    size: 16,
                    color: colors.brandCyan,
                  ),
                  const SizedBox(width: AsodyaSpacing.sm),
                  Expanded(
                    child: Text(
                      'Profile uses your shared .asodya.com session via auth.asodya.com.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case AuthSessionStatus.error:
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AsodyaEmptyState(
              key: const ValueKey<String>('auth_gate_error_state'),
              state: AsodyaVisualState.error,
              title: 'Unable to load profile',
              body:
                  session.errorMessage ??
                  'The profile service is temporarily unavailable.',
              primaryAction: AsodyaButton(
                key: const ValueKey<String>('auth_gate_retry_button'),
                label: 'Retry',
                variant: AsodyaButtonVariant.primary,
                leading: AsodyaIcon(
                  AsodyaIcons.refresh,
                  size: 16,
                  color: colors.onBrandPurple,
                ),
                onPressed: _handler.refresh,
              ),
              secondaryAction: AsodyaButton(
                key: const ValueKey<String>('auth_gate_error_sign_in_button'),
                label: 'Sign In',
                variant: AsodyaButtonVariant.secondary,
                onPressed: _handler.signIn,
              ),
            ),
            if (session.errorCode != null &&
                session.errorCode!.isNotEmpty) ...<Widget>[
              const SizedBox(height: AsodyaSpacing.lg),
              AsodyaCard(
                key: const ValueKey<String>('auth_gate_error_card'),
                accentEdge: AsodyaAccentEdge.left,
                accentColor: colors.semantic.danger.accent,
                maxWidth: 440,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Status code',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    AsodyaBadge(
                      label: session.errorCode!,
                      tone: AsodyaBadgeTone.danger,
                    ),
                  ],
                ),
              ),
            ],
          ],
        );

      case AuthSessionStatus.authenticated:
        return const SizedBox.shrink();
    }
  }

  Widget _buildBrandLockup(BuildContext context, AsodyaColorTokens colors) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const AsodyaLogo(AsodyaAppId.profile, size: 30),
        const SizedBox(width: AsodyaSpacing.sm),
        Text(
          ProfileSettings.appName,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: colors.inkPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
