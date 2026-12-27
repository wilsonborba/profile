import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:profile/app.dart';
import 'package:profile/core/settings.dart';
import 'package:profile/dal/local/browser_platform.dart';
import 'package:profile/domain/services/profile_controller.dart';
import 'package:profile/presentation/frontend/handlers/profile_portal_handler.dart';

Uint8List _validPngBytes() => Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
]);

Map<String, dynamic> _baseProfileJson({
  int accessLevel = 2,
  String? avatarUrl,
  String themeMode = 'dark',
  bool minimal3dMode = false,
  List<Map<String, dynamic>>? connectedApps,
}) {
  return <String, dynamic>{
    'user_uuid_id': 'u-501',
    'email': 'alex@asodya.com',
    'username': 'alex',
    'first_name': 'Alex',
    'last_name': 'Costa',
    'phone_number': '+66 80-000-0000',
    'access_level': accessLevel,
    'is_active': true,
    'last_login': '2026-12-26T12:00:00Z',
    'date_joined': '2026-02-01T00:00:00Z',
    'avatar_reference': avatarUrl == null ? null : 'fsm:profile/u-501.png',
    'avatar_url': avatarUrl,
    'bio': 'Distributed systems builder',
    'address_line': '100 Sukhumvit Rd',
    'city': 'Bangkok',
    'state_region': 'Bangkok',
    'postal_code': '10110',
    'country_code': 'TH',
    'timezone': 'Asia/Bangkok',
    'locale': 'en',
    'theme_mode': themeMode,
    'minimal_3d_mode': minimal3dMode,
    'updated_at': '2026-12-26T20:00:00Z',
    'connected_apps':
        connectedApps ??
        <Map<String, dynamic>>[
          <String, dynamic>{
            'app_id': 'tasks',
            'name': 'Tasks',
            'is_active': true,
            'origin': 'https://tasks.asodya.com',
            'has_activity': true,
            'session_count': 7,
            'last_seen_at': '2026-12-26T19:00:00Z',
          },
          <String, dynamic>{
            'app_id': 'oryzelo',
            'name': 'Oryzelo',
            'is_active': true,
            'origin': 'https://oryzelo.asodya.com',
            'has_activity': true,
            'session_count': 3,
            'last_seen_at': '2026-12-26T18:30:00Z',
          },
        ],
  };
}

class _PortalTestHarness {
  _PortalTestHarness({
    int accessLevel = 2,
    String? initialAvatarUrl,
    bool termsAccepted = false,
    bool privacyAccepted = true,
    List<Map<String, dynamic>>? connectedApps,
    this.failFirstProfileWith503 = false,
  }) : profileState = _baseProfileJson(
         accessLevel: accessLevel,
         avatarUrl: initialAvatarUrl,
         connectedApps: connectedApps,
       ),
       legalState = <String, dynamic>{
         'terms_of_service': <String, dynamic>{
           'accepted': termsAccepted,
           'version': termsAccepted ? '2026-09-14' : null,
           'accepted_at': termsAccepted ? '2026-10-01T00:00:00Z' : null,
           'current_version': '2026-09-14',
         },
         'privacy_policy': <String, dynamic>{
           'accepted': privacyAccepted,
           'version': privacyAccepted ? '2026-09-14' : null,
           'accepted_at': privacyAccepted ? '2026-10-01T00:00:00Z' : null,
           'current_version': '2026-09-14',
         },
       };

  final Map<String, dynamic> profileState;
  final Map<String, dynamic> legalState;
  final Map<String, String> cookies = <String, String>{'csrf': 'csrf-test'};
  final Map<String, String> storage = <String, String>{};
  final List<Uri> redirects = <Uri>[];
  final List<Uri> openedExternalUris = <Uri>[];
  final List<Map<String, dynamic>> patchBodies = <Map<String, dynamic>>[];
  final List<String> acceptedLegalTypes = <String>[];
  int avatarPostCount = 0;
  int avatarDeleteCount = 0;
  int profileGetCount = 0;
  bool failFirstProfileWith503;
  PickedBrowserFile? nextPickedFile;

