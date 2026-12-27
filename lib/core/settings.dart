/// Runtime configuration and canonical endpoint paths for the Profile web portal.
library;

/// Canonical API route paths consumed by `profile.asodya.com`.
///
/// Profile and avatar endpoints live strictly under `/user/` and never under
/// `/apps/profile/`.
abstract final class ProfileApiPaths {
  /// Unified user profile read (`GET`) and update (`PATCH`).
  static const String userProfile = '/user/profile/v1/';

  /// Authenticated user avatar upload (`POST`) and removal (`DELETE`).
  static const String userAvatar = '/user/avatar/v1/';

  /// Backward-compatible legacy account info read (`GET`) and update (`PATCH`).
  static const String userInfo = '/user/info/v1/';

  /// Backward-compatible legacy account field metadata (`GET`).
  static const String userInfoFields = '/user/info/v1/fields';

  /// One-time web auth token exchange (`POST`).
  static const String authExchange = '/apps/api/v1/exchange';

  /// Gateway session sign-out (`POST`).
  static const String authLogout = '/user/sync/v1/log-out';

  /// Shared legal acceptance status from `domain_api` (`GET`).
  static const String legalStatus = '/apps/domain/v1/legal/status';

  /// Shared legal document acceptance from `domain_api` (`POST`).
  static const String legalAccept = '/apps/domain/v1/legal/accept';

  /// Deployed web application metadata document (Rule 29).
  static const String versionJson = '/version.json';

  /// Forbidden legacy prefix that must never be constructed by this client.
  static const String forbiddenProfilePrefix = '/apps/profile';

  /// Cached avatar stream path for a specific user UUID (`GET`).
  static String userAvatarById(String userUuidId) {
    final String normalized = userUuidId.trim();
    if (normalized.isEmpty || normalized.contains('/')) {
      throw ArgumentError.value(
        userUuidId,
        'userUuidId',
        'User UUID must be non-empty and must not contain slashes.',
      );
    }
    return '$userAvatar${Uri.encodeComponent(normalized)}';
  }

  /// All static profile, avatar, and legacy user routes owned by the gateway.
  static const List<String> userEndpointPaths = <String>[
    userProfile,
    userAvatar,
    userInfo,
    userInfoFields,
  ];

  /// All static routes called by the Profile portal across gateway and domain.
  static const List<String> allStaticEndpointPaths = <String>[
    userProfile,
    userAvatar,
    userInfo,
    userInfoFields,
    authExchange,
    authLogout,
    legalStatus,
    legalAccept,
  ];
}

/// Non-secret application settings for `profile.asodya.com`.
class ProfileSettings {
  const ProfileSettings({
    this.developmentMode = _envDevelopmentMode,
    this.apiBaseUrl = _defaultApiBaseUrl,
    this.profileBaseUrl = _defaultProfileBaseUrl,
    this.authBaseUrl = _defaultAuthBaseUrl,
    this.supportsBaseUrl = _defaultSupportsBaseUrl,
    this.asodyaBaseUrl = _defaultAsodyaBaseUrl,
    this.appContextKey = _envAppContextKey,
    this.fallbackVersion = _envBuildName,
    this.fallbackBuildNumber = _envBuildNumber,
    this.fallbackDeployedAt = _envBuildTimestamp,
    this.requestTimeout = const Duration(seconds: 20),
  });

  static const bool _envDevelopmentMode = bool.fromEnvironment(
    'DEVELOPMENT_MODE',
    defaultValue: false,
  );

  static const String _envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const String _envProfileBaseUrl = String.fromEnvironment(
    'PROFILE_BASE_URL',
    defaultValue: '',
  );

  static const String _envAuthBaseUrl = String.fromEnvironment(
    'AUTH_BASE_URL',
    defaultValue: '',
  );

  static const String _envSupportsBaseUrl = String.fromEnvironment(
    'SUPPORTS_BASE_URL',
    defaultValue: '',
  );

  static const String _envAsodyaBaseUrl = String.fromEnvironment(
    'ASODYA_BASE_URL',
    defaultValue: '',
  );

  /// Non-secret client obfuscation key used to encrypt `app_context` payloads
  /// sent to `auth.asodya.com/login`, matching `auth_apps` `appContextFernetKey`.
  ///
  /// Overridable at build time via `--dart-define=APP_CONTEXT_KEY=...`.
  static const String defaultAppContextKey =
      'mEt5jdm9aTbUYnjhQM_tY_CTQL-JvXe0u9VdKEM2KmY=';

  static const String _envAppContextKey = String.fromEnvironment(
    'APP_CONTEXT_KEY',
    defaultValue: defaultAppContextKey,
  );

  static const String _envBuildName = String.fromEnvironment(
    'BUILD_NAME',
    defaultValue: '1.3.0',
  );

  static const String _envBuildNumber = String.fromEnvironment(
    'BUILD_NUMBER',
    defaultValue: '4',
  );

  static const String _envBuildTimestamp = String.fromEnvironment(
    'BUILD_TIMESTAMP',
    defaultValue: '2026-12-27T19:02:00+07:00',
  );

