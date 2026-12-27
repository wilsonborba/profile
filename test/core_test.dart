import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:profile/core/logs.dart';
import 'package:profile/core/settings.dart';
import 'package:profile/core/utils/api_envelope.dart';
import 'package:profile/core/utils/version_loader.dart';
import 'package:profile/dal/remote/version_loader.dart';

void main() {
  group('ProfileSettings and endpoint path invariants', () {
    test('configures canonical production Asodya web URLs', () {
      const ProfileSettings settings = ProfileSettings(developmentMode: false);

      expect(settings.apiBaseUrl, 'https://api.asodya.com');
      expect(settings.profileBaseUrl, 'https://profile.asodya.com');
      expect(settings.authBaseUrl, 'https://auth.asodya.com');
      expect(settings.supportsBaseUrl, 'https://supports.asodya.com');
      expect(settings.asodyaBaseUrl, 'https://asodya.com');
      expect(ProfileSettings.appSlug, 'profile');
      expect(ProfileSettings.appName, 'Profile');
      expect(ProfileSettings.appName.startsWith('Asodya '), isFalse);
      expect(ProfileSettings.cookieDomainProd, '.asodya.com');
      expect(settings.contactUri.toString(), 'https://supports.asodya.com');
      expect(
        settings.privacyPolicyUri.toString(),
        'https://asodya.com/privacy-policy',
      );
      expect(
        settings.termsOfServiceUri.toString(),
        'https://asodya.com/terms-of-service',
      );
      expect(settings.appContextKey, ProfileSettings.defaultAppContextKey);
      expect(settings.appContextKey, isNotEmpty);
      expect(base64Url.decode(settings.appContextKey).length, 32);
    });

    test('never constructs /apps/profile/ and keeps profile and avatar routes under /user/', () {
      const ProfileSettings settings = ProfileSettings(developmentMode: false);

      for (final String path in ProfileApiPaths.allStaticEndpointPaths) {
        expect(
          path.contains('/apps/profile'),
          isFalse,
          reason: 'Endpoint $path must never use /apps/profile/',
        );
      }

      for (final String path in ProfileApiPaths.userEndpointPaths) {
        expect(
          path.startsWith('/user/'),
          isTrue,
          reason: 'User endpoint $path must live strictly under /user/',
        );
      }

      final String avatarById = ProfileApiPaths.userAvatarById('user-uuid-123');
      expect(avatarById, '/user/avatar/v1/user-uuid-123');
      expect(avatarById.startsWith('/user/'), isTrue);
      expect(avatarById.contains('/apps/profile'), isFalse);

      expect(
        () => settings.resolveGatewayUri('/apps/profile/v1/'),
        throwsArgumentError,
      );
      expect(
        () => settings.resolveGatewayUri('/apps/profile/v1/avatar'),
        throwsArgumentError,
      );
      expect(
        () => settings.resolveGatewayUri('/APPS/PROFILE/v1/'),
        throwsArgumentError,
      );
      expect(
        () => settings.resolveGatewayUri('/Apps/Profile/v1/avatar'),
        throwsArgumentError,
      );
    });

    test('enforces DDD layer boundaries and public-repo hygiene in core and domain', () {
      final List<String> forbiddenImports = <String>[
        'package:flutter/material.dart',
        'package:flutter/widgets.dart',
        'package:asodya_ui/',
      ];
      for (final String dirPath in <String>['lib/core', 'lib/domain']) {
        final Directory dir = Directory(dirPath);
        for (final FileSystemEntity entity in dir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) {
            continue;
          }
          final String content = entity.readAsStringSync();
          for (final String banned in forbiddenImports) {
            expect(
              content.contains(banned),
              isFalse,
              reason: '${entity.path} must not import $banned',
            );
          }
          expect(
            content.contains('192.168.'),
            isFalse,
            reason: '${entity.path} must not contain private LAN IPs',
          );
          if (dirPath == 'lib/core') {
            expect(
              content.contains('package:http/'),
              isFalse,
              reason: '${entity.path} must not perform remote HTTP I/O in core/',
            );
          }
        }
      }
    });
  });

  group('ApiEnvelope (Rule 28 Option 2)', () {
    test('parses structured Option 2 success envelope', () {
      final ApiEnvelope<Map<String, dynamic>> envelope =
          ApiEnvelope.parse<Map<String, dynamic>>(
            statusCode: 200,
            rawBody: jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': <String, dynamic>{'user_uuid_id': 'u-1'},
            }),
            decodeData: (Object? raw) => raw as Map<String, dynamic>,
          );

      expect(envelope.isSuccess, isTrue);
      expect(envelope.message.code, 'profile_retrieved');
      expect(envelope.message.text, 'User profile retrieved successfully.');
      expect(envelope.message.details, isNull);
      expect(envelope.requireData()['user_uuid_id'], 'u-1');
    });

    test('parses Option 2 error envelope with details and throws typed ApiException', () {
      final ApiEnvelope<Object?> envelope = ApiEnvelope.parse<Object?>(
        statusCode: 409,
        rawBody: jsonEncode(<String, dynamic>{
          'message': <String, dynamic>{
            'code': 'revision_conflict',
            'text': 'The record changed after you opened it.',
            'details': <String, dynamic>{
              'submitted_revision': 6,
              'current_revision': 7,
            },
          },
          'data': null,
        }),
      );

      expect(envelope.isSuccess, isFalse);
      expect(envelope.message.code, 'revision_conflict');
      expect(envelope.message.details?['current_revision'], 7);
      expect(
        envelope.requireData,
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 409)
              .having((ApiException e) => e.code, 'code', 'revision_conflict'),
        ),
      );
    });

    test('handles legacy string message envelopes from /user/info/v1/ and domain_api', () {
      final ApiEnvelope<Map<String, dynamic>> envelope =
          ApiEnvelope.parse<Map<String, dynamic>>(
            statusCode: 200,
            rawBody: jsonEncode(<String, dynamic>{
              'message': 'Legal acceptance status retrieved',
              'data': <String, dynamic>{'terms_of_service': <String, dynamic>{}},
            }),
            decodeData: (Object? raw) => raw as Map<String, dynamic>,
          );

      expect(envelope.isSuccess, isTrue);
      expect(envelope.message.code, 'ok');
      expect(envelope.message.text, 'Legal acceptance status retrieved');
      expect(envelope.data, isNotNull);
    });
  });

  group('VersionLoader and Rule 29 single-line formatting', () {
    test('loads version.json and formats strictly in ICT on one line', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.toString(), 'https://profile.asodya.com/version.json');
        return http.Response(
          jsonEncode(<String, dynamic>{
            'app_name': 'profile',
            'version': '1.2.3',
            'build_number': '14',
            'package_name': 'com.asodya.profile',
            'deployed_at': '2026-12-27T04:15:09+07:00',
          }),
          200,
        );
      });

      final VersionLoader loader = VersionLoader(client: client);
      final AppVersionInfo info = await loader.load(
        origin: 'https://profile.asodya.com',
      );

      expect(info.version, '1.2.3');
      expect(info.buildNumber, '14');
      expect(info.appName, 'profile');
      expect(info.packageName, 'com.asodya.profile');
      expect(info.formatSingleLine(), 'v1.2.3 \u00B7 2026-12-27 04:15:09 ICT');

      // Verify UTC input converts cleanly to ICT (+07:00).
      final AppVersionInfo utcInfo = AppVersionInfo.fromJson(<String, dynamic>{
        'version': '0.3.0',
        'build_number': '2',
        'deployed_at': '2026-12-15T11:40:28Z',
      });
      final String formatted = utcInfo.formatSingleLine();
      expect(formatted, 'v0.3.0 \u00B7 2026-12-15 18:40:28 ICT');
      expect(formatted.contains('\n'), isFalse);
      for (final String banned in <String>[
        'Release',
        'Version',
        'Deploy',
        'Deployed',
        'Updated',
        'Build',
      ]) {
        expect(formatted.contains(banned), isFalse);
      }
    });

    test('falls back cleanly when version.json is unavailable', () async {
      final MockClient client = MockClient(
        (_) async => http.Response('Not Found', 404),
      );
      final VersionLoader loader = VersionLoader(client: client);
      final AppVersionInfo info = await loader.load();

      expect(info.version, profileSettings.fallbackVersion);
      expect(
        info.formatSingleLine(),
        startsWith('v${profileSettings.fallbackVersion} \u00B7 '),
      );
      expect(info.formatSingleLine(), endsWith(' ICT'));
    });

    test('rejects forbidden Rule 29 version prefixes and line breaks', () {
      expect(normalizeVersionString('v1.2.3'), '1.2.3');
      expect(normalizeVersionString('V2.0.0'), '2.0.0');
      for (final String bad in <String>[
        '',
        'v',
        '1.0.0\n2.0.0',
        'Release 1.0.0',
        'Version 1.0.0',
        'Deploy 1.0.0',
        'Deployed 1.0.0',
        'Updated 1.0.0',
        'Build 1.0.0',
      ]) {
        expect(() => normalizeVersionString(bad), throwsArgumentError);
      }
    });

    test('web/version.json and web/manifest.json match locked Profile rules', () {
      final File versionFile = File('web/version.json');
      final File manifestFile = File('web/manifest.json');
      expect(versionFile.existsSync(), isTrue);
      expect(manifestFile.existsSync(), isTrue);

      final Map<String, dynamic> versionJson =
          jsonDecode(versionFile.readAsStringSync()) as Map<String, dynamic>;
      expect(versionJson['version'], isA<String>());
      expect(versionJson['build_number'], isA<String>());
      expect(versionJson['deployed_at'], isA<String>());
      final AppVersionInfo parsed = AppVersionInfo.fromJson(versionJson);
      expect(parsed.formatSingleLine(), matches(RegExp(r'^v\d+\.\d+\.\d+ \u00B7 \d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2} ICT$')));

      final Map<String, dynamic> manifestJson =
          jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;
      expect(manifestJson['name'], 'Profile');
      expect(manifestJson['short_name'], 'Profile');
      expect(manifestJson['background_color'], '#0B0C10');
      expect(manifestJson['theme_color'], '#0B0C10');
    });
  });

  group('Structured logging (Rule 27)', () {
    tearDown(() => setProfileLogSink(null));

    test('suppresses debug logs outside development mode and formats RFC 3339 lines', () {
      final List<String> lines = <String>[];
      setProfileLogSink((String line, ProfileLogLevel _) => lines.add(line));

      logDebug('hidden debug', module: 'auth', developmentModeOverride: false);
      expect(lines, isEmpty);

      logDebug('visible debug', module: 'auth', developmentModeOverride: true);
      logInfo('session ok', module: 'auth');
      expect(lines.length, 2);
      expect(lines.first, contains(' DEBUG profile auth visible debug'));
      expect(lines.last, contains(' INFO profile auth session ok'));
    });
  });
}