  ProfileController createController() {
    const ProfileSettings settings = ProfileSettings(developmentMode: false);
    final MockClient mockHttp = MockClient((http.Request request) async {
      expect(request.url.path.contains('/apps/profile'), isFalse);

      if (request.url.path == '/version.json') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'app_name': 'profile',
            'version': '1.2.0',
            'build_number': '4',
            'package_name': 'com.asodya.profile',
            'deployed_at': '2026-12-27T05:30:00+07:00',
          }),
          200,
        );
      }

      if (request.method == 'GET' && request.url.path == '/user/profile/v1/') {
        profileGetCount++;
        if (failFirstProfileWith503 && profileGetCount == 1) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'service_unavailable',
                'text': 'Profile service is restarting.',
              },
              'data': null,
            }),
            503,
          );
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'profile_retrieved',
              'text': 'User profile retrieved successfully.',
            },
            'data': profileState,
          }),
          200,
        );
      }

      if (request.method == 'PATCH' &&
          request.url.path == '/user/profile/v1/') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        patchBodies.add(body);
        profileState.addAll(body);
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'profile_updated',
              'text': 'User profile updated successfully.',
            },
            'data': profileState,
          }),
          200,
        );
      }

      if (request.method == 'POST' && request.url.path == '/user/avatar/v1/') {
        avatarPostCount++;
        profileState['avatar_reference'] = 'fsm:profile/u-501/new.png';
        profileState['avatar_url'] = '/user/avatar/v1/u-501';
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'avatar_uploaded',
              'text': 'Avatar uploaded successfully.',
            },
            'data': <String, dynamic>{
              'user_uuid_id': 'u-501',
              'avatar_reference': 'fsm:profile/u-501/new.png',
              'avatar_url': '/user/avatar/v1/u-501',
              'content_type': 'image/png',
              'size_bytes': request.bodyBytes.length,
              'updated_at': '2026-12-27T01:00:00Z',
            },
          }),
          201,
        );
      }

      if (request.method == 'DELETE' &&
          request.url.path == '/user/avatar/v1/') {
        avatarDeleteCount++;
        profileState['avatar_reference'] = null;
        profileState['avatar_url'] = null;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'avatar_removed',
              'text': 'Avatar removed successfully.',
            },
            'data': <String, dynamic>{
              'user_uuid_id': 'u-501',
              'avatar_reference': null,
              'avatar_url': null,
              'removed': true,
            },
          }),
          200,
        );
      }

      if (request.method == 'GET' &&
          request.url.path == '/apps/domain/v1/legal/status') {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Legal acceptance status retrieved',
            'data': legalState,
          }),
          200,
        );
      }

      if (request.method == 'POST' &&
          request.url.path == '/apps/domain/v1/legal/accept') {
        final Map<String, dynamic> body =
            jsonDecode(request.body) as Map<String, dynamic>;
        final String docType = body['document_type'] as String;
        acceptedLegalTypes.add(docType);
        final Map<String, dynamic> updated = <String, dynamic>{
          'accepted': true,
          'version': '2026-09-14',
          'accepted_at': '2026-12-27T02:00:00Z',
          'current_version': '2026-09-14',
        };
        legalState[docType] = updated;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': 'Accepted',
            'data': updated,
          }),
          200,
        );
      }

      return http.Response('Unexpected ${request.method} ${request.url}', 500);
    });

    final ProfileBrowserPlatform platform = ProfileBrowserPlatform(
      readCookie: (String name) => cookies[name],
      deleteCookie: cookies.remove,
      currentOrigin: () => 'https://profile.asodya.com',
      currentUri: () => Uri.parse('https://profile.asodya.com/'),
      redirectTo: (Uri uri, {bool replace = true}) async => redirects.add(uri),
      replaceHistoryPath: (_) {},
      aesCbcEncrypt: (Uint8List key, Uint8List iv, Uint8List data) async =>
          data,
      openExternalUri: (Uri uri, {bool newTab = true}) =>
          openedExternalUris.add(uri),
      pickAvatarFile: () async => nextPickedFile,
      readStorage: (String key) => storage[key],
      writeStorage: (String key, String value) => storage[key] = value,
    );

    return ProfileController.create(
      httpClient: mockHttp,
      platform: platform,
      settings: settings,
    );
  }
}

