import 'dart:convert';
import 'dart:typed_data';

import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../local/browser_platform.dart';
import 'fernet_token.dart';
import 'gateway_http_client.dart';

/// Wildcard `.asodya.com` SSO client for the `profile` application slug.
///
/// Handles:
/// - Reading and clearing the readable `csrf` cookie (`sid` is HttpOnly).
/// - Building `auth.asodya.com/login` redirect URIs with encrypted `app_context`.
/// - Redeeming `auth_exchange_token` via `POST /apps/api/v1/exchange`.
/// - Ending the gateway session via `POST /user/sync/v1/log-out` with CSRF header.
class AuthSessionClient {
  AuthSessionClient({
    required GatewayHttpClient gateway,
    required ProfileBrowserPlatform platform,
    this.settings = profileSettings,
  }) : _gateway = gateway,
       _platform = platform;

  final GatewayHttpClient _gateway;
  final ProfileBrowserPlatform _platform;
  final ProfileSettings settings;

  /// Reads the gateway-issued `csrf` cookie used for `X-CSRF-Token` mutation headers.
  String? readCsrfToken() => _platform.readCookie(ProfileSettings.csrfCookieName);

  /// True when a non-empty `csrf` cookie is visible to the browser runtime.
  bool get hasReadableCsrfCookie {
    final String? token = readCsrfToken();
    return token != null && token.isNotEmpty;
  }

  /// Extracts a one-time `auth_exchange_token` query parameter from [uri].
  String? extractExchangeToken(Uri uri) {
    final String? direct =
        uri.queryParameters[ProfileSettings.authExchangeTokenParam];
    if (direct != null && direct.trim().isNotEmpty) {
      return direct.trim();
    }
    if (uri.fragment.isNotEmpty) {
      final Uri? fragmentUri = Uri.tryParse(uri.fragment);
      final String? fromFragment =
          fragmentUri?.queryParameters[ProfileSettings.authExchangeTokenParam];
      if (fromFragment != null && fromFragment.trim().isNotEmpty) {
        return fromFragment.trim();
      }
    }
    return null;
  }

  /// Builds the `auth.asodya.com` login URL for `profile.asodya.com`.
  ///
  /// Uses Asodya v3 brand colors (no orange) and encrypts `app_context` with
  /// [ProfileSettings.appContextKey] when configured via `--dart-define`.
  Future<Uri> buildLoginUri({
    String? originOverride,
    DateTime? now,
    Uint8List? ivOverride,
  }) async {
    final Uri baseLogin = settings.authLoginBaseUri;
    final String key = settings.appContextKey.trim();
    if (key.isEmpty) {
      return baseLogin;
    }

    final String origin =
        (originOverride != null && originOverride.trim().isNotEmpty)
        ? originOverride.trim()
        : _platform.currentOrigin();

    final Map<String, dynamic> appContextPayload = <String, dynamic>{
      'name': ProfileSettings.appName,
      'description':
          'Unified account settings, shared avatar, preferences, and legal consent.',
      'logo_image_url': '$origin/icons/Icon-192.png',
      'url_app': origin,
      'two_fa_auth': false,
      'primary_color': '#0B0C10',
      'secondary_color': '#14161D',
      'tertiary_color': '#8C52FF',
      'quartary_color': null,
      'created_at': (now ?? DateTime.now().toUtc()).toIso8601String(),
    };

    try {
      final String encryptedContext = await fernetEncrypt(
        key,
        jsonEncode(appContextPayload),
        aes: _platform.aesCbcEncrypt,
        now: now,
        iv: ivOverride,
      );
      return baseLogin.replace(
        queryParameters: <String, String>{
          ...baseLogin.queryParameters,
          ProfileSettings.appContextParam: encryptedContext,
        },
      );
    } catch (err) {
      logWarning(
        'Failed to encrypt app_context for auth redirect; using base login URI ($err).',
        module: 'auth_session',
      );
      return baseLogin;
    }
  }

  /// Redirects the browser straight to `auth.asodya.com` (Auth-First, no landing page).
  Future<Uri> redirectToLogin({bool replace = true}) async {
    final Uri loginUri = await buildLoginUri();
    await _platform.redirectTo(loginUri, replace: replace);
    return loginUri;
  }

  /// Redeems a one-time `auth_exchange_token` for wildcard `.asodya.com` cookies.
  Future<ApiEnvelope<Object?>> exchangeAuthToken(String authExchangeToken) {
    final String token = authExchangeToken.trim();
    if (token.isEmpty) {
      throw const ApiException(
        statusCode: 400,
        code: 'missing_exchange_token',
        text: 'Authentication exchange token must not be empty.',
      );
    }
    return _gateway.postJson<Object?>(
      ProfileApiPaths.authExchange,
      body: <String, dynamic>{
        ProfileSettings.authExchangeTokenParam: token,
        'app': ProfileSettings.appSlug,
      },
      attachCsrf: false,
    );
  }

  /// Removes `/sync?auth_exchange_token=...` from browser history after exchange.
  void clearSyncCallbackFromHistory() {
    _platform.replaceHistoryPath('/');
  }

  /// Signs out the current gateway session with `X-CSRF-Token` and clears local `csrf`.
  Future<ApiEnvelope<Object?>> logOut() async {
    try {
      return await _gateway.postJson<Object?>(
        ProfileApiPaths.authLogout,
        attachCsrf: true,
      );
    } finally {
      _platform.deleteCookie(ProfileSettings.csrfCookieName);
    }
  }
}
