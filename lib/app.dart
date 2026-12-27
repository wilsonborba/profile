import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import 'core/settings.dart';
import 'domain/models/user_profile.dart';
import 'domain/services/profile_controller.dart';
import 'presentation/frontend/handlers/profile_portal_handler.dart';
import 'presentation/frontend/widgets/bootstrap/profile_bootstrap_screen.dart';

/// Root Flutter application for `profile.asodya.com`.
///
/// Wires [AsodyaTheme] dark and light palettes directly to [ProfileController]
/// preferences and renders the Auth-First portal with zero landing page.
class ProfileApp extends StatefulWidget {
  const ProfileApp({
    super.key,
    this.controller,
    this.launchUri,
    this.origin,
    this.initialSection,
    this.avatarImageProviderOverride,
  });

  final ProfileController? controller;
  final Uri? launchUri;
  final String? origin;
  final ProfileSection? initialSection;
  final ImageProvider? avatarImageProviderOverride;

  @override
  State<ProfileApp> createState() => _ProfileAppState();
}

class _ProfileAppState extends State<ProfileApp> {
  late final ProfileController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller = widget.controller ?? ProfileController.create();
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  ThemeMode _mapThemeMode(ProfileThemeMode mode) {
    switch (mode) {
      case ProfileThemeMode.light:
        return ThemeMode.light;
      case ProfileThemeMode.dark:
        return ThemeMode.dark;
      case ProfileThemeMode.system:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        final bool minimal3d = _controller.effectiveMinimal3dMode;
        return MaterialApp(
          title: ProfileSettings.appName,
          debugShowCheckedModeBanner: false,
          themeMode: _mapThemeMode(_controller.effectiveThemeMode),
          theme: AsodyaTheme.light(minimal3dMode: minimal3d),
          darkTheme: AsodyaTheme.dark(minimal3dMode: minimal3d),
          onGenerateRoute: (RouteSettings _) => MaterialPageRoute<void>(
            builder: (_) => ProfileBootstrapScreen(
              controller: _controller,
              launchUri: widget.launchUri,
              origin: widget.origin,
              initialSection: widget.initialSection,
              avatarImageProviderOverride: widget.avatarImageProviderOverride,
            ),
          ),
          onUnknownRoute: (RouteSettings _) => MaterialPageRoute<void>(
            builder: (_) => ProfileBootstrapScreen(
              controller: _controller,
              launchUri: widget.launchUri,
              origin: widget.origin,
              initialSection: widget.initialSection,
              avatarImageProviderOverride: widget.avatarImageProviderOverride,
            ),
          ),
        );
      },
    );
  }
}