  static const String productionApiBaseUrl = 'https://api.asodya.com';
  static const String productionProfileBaseUrl = 'https://profile.asodya.com';
  static const String productionAuthBaseUrl = 'https://auth.asodya.com';
  static const String productionSupportsBaseUrl = 'https://supports.asodya.com';
  static const String productionAsodyaBaseUrl = 'https://asodya.com';

  static const String _defaultApiBaseUrl = _envApiBaseUrl != ''
      ? _envApiBaseUrl
      : (_envDevelopmentMode ? 'http://127.0.0.1:8101' : productionApiBaseUrl);

  static const String _defaultProfileBaseUrl = _envProfileBaseUrl != ''
      ? _envProfileBaseUrl
      : productionProfileBaseUrl;

  static const String _defaultAuthBaseUrl = _envAuthBaseUrl != ''
      ? _envAuthBaseUrl
      : (_envDevelopmentMode ? 'http://127.0.0.1:8100' : productionAuthBaseUrl);

  static const String _defaultSupportsBaseUrl = _envSupportsBaseUrl != ''
      ? _envSupportsBaseUrl
      : productionSupportsBaseUrl;

  static const String _defaultAsodyaBaseUrl = _envAsodyaBaseUrl != ''
      ? _envAsodyaBaseUrl
      : productionAsodyaBaseUrl;

  /// Canonical application slug registered in `api_for_apps`.
  static const String appSlug = 'profile';

  /// Canonical user-facing portal name without any `Asodya ` prefix.
  static const String appName = 'Profile';

  /// Reverse-DNS package name used in `version.json`.
  static const String packageName = 'com.asodya.profile';

  /// Root ecosystem domain for wildcard cross-subdomain SSO cookies.
  static const String mainDomain = 'asodya.com';

  /// Wildcard cookie domain managed by `api_for_apps`.
  static const String cookieDomainProd = '.asodya.com';

  /// Readable CSRF cookie set by `api_for_apps`.
  static const String csrfCookieName = 'csrf';

  /// Required CSRF header for authenticated cookie mutations.
  static const String csrfHeaderName = 'X-CSRF-Token';

  /// Query parameter returned by `auth.asodya.com` on `/sync`.
  static const String authExchangeTokenParam = 'auth_exchange_token';

  /// Query parameter passed to `auth.asodya.com/login`.
  static const String appContextParam = 'app_context';

  /// Callback route path used by `auth.asodya.com` to return web exchange tokens.
  static const String syncCallbackPath = '/sync';

  /// Maximum allowed avatar upload size in bytes (5 MiB), matching Rust backend.
  static const int maxAvatarBytes = 5 * 1024 * 1024;

  final bool developmentMode;
  final String apiBaseUrl;
  final String profileBaseUrl;
  final String authBaseUrl;
  final String supportsBaseUrl;
  final String asodyaBaseUrl;
  final String appContextKey;
  final String fallbackVersion;
  final String fallbackBuildNumber;
  final String fallbackDeployedAt;
  final Duration requestTimeout;

  /// Canonical central pages on `https://asodya.com`.
  Uri get aboutUri => Uri.parse('$asodyaBaseUrl/about');
  Uri get contactUri => Uri.parse(supportsBaseUrl);
  Uri get privacyPolicyUri => Uri.parse('$asodyaBaseUrl/privacy-policy');
  Uri get termsOfServiceUri => Uri.parse('$asodyaBaseUrl/terms-of-service');
  Uri get consentUri => Uri.parse('$asodyaBaseUrl/consent');
  Uri get authLoginBaseUri => Uri.parse('$authBaseUrl/login');

  /// Resolves a gateway API path against [apiBaseUrl] and blocks forbidden
  /// `/apps/profile` paths.
  Uri resolveGatewayUri(
    String path, {
    Map<String, String>? queryParameters,
  }) {
    final String normalizedPath = path.startsWith('/') ? path : '/$path';
    if (normalizedPath
        .toLowerCase()
        .startsWith(ProfileApiPaths.forbiddenProfilePrefix)) {
      throw ArgumentError.value(
        path,
        'path',
        'Profile endpoints must use /user/ and never /apps/profile/.',
      );
    }
    final Uri base = Uri.parse(apiBaseUrl);
    final Uri resolved = base.replace(
      path: normalizedPath,
      queryParameters: (queryParameters == null || queryParameters.isEmpty)
          ? null
          : queryParameters,
    );
    return resolved;
  }

  /// Resolves the deployed `version.json` URI for [origin] or [profileBaseUrl].
  Uri resolveVersionUri({String? origin}) {
    final String baseUrl =
        (origin != null && origin.trim().isNotEmpty) ? origin.trim() : profileBaseUrl;
    final Uri base = Uri.parse(baseUrl);
    return base.replace(
      path: ProfileApiPaths.versionJson,
      queryParameters: null,
      fragment: null,
    );
  }
}

/// Global immutable settings instance for runtime use.
const ProfileSettings profileSettings = ProfileSettings();
