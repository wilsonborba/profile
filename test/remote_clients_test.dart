import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:profile/core/settings.dart';
import 'package:profile/core/utils/api_envelope.dart';
import 'package:profile/dal/local/browser_platform.dart';
import 'package:profile/dal/remote/auth_session_client.dart';
import 'package:profile/dal/remote/gateway_http_client.dart';
import 'package:profile/dal/remote/legal_consent_api_client.dart';
import 'package:profile/dal/remote/profile_api_client.dart';
import 'package:profile/domain/models/avatar_models.dart';
import 'package:profile/domain/models/legal_consent_status.dart';
import 'package:profile/domain/models/user_profile.dart';

Uint8List _pngBytes() => Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
]);

Map<String, dynamic> _sampleProfileJson({String? avatarUrl}) => <String, dynamic>{
  'user_uuid_id': 'u-99',
  'email': 'dev@asodya.com',
  'username': 'dev99',
  'first_name': 'Dev',
  'last_name': 'User',
  'phone_number': null,
  'access_level': 2,
  'is_active': true,
  'last_login': '2026-12-26T10:00:00Z',
  'date_joined': '2026-01-01T00:00:00Z',
  'avatar_reference': avatarUrl == null ? null : 'fsm:profile/u-99.png',
  'avatar_url': avatarUrl,
  'bio': 'Builder',
  'address_line': null,
  'city': 'Bangkok',
  'state_region': null,
  'postal_code': null,
  'country_code': 'TH',
  'timezone': 'Asia/Bangkok',
  'locale': 'en',
  'theme_mode': 'dark',
  'minimal_3d_mode': false,
  'updated_at': '2026-12-26T20:00:00Z',
  'connected_apps': <Map<String, dynamic>>[],
};

