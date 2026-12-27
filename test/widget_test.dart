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
import 'package:profile/domain/models/auth_session.dart';
import 'package:profile/domain/models/avatar_models.dart';
import 'package:profile/domain/models/legal_consent_status.dart';
import 'package:profile/domain/models/user_profile.dart';
import 'package:profile/domain/services/profile_controller.dart';

Uint8List _validPng() => Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D,
]);

Map<String, dynamic> _profilePayload({
  String themeMode = 'dark',
  bool minimal3d = false,
  String? avatarUrl,
}) => <String, dynamic>{
  'user_uuid_id': 'u-501',
  'email': 'alex@asodya.com',
  'username': 'alex',
  'first_name': 'Alex',
  'last_name': 'Costa',
  'phone_number': '+66 80-000-0000',
  'access_level': 2,
  'is_active': true,
  'last_login': '2026-12-26T12:00:00Z',
  'date_joined': '2026-02-01T00:00:00Z',
  'avatar_reference': avatarUrl == null ? null : 'fsm:profile/u-501.png',
  'avatar_url': avatarUrl,
  'bio': 'Software engineer',
  'address_line': null,
  'city': 'Bangkok',
  'state_region': null,
  'postal_code': null,
  'country_code': 'TH',
  'timezone': 'Asia/Bangkok',
  'locale': 'en',
  'theme_mode': themeMode,
  'minimal_3d_mode': minimal3d,
  'updated_at': '2026-12-26T20:00:00Z',
  'connected_apps': <Map<String, dynamic>>[
    <String, dynamic>{
      'app_id': 'tasks',
      'name': 'Tasks',
      'is_active': true,
      'origin': 'https://tasks.asodya.com',
      'has_activity': true,
      'session_count': 4,
      'last_seen_at': '2026-12-26T19:00:00Z',
    },
  ],
};

ProfileBrowserPlatform _fakePlatform({
  required Map<String, String> cookies,
  required List<Uri> redirects,
  required List<String> historyReplacements,
  Uri? currentUri,
}) {
  return ProfileBrowserPlatform(
    readCookie: (String name) => cookies[name],
    deleteCookie: cookies.remove,
    currentOrigin: () => 'https://profile.asodya.com',
    currentUri: () => currentUri ?? Uri.parse('https://profile.asodya.com/'),
    redirectTo: (Uri uri, {bool replace = true}) async => redirects.add(uri),
    replaceHistoryPath: historyReplacements.add,
    aesCbcEncrypt: (Uint8List key, Uint8List iv, Uint8List data) async => data,
  );
}