void main() {
  group('Auth-First loading and error states', () {
    testWidgets('shows loading state cleanly before profile response arrives', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final Completer<http.Response> profileCompleter =
          Completer<http.Response>();
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path == '/version.json') {
          return http.Response('', 404);
        }
        return profileCompleter.future;
      });

      final ProfileController controller = ProfileController.create(
        httpClient: mockHttp,
        platform: ProfileBrowserPlatform(
          readCookie: (_) => 'csrf-1',
          deleteCookie: (_) {},
          currentOrigin: () => 'https://profile.asodya.com',
          currentUri: () => Uri.parse('https://profile.asodya.com/'),
          redirectTo: (Uri _, {bool replace = true}) async {},
          replaceHistoryPath: (_) {},
          aesCbcEncrypt: (Uint8List _, Uint8List _, Uint8List data) async =>
              data,
        ),
      );

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pump();

      expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
      expect(find.text('Checking session...'), findsOneWidget);
      expect(find.byKey(AsodyaPortalAuthGate.signInButtonKey), findsOneWidget);

      profileCompleter.complete(
        http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'profile_retrieved',
              'text': 'ok',
            },
            'data': _baseProfileJson(),
          }),
          200,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
    });

    testWidgets('renders Option 2 error state with retry recovery into portal', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness(
        failFirstProfileWith503: true,
      );
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
      expect(find.byKey(AsodyaPortalAuthGate.errorBannerKey), findsOneWidget);
      expect(find.text('Profile service is restarting.'), findsOneWidget);

      await tester.tap(
        find.byKey(AsodyaPortalAuthGate.secondaryButtonKey),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('account_identity_card')),
        findsOneWidget,
      );
      expect(find.text('Account and Profile'), findsWidgets);
    });
  });

  group('AsodyaWorkspaceShell shortcuts, Admin gating, and responsive layouts', () {
    testWidgets('hides Admin shortcut for accessLevel != 1 and routes Support with ?app=profile', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness(
        accessLevel: 2,
        initialAvatarUrl: '/user/avatar/v1/u-501',
      );
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      // Verify proportional Annotations desktop sidebar + sidebarStatusCard + metrics.
      expect(
        tester.getSize(find.byKey(AsodyaWorkspaceShell.sidebarKey)).width,
        AsodyaWorkspaceShell.proportionalSidebarWidthFor(1440),
      );
      expect(
        find.byKey(AsodyaWorkspaceShell.sidebarStatusCardKey),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('profile_dashboard_metrics')),
        findsOneWidget,
      );

      // AS3.CHROME.MATRIX.01: desktop top bar is minimal 56px with zero chrome controls.
      expect(
        tester.getSize(find.byKey(AsodyaWorkspaceShell.topBarKey)).height,
        AsodyaSpacing.workspaceDesktopTopBarHeight,
      );
      expect(find.byKey(AsodyaWorkspaceShell.supportShortcutKey), findsNothing);
      expect(find.byKey(AsodyaWorkspaceShell.adminShortcutKey), findsNothing);

      // Expand bottom-left sidebar account panel inline to access shortcuts and theme.
      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
        findsOneWidget,
      );
      expect(find.byKey(AsodyaWorkspaceShell.supportShortcutKey), findsOneWidget);
      expect(find.byKey(AsodyaWorkspaceShell.adminShortcutKey), findsNothing);

      // Verify sidebar account trigger avatar targets strictly /user/avatar/v1/u-501.
      final AsodyaUserAvatar accountAvatar = tester.widget<AsodyaUserAvatar>(
        find.byType(AsodyaUserAvatar).first,
      );
      expect(
        accountAvatar.resolvedAvatarUri.toString(),
        'https://api.asodya.com/user/avatar/v1/u-501',
      );

      // Verify Support shortcut opens https://supports.asodya.com?app=profile.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.supportShortcutKey));
      await tester.pumpAndSettle();
      expect(
        harness.openedExternalUris.last.toString(),
        'https://supports.asodya.com?app=profile',
      );

      // Verify Rule 29 version stamp on sidebar and AsodyaFooter.
      final AsodyaVersionLabel sidebarVersion = tester.widget<AsodyaVersionLabel>(
        find.byKey(AsodyaWorkspaceShell.versionLabelKey),
      );
      expect(
        sidebarVersion.formattedText,
        'v1.2.0 \u00B7 2026-12-27 05:30:00 ICT',
      );

      final AsodyaVersionLabel footerVersion = tester.widget<AsodyaVersionLabel>(
        find.byKey(AsodyaFooter.versionLabelKey),
      );
      expect(
        footerVersion.formattedText,
        'v1.2.0 \u00B7 2026-12-27 05:30:00 ICT',
      );

      // Verify AS3.LAWS.v1 Archetype C open-canvas sections bounded <= 640px with zero decorative card stripes.
      final Size personalSectionSize = tester.getSize(
        find.byKey(const ValueKey<String>('account_personal_card')),
      );
      expect(personalSectionSize.width, lessThanOrEqualTo(640.0));
      expect(
        find.byKey(const ValueKey<String>('account_personal_card')),
        findsOneWidget,
      );
      expect(
        tester.widget<AsodyaCanvasSection>(
          find.byKey(const ValueKey<String>('account_personal_card')),
        ),
        isA<AsodyaCanvasSection>(),
      );
      expect(
        tester.widget<AsodyaCanvasSection>(
          find.byKey(const ValueKey<String>('account_identity_card')),
        ),
        isA<AsodyaCanvasSection>(),
      );
      expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
      expect(find.byKey(AsodyaMetricTile.accentStripeKey), findsNothing);

      // Verify sidebar inline theme toggle switches dark -> light and persists PATCH.
      await tester.tap(
        find.descendant(
          of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
          matching: find.byType(AsodyaThemeToggle),
        ),
      );
      await tester.pumpAndSettle();
      expect(harness.patchBodies.last, <String, dynamic>{
        'theme_mode': 'light',
      });
      final MaterialApp updatedApp = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(updatedApp.themeMode, ThemeMode.light);
    });

    testWidgets('shows Admin shortcut strictly when accessLevel == 1 and opens admin.asodya.com', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness(accessLevel: 1);
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(AsodyaWorkspaceShell.adminShortcutKey), findsOneWidget);
      expect(find.text('Administrator'), findsOneWidget);

      await tester.tap(find.byKey(AsodyaWorkspaceShell.adminShortcutKey));
      await tester.pumpAndSettle();

      expect(
        harness.openedExternalUris.last.toString(),
        'https://admin.asodya.com',
      );
    });

    testWidgets('adapts cleanly to Tablet Option A (300px drawer) and Mobile (288px drawer + bottom bar)', (
      WidgetTester tester,
    ) async {
      // Tablet viewport (600 - 1023px): strictly 2-element 56px top bar + 300px drawer.
      tester.view.physicalSize = const Size(768, 1024);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness();
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byKey(AsodyaWorkspaceShell.tabletRailKey), findsNothing);
      expect(
        tester.getSize(find.byKey(AsodyaWorkspaceShell.topBarKey)).height,
        AsodyaSpacing.mobileHeaderHeight,
      );
      expect(
        find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
        findsOneWidget,
      );

      await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(AsodyaWorkspaceShell.mobileDrawerKey)).width,
        AsodyaSpacing.tabletDrawerWidth,
      );
      await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerCloseKey));
      await tester.pumpAndSettle();

      // Mobile viewport (< 600px): 56px top bar + bottom bar + 288px drawer.
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();

      expect(
        find.byKey(AsodyaWorkspaceShell.mobileBottomBarKey),
        findsOneWidget,
      );
      expect(
        find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
        findsOneWidget,
      );

      await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(AsodyaWorkspaceShell.mobileDrawerKey)).width,
        AsodyaSpacing.mobileDrawerWidth,
      );
      await tester.tap(find.byKey(AsodyaWorkspaceShell.mobileDrawerCloseKey));
      await tester.pumpAndSettle();
    });
  });

  group('Account & Profile form editing, validation, save, and Carbon O11 guard', () {
    testWidgets('validates live, saves modified fields via PATCH /user/profile/v1/, and updates theme/minimal3d', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness();
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      // Enter invalid country code -> live inline validation error appears.
      await tester.enterText(
        find.byKey(const ValueKey<String>('field_country_code')),
        '123!',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('account_dirty_bar')),
        findsOneWidget,
      );
      expect(find.text('Must contain 2 to 8 letters.'), findsOneWidget);

      // Single primary Save CTA even when dirty warning banner is visible.
      final Iterable<AsodyaButton> primaryButtons = tester
          .widgetList<AsodyaButton>(find.byType(AsodyaButton))
          .where((AsodyaButton b) => b.variant == AsodyaButtonVariant.primary);
      expect(primaryButtons.length, 1);
      final AsodyaCard dirtyCard = tester.widget<AsodyaCard>(
        find.byKey(const ValueKey<String>('account_dirty_bar')),
      );
      expect(dirtyCard.accentEdge, AsodyaAccentEdge.left);

      // Fix country code, edit first name, city, theme mode, and minimal 3D mode.
      await tester.enterText(
        find.byKey(const ValueKey<String>('field_country_code')),
        'jp',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('field_first_name')),
        'Jordan',
      );
      await tester.enterText(
        find.byKey(const ValueKey<String>('field_city')),
        'Tokyo',
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('theme_mode_light')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('theme_mode_light')));
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('field_minimal_3d_mode')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('field_minimal_3d_mode')),
      );
      await tester.pumpAndSettle();

      // Save via dirty bar Save Changes button.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('account_dirty_save_button')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('account_dirty_save_button')),
      );
      await tester.pumpAndSettle();

      expect(harness.patchBodies.length, 1);
      expect(harness.patchBodies.single, <String, dynamic>{
        'first_name': 'Jordan',
        'city': 'Tokyo',
        'country_code': 'JP',
        'theme_mode': 'light',
        'minimal_3d_mode': true,
      });

      expect(
        find.byKey(const ValueKey<String>('portal_feedback_success')),
        findsOneWidget,
      );
      expect(find.text('profile_updated'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('account_dirty_bar')),
        findsNothing,
      );

      final MaterialApp app = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(app.themeMode, ThemeMode.light);
      expect(controller.effectiveMinimal3dMode, isTrue);
    });

    testWidgets('shows Carbon O11 unsaved changes modal when leaving dirty Account form', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness();
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('field_city')),
        'Chiang Mai',
      );
      await tester.pumpAndSettle();

      // Attempt to switch to Avatar section -> modal opens.
      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('avatar')));
      await tester.pumpAndSettle();

      expect(find.text('Unsaved changes'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('unsaved_discard_button')),
        findsOneWidget,
      );

      // Choose Discard -> navigates cleanly to Shared Avatar section.
      await tester.tap(
        find.byKey(const ValueKey<String>('unsaved_discard_button')),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('avatar_manager_card')),
        findsOneWidget,
      );
      expect(harness.patchBodies, isEmpty);
    });

    testWidgets('Carbon O11 modal Save Changes persists PATCH before switching section', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness();
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey<String>('field_postal_code')),
        '50200',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(AsodyaWorkspaceShell.navItemKey('legal')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('unsaved_save_button')),
      );
      await tester.pumpAndSettle();

      expect(harness.patchBodies.single, <String, dynamic>{
        'postal_code': '50200',
      });
      expect(
        find.byKey(const ValueKey<String>('legal_card_terms_of_service')),
        findsOneWidget,
      );
    });
  });

  group('Shared Avatar Manager upload, validation, remove, and cache busting', () {
    testWidgets('blocks invalid and oversized avatars client-side, uploads valid PNG, and removes with confirmation', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness();
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(
        ProfileApp(
          controller: controller,
          initialSection: ProfileSection.avatar,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('avatar_endpoint_url_text')),
        findsOneWidget,
      );
      expect(
        find.text('https://api.asodya.com/user/avatar/v1/u-501'),
        findsOneWidget,
      );

      // 1. Invalid file magic bytes -> client validation warning banner, 0 HTTP calls.
      harness.nextPickedFile = PickedBrowserFile(
        bytes: Uint8List.fromList('not-an-image'.codeUnits),
        fileName: 'bad.png',
        contentType: 'image/png',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('avatar_upload_button')),
      );
      await tester.pumpAndSettle();

      expect(harness.avatarPostCount, 0);
      expect(
        find.byKey(const ValueKey<String>('portal_feedback_validation')),
        findsOneWidget,
      );
      expect(find.text('unsupported_avatar_type'), findsOneWidget);

      // 2. Oversized file (> 5 MiB) -> client validation warning banner, 0 HTTP calls.
      final Uint8List oversized = Uint8List(ProfileSettings.maxAvatarBytes + 1);
      oversized.setRange(0, 8, _validPngBytes().sublist(0, 8));
      harness.nextPickedFile = PickedBrowserFile(
        bytes: oversized,
        fileName: 'huge.png',
        contentType: 'image/png',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('avatar_upload_button')),
      );
      await tester.pumpAndSettle();

      expect(harness.avatarPostCount, 0);
      expect(find.text('avatar_too_large'), findsOneWidget);

      // 3. Valid PNG -> POST /user/avatar/v1/, cache-busted ?v=1 across top bar and card.
      harness.nextPickedFile = PickedBrowserFile(
        bytes: _validPngBytes(),
        fileName: 'avatar.png',
        contentType: 'image/png',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('avatar_upload_button')),
      );
      await tester.pumpAndSettle();

      expect(harness.avatarPostCount, 1);
      expect(find.text('avatar_uploaded'), findsOneWidget);
      expect(controller.avatarVersion, 1);

      final AsodyaUserAvatar topBarAvatar = tester.widget<AsodyaUserAvatar>(
        find.byType(AsodyaUserAvatar).first,
      );
      expect(
        topBarAvatar.resolvedAvatarUri.toString(),
        'https://api.asodya.com/user/avatar/v1/u-501?v=1',
      );
      final AsodyaUserAvatar cardAvatar = tester.widget<AsodyaUserAvatar>(
        find.byKey(const ValueKey<String>('avatar_manager_live_1')),
      );
      expect(
        cardAvatar.resolvedAvatarUri.toString(),
        'https://api.asodya.com/user/avatar/v1/u-501?v=1',
      );

      // 4. Remove Avatar -> confirm modal -> DELETE /user/avatar/v1/ -> initials fallback.
      await tester.tap(
        find.byKey(const ValueKey<String>('avatar_remove_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Remove shared avatar?'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('remove_avatar_confirm')),
      );
      await tester.pumpAndSettle();

      expect(harness.avatarDeleteCount, 1);
      expect(find.text('avatar_removed'), findsOneWidget);
      expect(controller.profile?.hasAvatar, isFalse);
      expect(
        find.byKey(const ValueKey<String>('avatar_manager_initials_preview')),
        findsOneWidget,
      );
      final AsodyaUserAvatar topBarAfterDelete = tester.widget<AsodyaUserAvatar>(
        find.byType(AsodyaUserAvatar).first,
      );
      expect(
        topBarAfterDelete.resolvedAvatarUri.toString(),
        'https://api.asodya.com/user/avatar/v1/u-501?v=2',
      );
    });
  });

  group('Connected Apps & Quick Launch', () {
    testWidgets('displays connected_apps with locked AsodyaLogo icons and quick launch links', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness();
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(
        ProfileApp(
          controller: controller,
          initialSection: ProfileSection.apps,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('connected_app_card_tasks')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('connected_app_card_oryzelo')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('quick_launch_card_supports')),
        findsOneWidget,
      );

      // Verify launching Oryzelo opens https://oryzelo.asodya.com.
      await tester.tap(
        find.byKey(const ValueKey<String>('open_connected_app_oryzelo')),
      );
      await tester.pumpAndSettle();
      expect(
        harness.openedExternalUris.last.toString(),
        'https://oryzelo.asodya.com',
      );

      // Verify launching Tasks opens https://tasks.asodya.com.
      await tester.tap(
        find.byKey(const ValueKey<String>('open_connected_app_tasks')),
      );
      await tester.pumpAndSettle();
      expect(
        harness.openedExternalUris.last.toString(),
        'https://tasks.asodya.com',
      );

      // Verify Quick Launch Supports opens https://supports.asodya.com.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('quick_launch_open_supports')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('quick_launch_open_supports')),
      );
      await tester.pumpAndSettle();
      expect(
        harness.openedExternalUris.last.toString(),
        'https://supports.asodya.com',
      );
    });

    testWidgets('shows empty state with Quick Launch links when connected_apps is empty', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness(
        connectedApps: <Map<String, dynamic>>[],
      );
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(
        ProfileApp(
          controller: controller,
          initialSection: ProfileSection.apps,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey<String>('connected_apps_empty_state')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('quick_launch_card_oryzelo')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('quick_launch_card_tasks')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('quick_launch_card_supports')),
        findsOneWidget,
      );
    });
  });

  group('Legal & Privacy Consent', () {
    testWidgets('shows live legal status, accepts pending document, and links central asodya.com policies', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 1100);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final _PortalTestHarness harness = _PortalTestHarness(
        termsAccepted: false,
        privacyAccepted: true,
      );
      final ProfileController controller = harness.createController();

      await tester.pumpWidget(
        ProfileApp(
          controller: controller,
          initialSection: ProfileSection.legal,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 pending'), findsOneWidget);
      expect(find.text('2026-09-14'), findsWidgets);
      expect(
        find.byKey(const ValueKey<String>('legal_accept_terms_of_service')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('legal_accept_privacy_policy')),
        findsNothing,
      );

      // One-click accept Terms of Service.
      await tester.tap(
        find.byKey(const ValueKey<String>('legal_accept_terms_of_service')),
      );
      await tester.pumpAndSettle();

      expect(harness.acceptedLegalTypes, <String>['terms_of_service']);
      expect(find.text('All current'), findsOneWidget);
      expect(find.text('legal_accepted'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('legal_accept_terms_of_service')),
        findsNothing,
      );

      // Verify central asodya.com legal policy links.
      await tester.ensureVisible(
        find.byKey(const ValueKey<String>('legal_link_privacy')),
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('legal_link_privacy')),
      );
      await tester.tap(find.byKey(const ValueKey<String>('legal_link_terms')));
      await tester.tap(
        find.byKey(const ValueKey<String>('legal_link_consent')),
      );
      await tester.pumpAndSettle();

      expect(
        harness.openedExternalUris.map((Uri u) => u.toString()).toList(),
        <String>[
          'https://asodya.com/privacy-policy',
          'https://asodya.com/terms-of-service',
          'https://asodya.com/consent',
        ],
      );
    });
  });

  group('Asodya v3 codebase hygiene invariants', () {
    test('enforces zero em/en dashes, zero emoji, zero orange brand color, and zero /apps/profile runtime routes in lib/', () {
      final RegExp emojiPattern = RegExp(
        r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
        unicode: true,
      );
      final Directory libDir = Directory('lib');

      for (final FileSystemEntity entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) {
          continue;
        }
        final String source = entity.readAsStringSync();
        expect(
          source.contains('\u2014'),
          isFalse,
          reason: '${entity.path} must not contain em dashes',
        );
        expect(
          source.contains('\u2013'),
          isFalse,
          reason: '${entity.path} must not contain en dashes',
        );
        expect(
          emojiPattern.hasMatch(source),
          isFalse,
          reason: '${entity.path} must not contain emoji (Rule 30)',
        );
        expect(
          source.contains('Colors.orange'),
          isFalse,
          reason: '${entity.path} must not use Orange as a brand color',
        );
        expect(
          source.contains('192.168.'),
          isFalse,
          reason: '${entity.path} must not contain private LAN IPs (Rule 19)',
        );
        if (!entity.path.endsWith('core/settings.dart')) {
          expect(
            source.contains("'/apps/profile"),
            isFalse,
            reason: '${entity.path} must never construct /apps/profile/ routes',
          );
          expect(
            source.contains('"/apps/profile'),
            isFalse,
            reason: '${entity.path} must never construct /apps/profile/ routes',
          );
        }
      }
    });

    test('web/index.html declares responsive mobile viewport meta tag with viewport-fit=cover', () {
      final String html = File('web/index.html').readAsStringSync();
      expect(
        html,
        contains(
          '<meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover">',
        ),
      );
    });
  });

  group('Versioned avatar_url persistence and Annotations dashboard responsiveness', () {
    testWidgets(
      'preserves backend ?v=<avatar_reference> across bootstrap and updates immediately on upload',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        String? serverAvatarRef = '77e7478b0afc47688c86fd9a09f89c37';
        String? serverAvatarUrl =
            '/user/avatar/v1/u-501?v=77e7478b0afc47688c86fd9a09f89c37';

        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/version.json') {
            return http.Response('', 404);
          }
          if (request.method == 'GET' &&
              request.url.path == '/user/profile/v1/') {
            final Map<String, dynamic> data = _baseProfileJson(
              avatarUrl: serverAvatarUrl,
            );
            data['avatar_reference'] = serverAvatarRef;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'profile_retrieved',
                  'text': 'ok',
                },
                'data': data,
              }),
              200,
            );
          }
          if (request.method == 'POST' &&
              request.url.path == '/user/avatar/v1/') {
            serverAvatarRef = '99aa11bb22cc33dd44ee55ff66778899';
            serverAvatarUrl =
                '/user/avatar/v1/u-501?v=99aa11bb22cc33dd44ee55ff66778899';
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'avatar_uploaded',
                  'text': 'ok',
                },
                'data': <String, dynamic>{
                  'user_uuid_id': 'u-501',
                  'avatar_reference': serverAvatarRef,
                  'avatar_url': serverAvatarUrl,
                  'content_type': 'image/png',
                  'size_bytes': request.bodyBytes.length,
                  'updated_at': '2026-12-27T02:00:00Z',
                },
              }),
              201,
            );
          }
          if (request.method == 'GET' &&
              request.url.path == '/apps/domain/v1/legal/status') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'ok',
                'data': <String, dynamic>{
                  'terms_of_service': <String, dynamic>{
                    'accepted': true,
                    'version': '2026-09-14',
                    'accepted_at': '2026-10-01T00:00:00Z',
                    'current_version': '2026-09-14',
                  },
                  'privacy_policy': <String, dynamic>{
                    'accepted': true,
                    'version': '2026-09-14',
                    'accepted_at': '2026-10-01T00:00:00Z',
                    'current_version': '2026-09-14',
                  },
                },
              }),
              200,
            );
          }
          return http.Response('Unexpected', 500);
        });

        final ProfileController controller = ProfileController.create(
          httpClient: mockHttp,
          platform: ProfileBrowserPlatform(
            readCookie: (_) => 'csrf-1',
            deleteCookie: (_) {},
            currentOrigin: () => 'https://profile.asodya.com',
            currentUri: () => Uri.parse('https://profile.asodya.com/'),
            redirectTo: (Uri _, {bool replace = true}) async {},
            replaceHistoryPath: (_) {},
            aesCbcEncrypt: (Uint8List _, Uint8List _, Uint8List data) async =>
                data,
            pickAvatarFile: () async => PickedBrowserFile(
              bytes: _validPngBytes(),
              fileName: 'new.png',
              contentType: 'image/png',
            ),
          ),
        );

        await tester.pumpWidget(
          ProfileApp(
            controller: controller,
            initialSection: ProfileSection.avatar,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          controller.currentAvatarUri.toString(),
          'https://api.asodya.com/user/avatar/v1/u-501?v=77e7478b0afc47688c86fd9a09f89c37',
        );
        expect(
          tester
              .widget<AsodyaUserAvatar>(find.byType(AsodyaUserAvatar).first)
              .resolvedAvatarUri
              .toString(),
          'https://api.asodya.com/user/avatar/v1/u-501?v=77e7478b0afc47688c86fd9a09f89c37',
        );

        await tester.tap(
          find.byKey(const ValueKey<String>('avatar_upload_button')),
        );
        await tester.pumpAndSettle();

        expect(
          controller.currentAvatarUri.toString(),
          'https://api.asodya.com/user/avatar/v1/u-501?v=99aa11bb22cc33dd44ee55ff66778899',
        );
        expect(
          tester
              .widget<AsodyaUserAvatar>(find.byType(AsodyaUserAvatar).first)
              .resolvedAvatarUri
              .toString(),
          'https://api.asodya.com/user/avatar/v1/u-501?v=99aa11bb22cc33dd44ee55ff66778899',
        );
        expect(
          tester
              .widget<AsodyaUserAvatar>(
                find.byKey(const ValueKey<String>('avatar_manager_live_1')),
              )
              .resolvedAvatarUri
              .toString(),
          'https://api.asodya.com/user/avatar/v1/u-501?v=99aa11bb22cc33dd44ee55ff66778899',
        );
      },
    );

    for (final String theme in <String>['light', 'dark']) {
      for (final double width in <double>[320, 390, 768, 1280, 1440]) {
        testWidgets(
          'Annotations dashboard renders without overflow at ${width.toInt()}px in $theme mode',
          (WidgetTester tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            final _PortalTestHarness harness = _PortalTestHarness();
            harness.profileState['theme_mode'] = theme;
            final ProfileController controller = harness.createController();

            await tester.pumpWidget(ProfileApp(controller: controller));
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(
              find.byKey(const ValueKey<String>('profile_dashboard_metrics')),
              findsOneWidget,
            );

            if (width >= 1024) {
              expect(
                tester.getSize(find.byKey(AsodyaWorkspaceShell.sidebarKey)).width,
                AsodyaWorkspaceShell.proportionalSidebarWidthFor(width),
              );
              expect(
                find.byKey(AsodyaWorkspaceShell.sidebarStatusCardKey),
                findsOneWidget,
              );
            } else {
              expect(
                tester.getSize(
                  find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
                ),
                const Size(44, 44),
              );
              await tester.tap(
                find.byKey(AsodyaWorkspaceShell.mobileDrawerButtonKey),
              );
              await tester.pumpAndSettle();
              expect(
                find.byKey(AsodyaWorkspaceShell.mobileDrawerKey),
                findsOneWidget,
              );
              expect(
                find.byKey(AsodyaWorkspaceShell.drawerStatusCardKey),
                findsOneWidget,
              );
              expect(tester.takeException(), isNull);
              await tester.tap(
                find.byKey(AsodyaWorkspaceShell.mobileDrawerCloseKey),
              );
              await tester.pumpAndSettle();
            }
          },
        );
      }
    }
    for (final ProfileSection section in ProfileSection.values) {
      for (final Size viewport in const <Size>[
        Size(390, 844),
        Size(1440, 900),
      ]) {
        testWidgets(
          'AS3.LAWS.v1 compliance: ${section.name} renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} with zero decorative stripes',
          (WidgetTester tester) async {
            tester.view.physicalSize = viewport;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            final _PortalTestHarness harness = _PortalTestHarness();
            final ProfileController controller = harness.createController();

            await tester.pumpWidget(
              ProfileApp(controller: controller, initialSection: section),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
            expect(find.byKey(AsodyaMetricTile.accentStripeKey), findsNothing);
            expect(find.byKey(AsodyaHairlineRow.accentStripeKey), findsNothing);
          },
        );
      }
    }

    for (final Size viewport in const <Size>[
      Size(320, 640),
      Size(390, 844),
      Size(768, 1024),
      Size(1440, 900),
    ]) {
      testWidgets(
        'AsodyaPortalAuthGate renders cleanly at ${viewport.width.toInt()}x${viewport.height.toInt()} without overflow or auto-redirect',
        (WidgetTester tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final List<Uri> redirects = <Uri>[];
          final ProfileController controller = ProfileController.create(
            httpClient: MockClient((http.Request request) async {
              if (request.url.path == '/version.json') {
                return http.Response('', 404);
              }
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'message': <String, dynamic>{
                    'code': 'authentication_required',
                    'text': 'Authentication required.',
                  },
                  'data': null,
                }),
                401,
              );
            }),
            platform: ProfileBrowserPlatform(
              readCookie: (_) => null,
              deleteCookie: (_) {},
              currentOrigin: () => 'https://profile.asodya.com',
              currentUri: () => Uri.parse('https://profile.asodya.com/'),
              redirectTo: (Uri uri, {bool replace = true}) async =>
                  redirects.add(uri),
              replaceHistoryPath: (_) {},
              aesCbcEncrypt: (Uint8List _, Uint8List _, Uint8List data) async =>
                  data,
            ),
          );

          await tester.pumpWidget(ProfileApp(controller: controller));
          await tester.pumpAndSettle();

          expect(tester.takeException(), isNull);
          expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
          expect(redirects, isEmpty);
          if (viewport.width >= 1024) {
            expect(
              tester.getSize(find.byKey(AsodyaPortalAuthGate.topBarKey)).height,
              AsodyaSpacing.publicDesktopTopBarHeight,
            );
            expect(find.byType(AsodyaThemeToggle), findsOneWidget);
            expect(find.byType(AsodyaLanguageSelector), findsOneWidget);
            expect(
              find.byKey(AsodyaPortalAuthGate.mobileMenuButtonKey),
              findsNothing,
            );
          } else {
            expect(
              tester.getSize(find.byKey(AsodyaPortalAuthGate.topBarKey)).height,
              AsodyaSpacing.mobileHeaderHeight,
            );
            expect(
              find.byKey(AsodyaPortalAuthGate.mobileMenuButtonKey),
              findsOneWidget,
            );
          }
        },
      );
    }

    testWidgets(
      'switches EN / PT / TH languages cleanly across auth gate and portal and persists selection',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final _PortalTestHarness harness = _PortalTestHarness();
        final ProfileController portalController = harness.createController();

        await tester.pumpWidget(ProfileApp(controller: portalController));
        await tester.pumpAndSettle();

        expect(find.text('Account and Profile'), findsWidgets);

        await tester.tap(
          find.byKey(AsodyaWorkspaceShell.sidebarAccountTriggerKey),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.descendant(
            of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
            matching: find.text('PT'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Conta e Perfil'), findsWidgets);
        expect(harness.storage[ProfileController.languageStorageKey], 'pt');

        await tester.tap(
          find.descendant(
            of: find.byKey(AsodyaWorkspaceShell.sidebarAccountPanelKey),
            matching: find.text('TH'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('บัญชีและโปรไฟล์'), findsWidgets);
        expect(harness.storage[ProfileController.languageStorageKey], 'th');

        // New controller initialized from persisted storage renders Thai gate immediately.
        final ProfileController gateController = ProfileController.create(
          httpClient: MockClient((http.Request request) async {
            if (request.url.path == '/version.json') {
              return http.Response('', 404);
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'authentication_required',
                  'text': 'Authentication required.',
                },
                'data': null,
              }),
              401,
            );
          }),
          platform: ProfileBrowserPlatform(
            readCookie: (_) => null,
            deleteCookie: (_) {},
            currentOrigin: () => 'https://profile.asodya.com',
            currentUri: () => Uri.parse('https://profile.asodya.com/'),
            redirectTo: (Uri _, {bool replace = true}) async {},
            replaceHistoryPath: (_) {},
            aesCbcEncrypt: (Uint8List _, Uint8List _, Uint8List data) async =>
                data,
            readStorage: (String key) => harness.storage[key],
            writeStorage: (String key, String value) =>
                harness.storage[key] = value,
          ),
        );

        await tester.pumpWidget(
          ProfileApp(
            key: const ValueKey<String>('gate_reload_app'),
            controller: gateController,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('บัญชี Asodya ของคุณ'), findsOneWidget);
      },
    );

    test('enforces transparent WebP gate assets and plain user-facing copy hygiene', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec.contains('.jpg'), isFalse);
      expect(pubspec.contains('.jpeg'), isFalse);
      expect(pubspec.contains('c1_02_focus_laptop_light.webp'), isTrue);
      expect(pubspec.contains('c1_02_focus_laptop_dark.webp'), isTrue);

      for (final String assetPath in <String>[
        'lib/presentation/frontend/assets/scenes/c1_02_focus_laptop_light.webp',
        'lib/presentation/frontend/assets/scenes/c1_02_focus_laptop_dark.webp',
      ]) {
        final File asset = File(assetPath);
        expect(asset.existsSync(), isTrue, reason: 'Missing $assetPath');
        final List<int> bytes = asset.readAsBytesSync();
        expect(
          String.fromCharCodes(bytes.take(4)),
          'RIFF',
          reason: '$assetPath must be WebP RIFF container',
        );
        expect(
          String.fromCharCodes(bytes.skip(8).take(4)),
          'WEBP',
          reason: '$assetPath must be WebP',
        );
      }

      for (final FileSystemEntity entity in Directory('lib').listSync(
        recursive: true,
      )) {
        if (entity is File) {
          expect(
            entity.path.endsWith('.jpg') || entity.path.endsWith('.jpeg'),
            isFalse,
            reason: 'Opaque JPEG asset forbidden: ${entity.path}',
          );
          if (entity.path.endsWith('.dart')) {
            final String source = entity.readAsStringSync();
            expect(source.contains('access_level =='), isFalse);
            expect(source.contains('Postgres'), isFalse);
            expect(source.contains('Supabase'), isFalse);
          }
        }
      }
    });
  });
}