void main() {
  const ProfileSettings prodSettings = ProfileSettings(developmentMode: false);

  group('ProfileApiClient', () {
    test('strictly targets /user/ endpoints and never /apps/profile/', () async {
      final List<String> seenRequests = <String>[];
      final MockClient mockHttp = MockClient((http.Request request) async {
        seenRequests.add('${request.method} ${request.url.path}');
        expect(request.url.path.contains('/apps/profile'), isFalse);

        if (request.method == 'GET' && request.url.path == '/user/profile/v1/') {
          expect(request.headers.containsKey('X-CSRF-Token'), isFalse);
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_retrieved',
                'text': 'User profile retrieved successfully.',
              },
              'data': _sampleProfileJson(),
            }),
            200,
          );
        }

        if (request.method == 'PATCH' && request.url.path == '/user/profile/v1/') {
          expect(request.headers['X-CSRF-Token'], 'csrf-secret-123');
          final Map<String, dynamic> body =
              jsonDecode(request.body) as Map<String, dynamic>;
          expect(body, <String, dynamic>{
            'city': 'Chiang Mai',
            'theme_mode': 'light',
          });
          final Map<String, dynamic> updated = _sampleProfileJson()
            ..['city'] = 'Chiang Mai'
            ..['theme_mode'] = 'light';
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'profile_updated',
                'text': 'User profile updated successfully.',
              },
              'data': updated,
            }),
            200,
          );
        }

        if (request.method == 'POST' && request.url.path == '/user/avatar/v1/') {
          expect(request.headers['X-CSRF-Token'], 'csrf-secret-123');
          expect(request.headers['content-type'], contains('multipart/form-data'));
          final String multipartBody = utf8.decode(
            request.bodyBytes,
            allowMalformed: true,
          );
          expect(multipartBody, contains('name="file"'));
          expect(multipartBody, contains('filename="avatar.png"'));
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'avatar_uploaded',
                'text': 'Avatar uploaded successfully.',
              },
              'data': <String, dynamic>{
                'user_uuid_id': 'u-99',
                'avatar_reference': 'fsm:profile/u-99/avatar.png',
                'avatar_url': '/user/avatar/v1/u-99',
                'content_type': 'image/png',
                'size_bytes': 16,
                'updated_at': '2026-12-26T20:05:00Z',
              },
            }),
            201,
          );
        }

        if (request.method == 'DELETE' && request.url.path == '/user/avatar/v1/') {
          expect(request.headers['X-CSRF-Token'], 'csrf-secret-123');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': <String, dynamic>{
                'code': 'avatar_removed',
                'text': 'Avatar removed successfully.',
              },
              'data': <String, dynamic>{
                'user_uuid_id': 'u-99',
                'avatar_reference': null,
                'avatar_url': null,
                'removed': true,
              },
            }),
            200,
          );
        }

        if (request.method == 'GET' && request.url.path == '/user/avatar/v1/u-99') {
          if (request.headers['If-None-Match'] == '"abc123"') {
            return http.Response(
              '',
              304,
              headers: const <String, String>{
                'etag': '"abc123"',
                'cache-control': 'public, max-age=300',
              },
            );
          }
          return http.Response.bytes(
            _pngBytes(),
            200,
            headers: const <String, String>{
              'content-type': 'image/png',
              'etag': '"abc123"',
              'cache-control': 'public, max-age=300',
            },
          );
        }

        if (request.method == 'GET' && request.url.path == '/user/info/v1/') {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'User information retrieved successfully.',
              'data': <String, dynamic>{
                'id': 7,
                'uuid_id': 'u-99',
                'email': 'dev@asodya.com',
                'first_name': 'Dev',
                'last_name': 'User',
                'access_level': 2,
                'is_active': true,
              },
            }),
            200,
          );
        }

        return http.Response('Unexpected ${request.method} ${request.url}', 500);
      });

      final GatewayHttpClient gateway = GatewayHttpClient(
        client: mockHttp,
        settings: prodSettings,
        csrfTokenProvider: () => 'csrf-secret-123',
      );
      final ProfileApiClient api = ProfileApiClient(gateway: gateway);

      final UserProfile loaded = (await api.getProfile()).requireData();
      expect(loaded.userUuidId, 'u-99');

      final UserProfile updated = (await api.patchProfile(
        const UserProfilePatch(
          city: PatchField<String>.value('Chiang Mai'),
          themeMode: PatchField<String>.value('light'),
        ),
      )).requireData();
      expect(updated.city, 'Chiang Mai');
      expect(updated.themeMode, ProfileThemeMode.light);

      final AvatarUploadResult uploaded = (await api.uploadAvatar(
        AvatarUploadPayload(bytes: _pngBytes(), fileName: 'avatar.png'),
      )).requireData();
      expect(uploaded.avatarUrl, '/user/avatar/v1/u-99');
      expect(uploaded.contentType, 'image/png');

      final AvatarFetchResult fetched = await api.getAvatar('u-99');
      expect(fetched.notModified, isFalse);
      expect(fetched.etag, '"abc123"');
      expect(fetched.bytes, _pngBytes());

      final AvatarFetchResult cached = await api.getAvatar(
        'u-99',
        ifNoneMatch: '"abc123"',
      );
      expect(cached.notModified, isTrue);

      final AvatarDeleteResult removed = (await api.deleteAvatar()).requireData();
      expect(removed.removed, isTrue);

      final LegacyUserInfo legacy = (await api.getLegacyUserInfo()).requireData();
      expect(legacy.userUuidId, 'u-99');
      expect(legacy.email, 'dev@asodya.com');

      expect(seenRequests, <String>[
        'GET /user/profile/v1/',
        'PATCH /user/profile/v1/',
        'POST /user/avatar/v1/',
        'GET /user/avatar/v1/u-99',
        'GET /user/avatar/v1/u-99',
        'DELETE /user/avatar/v1/',
        'GET /user/info/v1/',
      ]);
      for (final String req in seenRequests) {
        expect(req.contains('/apps/profile'), isFalse);
        expect(req.contains(' /user/'), isTrue);
      }
    });

    test('blocks oversized or invalid avatar uploads client-side with zero HTTP calls', () async {
      int httpCalls = 0;
      final MockClient mockHttp = MockClient((_) async {
        httpCalls++;
        return http.Response('', 500);
      });
      final ProfileApiClient api = ProfileApiClient(
        gateway: GatewayHttpClient(
          client: mockHttp,
          settings: prodSettings,
          csrfTokenProvider: () => 'csrf-token',
        ),
      );

      final Uint8List oversize = Uint8List(ProfileSettings.maxAvatarBytes + 1);
      oversize.setRange(0, 8, _pngBytes().sublist(0, 8));

      expect(
        () => api.uploadAvatar(
          AvatarUploadPayload(bytes: oversize, fileName: 'big.png'),
        ),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 413)
              .having((ApiException e) => e.code, 'code', 'avatar_too_large'),
        ),
      );
      expect(
        () => api.uploadAvatar(
          AvatarUploadPayload(
            bytes: Uint8List.fromList('not-an-image'.codeUnits),
            fileName: 'fake.png',
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((ApiException e) => e.statusCode, 'statusCode', 415)
              .having(
                (ApiException e) => e.code,
                'code',
                'unsupported_avatar_type',
              ),
        ),
      );
      expect(httpCalls, 0);
    });
  });

  group('LegalConsentApiClient', () {
    test('reads /apps/domain/v1/legal/status and posts /apps/domain/v1/legal/accept with CSRF', () async {
      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.method == 'GET' &&
            request.url.path == '/apps/domain/v1/legal/status') {
          expect(request.headers.containsKey('X-CSRF-Token'), isFalse);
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
          expect(request.headers['X-CSRF-Token'], 'csrf-legal-99');
          expect(
            jsonDecode(request.body),
            <String, dynamic>{'document_type': 'terms_of_service'},
          );
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Accepted',
              'data': <String, dynamic>{
                'accepted': true,
                'version': '2026-09-14',
                'accepted_at': '2026-12-26T20:10:00Z',
                'current_version': '2026-09-14',
              },
            }),
            200,
          );
        }

        return http.Response('Unexpected', 500);
      });

      final LegalConsentApiClient api = LegalConsentApiClient(
        gateway: GatewayHttpClient(
          client: mockHttp,
          settings: prodSettings,
          csrfTokenProvider: () => 'csrf-legal-99',
        ),
      );

      final LegalConsentStatus status = (await api.getLegalStatus()).requireData();
      expect(status.allAccepted, isFalse);
      expect(status.privacyPolicy?.accepted, isTrue);

      final LegalDocumentConsent accepted =
          (await api.acceptLegalDocument(LegalDocumentType.termsOfService))
              .requireData();
      expect(accepted.accepted, isTrue);
      expect(accepted.version, '2026-09-14');
    });
  });

  group('AuthSessionClient (wildcard .asodya.com SSO)', () {
    test('exchanges auth_exchange_token for profile slug and logs out with CSRF cleanup', () async {
      final Map<String, String> cookies = <String, String>{'csrf': 'csrf-xyz'};
      final List<Uri> redirected = <Uri>[];
      final List<String> historyPaths = <String>[];
      String? capturedPlaintextContext;

      final ProfileBrowserPlatform fakePlatform = ProfileBrowserPlatform(
        readCookie: (String name) => cookies[name],
        deleteCookie: cookies.remove,
        currentOrigin: () => 'https://profile.asodya.com',
        currentUri: () => Uri.parse(
          'https://profile.asodya.com/sync?auth_exchange_token=tok-abc',
        ),
        redirectTo: (Uri uri, {bool replace = true}) async => redirected.add(uri),
        replaceHistoryPath: historyPaths.add,
        aesCbcEncrypt: (Uint8List key, Uint8List iv, Uint8List data) async {
          capturedPlaintextContext = utf8.decode(data);
          return Uint8List.fromList(data);
        },
      );

      final MockClient mockHttp = MockClient((http.Request request) async {
        if (request.method == 'POST' &&
            request.url.path == '/apps/api/v1/exchange') {
          expect(request.headers.containsKey('X-CSRF-Token'), isFalse);
          expect(
            jsonDecode(request.body),
            <String, dynamic>{
              'auth_exchange_token': 'tok-abc',
              'app': 'profile',
            },
          );
          return http.Response(
            jsonEncode(<String, dynamic>{'message': 'Success', 'data': null}),
            200,
          );
        }

        if (request.method == 'POST' &&
            request.url.path == '/user/sync/v1/log-out') {
          expect(request.headers['X-CSRF-Token'], 'csrf-xyz');
          return http.Response(
            jsonEncode(<String, dynamic>{
              'message': 'Logged out successfully.',
              'data': null,
            }),
            200,
          );
        }

        return http.Response('Unexpected', 500);
      });

      final String testKey32Bytes = base64Url.encode(
        List<int>.generate(32, (int i) => i + 1),
      );
      final ProfileSettings settingsWithKey = ProfileSettings(
        developmentMode: false,
        appContextKey: testKey32Bytes,
      );

      final AuthSessionClient auth = AuthSessionClient(
        gateway: GatewayHttpClient(
          client: mockHttp,
          settings: settingsWithKey,
          csrfTokenProvider: () => cookies['csrf'],
        ),
        platform: fakePlatform,
        settings: settingsWithKey,
      );

      final String? token = auth.extractExchangeToken(fakePlatform.currentUri());
      expect(token, 'tok-abc');

      final ApiEnvelope<Object?> exchangeRes =
          await auth.exchangeAuthToken(token!);
      expect(exchangeRes.isSuccess, isTrue);

      auth.clearSyncCallbackFromHistory();
      expect(historyPaths, <String>['/']);

      final Uri loginUri = await auth.redirectToLogin();
      expect(loginUri.origin, 'https://auth.asodya.com');
      expect(loginUri.path, '/login');
      expect(loginUri.queryParameters['app_context'], isNotEmpty);
      expect(redirected, <Uri>[loginUri]);

      final Map<String, dynamic> decodedContext =
          jsonDecode(capturedPlaintextContext!) as Map<String, dynamic>;
      expect(decodedContext['name'], 'Profile');
      expect(decodedContext['url_app'], 'https://profile.asodya.com');
      expect(decodedContext['tertiary_color'], '#8C52FF');

      final ApiEnvelope<Object?> logoutRes = await auth.logOut();
      expect(logoutRes.isSuccess, isTrue);
      expect(cookies.containsKey('csrf'), isFalse);
    });

    test('default ProfileSettings.appContextKey builds encrypted app_context query param', () async {
      const ProfileSettings defaultSettings = ProfileSettings(
        developmentMode: false,
      );
      expect(defaultSettings.appContextKey, isNotEmpty);

      final AuthSessionClient auth = AuthSessionClient(
        gateway: GatewayHttpClient(
          client: MockClient((http.Request _) async => http.Response('', 500)),
          settings: defaultSettings,
        ),
        platform: ProfileBrowserPlatform(
          readCookie: (_) => null,
          deleteCookie: (_) {},
          currentOrigin: () => 'https://profile.asodya.com',
          currentUri: () => Uri.parse('https://profile.asodya.com/'),
          redirectTo: (Uri _, {bool replace = true}) async {},
          replaceHistoryPath: (_) {},
          aesCbcEncrypt: (Uint8List key, Uint8List iv, Uint8List data) async {
            expect(key.length, 16);
            return Uint8List.fromList(data);
          },
        ),
        settings: defaultSettings,
      );

      final Uri loginUri = await auth.buildLoginUri();
      expect(loginUri.origin, 'https://auth.asodya.com');
      expect(loginUri.path, '/login');
      final String? encryptedContext =
          loginUri.queryParameters[ProfileSettings.appContextParam];
      expect(encryptedContext, isNotNull);
      expect(encryptedContext, isNotEmpty);
      expect(base64Url.decode(encryptedContext!).first, 0x80);
    });
  });
}