void main() {
  const ProfileSettings settings = ProfileSettings(developmentMode: false);

  group('ProfileController end-to-end state flows', () {
    test('bootstraps /sync exchange token, profile, legal consent, and version.json', () async {
      final Map<String, String> cookies = <String, String>{'csrf': 'csrf-1'};
      final List<Uri> redirects = <Uri>[];
      final List<String> history = <String>[];

      final MockClient mockHttp = MockClient((http.Request request) async {
        expect(request.url.path.contains('/apps/profile'), isFalse);

        if (request.url.path == '/version.json') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'app_name': 'profile',
              'version': '1.4.0',
              'build_number': '9',
              'package_name': 'com.asodya.profile',
              'deployed_at': '2026-12-27T04:00:00+07:00',
            }),
            200,
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/apps/api/v1/exchange') {
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'Success', 'data': null}),
            200,
          );
        }
        if (request.method == 'GET' && request.url.path == '/user/profile/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': _profilePayload(themeMode: 'dark', minimal3d: true),
            }),
            200,
          );
        }
        if (request.method == 'PATCH' && request.url.path == '/user/profile/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_updated',
                'text': 'User profile updated successfully.',
              },
              'data': _profilePayload(themeMode: 'light', minimal3d: false),
            }),
            200,
          );
        }
        if (request.method == 'POST' && request.url.path == '/user/avatar/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'avatar_uploaded',
                'text': 'Avatar uploaded successfully.',
              },
              'data': <String, dynamic>{
                'user_uuid_id': 'u-501',
                'avatar_reference': 'fsm:profile/u-501/avatar.png',
                'avatar_url': '/user/avatar/v1/u-501',
                'content_type': 'image/png',
                'size_bytes': 12,
                'updated_at': '2026-12-26T20:30:00Z',
              },
            }),
            201,
          );
        }
        if (request.method == 'DELETE' && request.url.path == '/user/avatar/v1/') {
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
              'data': <String, dynamic>{
                'terms_of_service': <String, dynamic>{
                  'accepted': false,
                  'version': null,
                  'accepted_at': null,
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
        if (request.method == 'POST' &&
            request.url.path == '/apps/domain/v1/legal/accept') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Accepted',
              'data': <String, dynamic>{
                'accepted': true,
                'version': '2026-09-14',
                'accepted_at': '2026-12-26T20:31:00Z',
                'current_version': '2026-09-14',
              },
            }),
            200,
          );
        }
        if (request.method == 'POST' &&
            request.url.path == '/user/sync/v1/log-out') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Logged out successfully.',
              'data': null,
            }),
            200,
          );
        }
        return http.Response('Unexpected ${request.method} ${request.url}', 500);
      });

      final ProfileController controller = ProfileController.create(
        httpClient: mockHttp,
        platform: _fakePlatform(
          cookies: cookies,
          redirects: redirects,
          historyReplacements: history,
          currentUri: Uri.parse(
            'https://profile.asodya.com/sync?auth_exchange_token=one-time-tok',
          ),
        ),
        settings: settings,
      );

      await controller.bootstrap();

      expect(history, <String>['/']);
      expect(controller.session.status, AuthSessionStatus.authenticated);
      expect(controller.profile?.displayName, 'Alex Costa');
      expect(controller.effectiveThemeMode, ProfileThemeMode.dark);
      expect(controller.effectiveMinimal3dMode, isTrue);
      expect(controller.legalStatus?.allAccepted, isFalse);

      // Client-side validation failure sets validationErrors without mutating state.
      final bool invalidOk = await controller.updateProfile(
        const UserProfilePatch(themeMode: PatchField<String>.value('orange')),
      );
      expect(invalidOk, isFalse);
      expect(controller.validationErrors.single.field, 'theme_mode');

      // Valid patch updates theme mode and minimal 3D preference.
      final bool validOk = await controller.updateProfile(
        const UserProfilePatch(
          themeMode: PatchField<String>.value('light'),
          minimal3dMode: PatchField<bool>.value(false),
        ),
      );
      expect(validOk, isTrue);
      expect(controller.effectiveThemeMode, ProfileThemeMode.light);
      expect(controller.effectiveMinimal3dMode, isFalse);

      // Avatar upload updates profile reference, URL, and cache-buster.
      final AvatarUploadResult? uploadResult = await controller.uploadAvatar(
        AvatarUploadPayload(bytes: _validPng(), fileName: 'me.png'),
      );
      expect(uploadResult, isNotNull);
      expect(controller.profile?.hasAvatar, isTrue);
      expect(controller.avatarVersion, 1);
      expect(
        controller.currentAvatarUri.toString(),
        'https://api.asodya.com/user/avatar/v1/u-501?v=1',
      );

      // Avatar delete clears avatar state.
      final AvatarDeleteResult? deleteResult = await controller.deleteAvatar();
      expect(deleteResult?.removed, isTrue);
      expect(controller.profile?.hasAvatar, isFalse);
      expect(controller.currentAvatarUri, isNull);
      expect(controller.avatarVersion, 2);

      // Accept legal document updates legalStatus immutably.
      final LegalDocumentConsent? accepted = await controller
          .acceptLegalDocument(LegalDocumentType.termsOfService);
      expect(accepted?.accepted, isTrue);
      expect(controller.legalStatus?.allAccepted, isTrue);

      // Sign out clears session, deletes CSRF cookie, and redirects with encrypted app_context.
      await controller.signOut();
      expect(controller.session.isUnauthenticated, isTrue);
      expect(controller.profile, isNull);
      expect(cookies.containsKey('csrf'), isFalse);
      expect(redirects.last.origin, 'https://auth.asodya.com');
      expect(redirects.last.path, '/login');
      expect(redirects.last.queryParameters['app_context'], isNotEmpty);
    });

    test('never auto-redirects unauthenticated visitors and only redirects with encrypted app_context on explicit signIn', () async {
      final List<Uri> redirects = <Uri>[];
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path == '/version.json') {
          return http.Response('Not Found', 404);
        }
        if (request.url.path == '/user/profile/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'authentication_required',
                'text': 'Authentication is required.',
              },
              'data': null,
            }),
            401,
          );
        }
        return http.Response('', 500);
      });

      final ProfileController controller = ProfileController.create(
        httpClient: mockHttp,
        platform: _fakePlatform(
          cookies: <String, String>{},
          redirects: redirects,
          historyReplacements: <String>[],
        ),
        settings: settings,
      );

      expect(controller.autoRedirectOnUnauthenticated, isFalse);
      await controller.bootstrap();
      expect(controller.session.isUnauthenticated, isTrue);
      expect(redirects, isEmpty);

      final Uri loginUri = await controller.signIn();
      expect(redirects, <Uri>[loginUri]);
      expect(loginUri.origin, 'https://auth.asodya.com');
      expect(loginUri.path, '/login');
      expect(loginUri.queryParameters['app_context'], isNotEmpty);
    });
  });

  group('ProfileApp Auth-First widget bootstrap', () {
    testWidgets('renders authenticated portal wired to AsodyaWorkspaceShell, original logo, and Rule 29 version stamp', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path == '/version.json') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'app_name': 'profile',
              'version': '1.0.0',
              'build_number': '1',
              'package_name': 'com.asodya.profile',
              'deployed_at': '2026-12-27T04:00:00+07:00',
            }),
            200,
          );
        }
        if (request.url.path == '/user/profile/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': _profilePayload(avatarUrl: '/user/avatar/v1/u-501'),
            }),
            200,
          );
        }
        if (request.url.path == '/apps/domain/v1/legal/status') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Legal acceptance status retrieved',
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
        return http.Response('', 404);
      });

      final ProfileController controller = ProfileController.create(
        httpClient: mockHttp,
        platform: _fakePlatform(
          cookies: <String, String>{'csrf': 'csrf-widget'},
          redirects: <Uri>[],
          historyReplacements: <String>[],
        ),
        settings: settings,
      );

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      expect(find.text('Profile'), findsWidgets);
      expect(find.textContaining('Asodya Profile'), findsNothing);
      expect(find.text('Alex Costa'), findsWidgets);
      expect(find.text('alex@asodya.com'), findsWidgets);
      expect(find.text('Avatar active'), findsOneWidget);

      final MaterialApp app = tester.widget<MaterialApp>(
        find.byType(MaterialApp),
      );
      expect(app.themeMode, ThemeMode.dark);

      final AsodyaLogo logo = tester.widget<AsodyaLogo>(
        find.byType(AsodyaLogo).first,
      );
      expect(logo.app, AsodyaAppId.profile);
      expect(logo.resolvedAssetPath, AsodyaAppId.mainLogoAsset);

      final AsodyaVersionLabel sidebarVersion = tester.widget<AsodyaVersionLabel>(
        find.byKey(AsodyaWorkspaceShell.versionLabelKey),
      );
      expect(
        sidebarVersion.formattedText,
        'v1.0.0 \u00B7 2026-12-27 04:00:00 ICT',
      );
    });

    testWidgets('renders calm AsodyaPortalAuthGate without auto-redirect and redirects with encrypted app_context on tap', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      expect(Directory('assets').existsSync(), isFalse);

      final List<Uri> redirects = <Uri>[];
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.url.path == '/version.json') {
          return http.Response('', 404);
        }
        return http.Response(
          jsonEncode(<String, dynamic>{
            'message': <String, dynamic>{
              'code': 'authentication_required',
              'text': 'Authentication is required.',
            },
            'data': null,
          }),
          401,
        );
      });

      final ProfileController controller = ProfileController.create(
        httpClient: mockHttp,
        platform: _fakePlatform(
          cookies: <String, String>{},
          redirects: redirects,
          historyReplacements: <String>[],
        ),
        settings: settings,
      );

      await tester.pumpWidget(ProfileApp(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);
      expect(find.text('Your Asodya Account'), findsOneWidget);
      expect(find.byKey(AsodyaPortalAuthGate.signInButtonKey), findsOneWidget);
      expect(find.byKey(AsodyaPortalAuthGate.visualSlotKey), findsOneWidget);
      expect(find.byType(AsodyaThemeToggle), findsOneWidget);
      expect(find.byKey(AsodyaCard.accentStripeKey), findsNothing);
      expect(redirects, isEmpty);

      final AsodyaVersionLabel gateVersion = tester.widget<AsodyaVersionLabel>(
        find.byKey(AsodyaFooter.versionLabelKey),
      );
      expect(
        gateVersion.formattedText,
        matches(RegExp(r'^v\d+\.\d+\.\d+ \u00B7 \d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} ICT$')),
      );

      // Tapping AsodyaThemeToggle previews Dark/Light mode on the gate without network errors.
      await tester.tap(find.byType(AsodyaThemeToggle));
      await tester.pumpAndSettle();
      expect(find.byType(AsodyaPortalAuthGate), findsOneWidget);

      // Only clicking Sign In initiates SSO with encrypted app_context.
      await tester.tap(find.byKey(AsodyaPortalAuthGate.signInButtonKey));
      await tester.pumpAndSettle();
      expect(redirects, hasLength(1));
      expect(redirects.single.origin, 'https://auth.asodya.com');
      expect(redirects.single.path, '/login');
      expect(redirects.single.queryParameters['app_context'], isNotEmpty);
    });

    testWidgets(
      'preserves launchUri /sync?auth_exchange_token and redeems POST /apps/api/v1/exchange even if browser URI is rewritten to /',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final List<Map<String, dynamic>> exchangeBodies =
            <Map<String, dynamic>>[];
        final List<String> historyReplacements = <String>[];
        bool exchanged = false;

        final MockClient mockHttp = MockClient((http.Request request) async {
          if (request.url.path == '/version.json') {
            return http.Response('', 404);
          }
          if (request.method == 'POST' &&
              request.url.path == '/apps/api/v1/exchange') {
            exchangeBodies.add(
              jsonDecode(request.body) as Map<String, dynamic>,
            );
            exchanged = true;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': 'Success',
                'data': null,
              }),
              200,
            );
          }
          if (request.method == 'GET' &&
              request.url.path == '/user/profile/v1/') {
            if (!exchanged) {
              return http.Response(
                jsonEncode(<String, dynamic>{
                  'message': <String, dynamic>{
                    'code': 'authentication_required',
                    'text': 'Auth required.',
                  },
                  'data': null,
                }),
                401,
              );
            }
            return http.Response(
              jsonEncode(<String, dynamic>{
                'message': <String, dynamic>{
                  'code': 'profile_retrieved',
                  'text': 'ok',
                },
                'data': _profilePayload(),
              }),
              200,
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
          return http.Response('', 500);
        });

        final ProfileController controller = ProfileController.create(
          httpClient: mockHttp,
          platform: _fakePlatform(
            cookies: <String, String>{'csrf': 'csrf-sync'},
            redirects: <Uri>[],
            historyReplacements: historyReplacements,
            // Simulated browser URI already stripped back to '/' before bootstrap.
            currentUri: Uri.parse('https://profile.asodya.com/'),
          ),
          settings: settings,
        );

        await tester.pumpWidget(
          ProfileApp(
            controller: controller,
            launchUri: Uri.parse(
              'https://profile.asodya.com/sync?auth_exchange_token=tok_123',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(exchangeBodies, <Map<String, dynamic>>[
          <String, dynamic>{
            'auth_exchange_token': 'tok_123',
            'app': 'profile',
          },
        ]);
        expect(historyReplacements, <String>['/']);
        expect(find.byType(AsodyaWorkspaceShell), findsOneWidget);
      },
    );
  });
}
