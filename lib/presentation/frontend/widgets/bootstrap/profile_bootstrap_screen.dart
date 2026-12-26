import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../domain/models/auth_session.dart';
import '../../../../domain/models/legal_consent_status.dart';
import '../../../../domain/models/user_profile.dart';
import '../../../../domain/services/profile_controller.dart';
import '../../handlers/profile_bootstrap_handler.dart';

/// Auth-First bootstrap stub screen for `profile.asodya.com`.
///
/// Enforces zero marketing landing page: unauthenticated sessions redirect to
/// `auth.asodya.com`, while authenticated sessions render the ready-state
/// account summary shell prepared for Issue #2 full portal UI.
class ProfileBootstrapScreen extends StatefulWidget {
  const ProfileBootstrapScreen({
    super.key,
    required this.controller,
    this.launchUri,
    this.origin,
  });

  final ProfileController controller;
  final Uri? launchUri;
  final String? origin;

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

  @override
  Widget build(BuildContext context) {
    final AsodyaThemeExtension themeExt = AsodyaThemeExtension.of(context);
    final AsodyaColorTokens colors = themeExt.colors;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, _) {
        final AuthSessionState session = widget.controller.session;
        return Scaffold(
          backgroundColor: colors.canvas,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AsodyaSpacing.xl),
                      child: _buildBodyCard(context, colors, session),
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

  Widget _buildBodyCard(
    BuildContext context,
    AsodyaColorTokens colors,
    AuthSessionState session,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    switch (session.status) {
      case AuthSessionStatus.checking:
        return AsodyaCard(
          accentEdge: AsodyaAccentEdge.left,
          accentColor: colors.brandPurple,
          maxWidth: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildBrandHeader(textTheme),
              const SizedBox(height: AsodyaSpacing.lg),
              Row(
                children: <Widget>[
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.brandPurple,
                    ),
                  ),
                  const SizedBox(width: AsodyaSpacing.md),
                  Flexible(
                    child: Text(
                      'Verifying account session...',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );

      case AuthSessionStatus.unauthenticated:
        return AsodyaCard(
          accentEdge: AsodyaAccentEdge.left,
          accentColor: colors.brandCyan,
          maxWidth: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildBrandHeader(textTheme),
              const SizedBox(height: AsodyaSpacing.lg),
              Text(
                'Sign in required',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AsodyaSpacing.sm),
              Text(
                'Redirecting to central authentication. Continue below if the redirect did not open.',
                style: textTheme.bodyMedium?.copyWith(color: colors.inkMuted),
              ),
              const SizedBox(height: AsodyaSpacing.lg),
              AsodyaButton(
                label: 'Sign In',
                variant: AsodyaButtonVariant.primary,
                onPressed: _handler.signIn,
              ),
            ],
          ),
        );

      case AuthSessionStatus.error:
        return AsodyaCard(
          accentEdge: AsodyaAccentEdge.left,
          accentColor: colors.semantic.danger.accent,
          maxWidth: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _buildBrandHeader(textTheme),
              const SizedBox(height: AsodyaSpacing.lg),
              Text(
                'Unable to load profile',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: AsodyaSpacing.sm),
              Text(
                session.errorMessage ??
                    'The profile service is temporarily unavailable.',
                style: textTheme.bodyMedium?.copyWith(color: colors.inkMuted),
              ),
              const SizedBox(height: AsodyaSpacing.lg),
              AsodyaButton(
                label: 'Retry',
                variant: AsodyaButtonVariant.secondary,
                onPressed: _handler.refresh,
              ),
            ],
          ),
        );

      case AuthSessionStatus.authenticated:
        final UserProfile? profile = widget.controller.profile;
        final LegalConsentStatus? legal = widget.controller.legalStatus;
        final int activeApps = profile?.connectedApps
                .where((ConnectedAppSummary app) => app.hasActivity)
                .length ??
            0;
        return AsodyaCard(
          accentEdge: AsodyaAccentEdge.top,
          accentColor: colors.brandPurple,
          maxWidth: AsodyaSpacing.dialogMaxWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AsodyaSpacing.md,
                runSpacing: AsodyaSpacing.sm,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  _buildBrandHeader(textTheme),
                  const AsodyaBadge(
                    label: 'Authenticated',
                    tone: AsodyaBadgeTone.success,
                  ),
                ],
              ),
              const SizedBox(height: AsodyaSpacing.lg),
              Text(
                profile?.displayName ?? session.email ?? 'Account',
                style: textTheme.headlineSmall,
              ),
              if (profile != null) ...<Widget>[
                const SizedBox(height: AsodyaSpacing.xs),
                Text(
                  profile.email,
                  style: textTheme.bodyMedium?.copyWith(color: colors.inkMuted),
                ),
                const SizedBox(height: AsodyaSpacing.lg),
                Wrap(
                  spacing: AsodyaSpacing.sm,
                  runSpacing: AsodyaSpacing.sm,
                  children: <Widget>[
                    AsodyaBadge(
                      label: profile.hasAvatar ? 'Avatar active' : 'No avatar',
                      tone: profile.hasAvatar
                          ? AsodyaBadgeTone.info
                          : AsodyaBadgeTone.neutral,
                    ),
                    AsodyaBadge(
                      label: 'Theme: ${profile.themeMode.apiValue}',
                      tone: AsodyaBadgeTone.neutral,
                    ),
                    AsodyaBadge(
                      label: 'Connected apps: $activeApps',
                      tone: AsodyaBadgeTone.neutral,
                    ),
                    if (legal != null)
                      AsodyaBadge(
                        label: legal.allAccepted
                            ? 'Legal consent current'
                            : 'Consent update needed',
                        tone: legal.allAccepted
                            ? AsodyaBadgeTone.success
                            : AsodyaBadgeTone.warning,
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AsodyaSpacing.xl),
              Wrap(
                spacing: AsodyaSpacing.md,
                runSpacing: AsodyaSpacing.sm,
                children: <Widget>[
                  AsodyaButton(
                    label: 'Refresh',
                    variant: AsodyaButtonVariant.secondary,
                    onPressed: _handler.refresh,
                  ),
                  AsodyaButton(
                    label: 'Sign Out',
                    variant: AsodyaButtonVariant.ghost,
                    onPressed: _handler.signOut,
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }

  Widget _buildBrandHeader(TextTheme textTheme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const AsodyaLogo(AsodyaAppId.profile, size: 28),
        const SizedBox(width: AsodyaSpacing.sm),
        Text(
          ProfileSettings.appName,
          style: textTheme.titleMedium,
        ),
      ],
    );
  }
}
