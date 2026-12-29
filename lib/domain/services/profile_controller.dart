import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../core/i18n/profile_strings.dart';
import '../../core/logs.dart';
import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../core/utils/version_loader.dart';
import '../../dal/local/browser_platform.dart';
import '../../dal/remote/auth_session_client.dart';
import '../../dal/remote/gateway_http_client.dart';
import '../../dal/remote/http_client_factory.dart';
import '../../dal/remote/legal_consent_api_client.dart';
import '../../dal/remote/profile_api_client.dart';
import '../../dal/remote/version_loader.dart';
import '../models/auth_session.dart';
import '../models/avatar_models.dart';
import '../models/legal_consent_status.dart';
import '../models/profile_validation.dart';
import '../models/user_profile.dart';
import 'profile_repository.dart';

/// Central state controller for the Auth-First Profile web portal.
///
/// Coordinates wildcard `.asodya.com` SSO bootstrap, unified `/user/profile/v1/`
/// reads and updates, `/user/avatar/v1/` uploads and removals, `domain_api`
/// legal consent sync, and Rule 29 `version.json` loading.
class ProfileController extends ChangeNotifier {
  ProfileController({
    required ProfileRepository profileRepository,
    required LegalConsentRepository legalRepository,
    required AuthSessionRepository authRepository,
    required VersionLoader versionLoader,
    required ProfileBrowserPlatform browserPlatform,
    this.settings = profileSettings,
    this.autoRedirectOnUnauthenticated = false,
  }) : _profileRepository = profileRepository,
       _legalRepository = legalRepository,
       _authRepository = authRepository,
       _versionLoader = versionLoader,
       _browserPlatform = browserPlatform,
       _versionInfo = AppVersionInfo.fallback(settings),
       _languageCode = ProfileStrings.normalizeLanguageCode(
         browserPlatform.readStorage(languageStorageKey),
       ),
       _localThemeOverride = ProfileThemeMode.tryParse(
         browserPlatform.readStorage(themeStorageKey),
       );

  static const String languageStorageKey = 'profile.ui.language';
  static const String themeStorageKey = 'profile.ui.theme';
  static const String sectionStorageKey = 'profile.ui.last_section';

  /// Reads the last active portal section id saved in browser storage, or null.
  String? readSavedSectionId() => _browserPlatform.readStorage(sectionStorageKey);

  /// Persists the active portal section id to localStorage and syncs the URL path.
  void persistSection(String sectionId, String route) {
    _browserPlatform.writeStorage(sectionStorageKey, sectionId);
    _browserPlatform.replaceHistoryPath(route);
  }

  /// Wires the full production DDD stack (DAL + repositories + controller).
  factory ProfileController.create({
    http.Client? httpClient,
    ProfileBrowserPlatform? platform,
    ProfileSettings settings = profileSettings,
    bool autoRedirectOnUnauthenticated = false,
  }) {
    final http.Client client = httpClient ?? createCredentialsHttpClient();
    final ProfileBrowserPlatform resolvedPlatform =
        platform ?? ProfileBrowserPlatform.runtime();
    final GatewayHttpClient gateway = GatewayHttpClient(
      client: client,
      settings: settings,
      csrfTokenProvider: () =>
          resolvedPlatform.readCookie(ProfileSettings.csrfCookieName),
    );
    final ProfileApiClient profileApi = ProfileApiClient(gateway: gateway);
    final LegalConsentApiClient legalApi = LegalConsentApiClient(
      gateway: gateway,
    );
    final AuthSessionClient authApi = AuthSessionClient(
      gateway: gateway,
      platform: resolvedPlatform,
      settings: settings,
    );
    return ProfileController(
      profileRepository: RemoteProfileRepository(apiClient: profileApi),
      legalRepository: RemoteLegalConsentRepository(apiClient: legalApi),
      authRepository: RemoteAuthSessionRepository(client: authApi),
      versionLoader: VersionLoader(client: client, settings: settings),
      browserPlatform: resolvedPlatform,
      settings: settings,
      autoRedirectOnUnauthenticated: autoRedirectOnUnauthenticated,
    );
  }

  final ProfileRepository _profileRepository;
  final LegalConsentRepository _legalRepository;
  final AuthSessionRepository _authRepository;
  final VersionLoader _versionLoader;
  final ProfileBrowserPlatform _browserPlatform;
  final ProfileSettings settings;
  final bool autoRedirectOnUnauthenticated;

  AuthSessionState _session = const AuthSessionState.checking();
  UserProfile? _profile;
  LegalConsentStatus? _legalStatus;
  AppVersionInfo _versionInfo;
  String _languageCode;
  ProfileThemeMode? _localThemeOverride;
  bool _isLoadingProfile = false;
  bool _isSavingProfile = false;
  bool _isUploadingAvatar = false;
  bool _isUpdatingLegal = false;
  bool _hasBootstrapped = false;
  ApiException? _lastError;
  ApiMessage? _lastFeedbackMessage;
  List<ProfileValidationError> _validationErrors =
      const <ProfileValidationError>[];
  int _avatarVersion = 0;

  AuthSessionState get session => _session;
  UserProfile? get profile => _profile;
  LegalConsentStatus? get legalStatus => _legalStatus;
  AppVersionInfo get versionInfo => _versionInfo;
  String get languageCode => _languageCode;
  ProfileStrings get strings => ProfileStrings.forCode(_languageCode);
  Uri get currentPlatformUri => _browserPlatform.currentUri();
  bool get isLoadingProfile => _isLoadingProfile;
  bool get isSavingProfile => _isSavingProfile;
  bool get isUploadingAvatar => _isUploadingAvatar;
  bool get isUpdatingLegal => _isUpdatingLegal;
  bool get hasBootstrapped => _hasBootstrapped;
  ApiException? get lastError => _lastError;
  ApiMessage? get lastFeedbackMessage => _lastFeedbackMessage;
  List<ProfileValidationError> get validationErrors => _validationErrors;
  int get avatarVersion => _avatarVersion;

  /// Domain theme preference synced with the authenticated user's profile,
  /// falling back to a local pre-sign-in preview override on the auth gate.
  ProfileThemeMode get effectiveThemeMode =>
      _profile?.themeMode ?? _localThemeOverride ?? ProfileThemeMode.system;

  /// Asodya v3 `minimal3dMode` preference synced with the user profile.
  bool get effectiveMinimal3dMode => _profile?.minimal3dMode ?? false;

  /// Base shared avatar endpoint URI under `/user/avatar/v1/{user_uuid_id}`
  /// for the signed-in account, or null when unauthenticated.
  Uri? get baseAvatarEndpointUri {
    final UserProfile? current = _profile;
    if (current == null || current.userUuidId.trim().isEmpty) {
      return null;
    }
    return _profileRepository.avatarUri(current.userUuidId);
  }

  /// Resolved shared avatar URL under `/user/avatar/v1/{user_uuid_id}`,
  /// preserving server-issued `?v=<avatar_reference>` query cache busters
  /// across reloads and appending a monotonic fallback when absent.
  Uri? get currentAvatarUri {
    final UserProfile? current = _profile;
    if (current == null || !current.hasAvatar) {
      return null;
    }
    final String? rawUrl = current.avatarUrl?.trim();
    if (rawUrl != null && rawUrl.isNotEmpty) {
      final Uri? parsed = Uri.tryParse(rawUrl);
      if (parsed != null) {
        final Uri resolved = parsed.hasScheme
            ? parsed
            : settings.resolveGatewayUri(
                parsed.path,
                queryParameters: parsed.queryParameters,
              );
        final String? existingVersion = resolved.queryParameters['v']?.trim();
        if (existingVersion != null && existingVersion.isNotEmpty) {
          return resolved;
        }
        if (_avatarVersion == 0) {
          return resolved;
        }
        return resolved.replace(
          queryParameters: <String, String>{
            ...resolved.queryParameters,
            'v': '$_avatarVersion',
          },
        );
      }
    }
    final Uri base = _profileRepository.avatarUri(current.userUuidId);
    final String? ref = current.avatarReference?.trim();
    final String? fallbackVersion = _avatarVersion > 0
        ? '$_avatarVersion'
        : (ref != null && ref.isNotEmpty && !ref.contains(':') ? ref : null);
    if (fallbackVersion == null) {
      return base;
    }
    return base.replace(
      queryParameters: <String, String>{
        ...base.queryParameters,
        'v': fallbackVersion,
      },
    );
  }

  /// Opens an external Asodya URL via the active browser platform adapter.
  void openExternalUri(Uri uri, {bool newTab = true}) {
    _browserPlatform.openExternalUri(uri, newTab: newTab);
  }

  /// Opens the browser file dialog for avatar upload selection.
  Future<PickedBrowserFile?> pickAvatarFile() {
    return _browserPlatform.pickAvatarFile();
  }

  /// Bootstraps version metadata, optional `/sync` exchange token, profile,
  /// and legal consent status.
  Future<void> bootstrap({Uri? launchUri, String? origin}) async {
    _hasBootstrapped = true;
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];
    _session = const AuthSessionState.checking();
    _isLoadingProfile = true;
    notifyListeners();

    final String effectiveOrigin = origin ?? _browserPlatform.currentOrigin();
    unawaited(_loadVersionMetadata(effectiveOrigin));

    final Uri effectiveLaunchUri = launchUri ?? _browserPlatform.currentUri();
    final String? exchangeToken =
        _authRepository.extractExchangeToken(effectiveLaunchUri);

    if (exchangeToken != null) {
      try {
        await _authRepository.exchangeAuthToken(exchangeToken);
        _authRepository.clearSyncCallbackFromHistory();
      } on ApiException catch (err) {
        logWarning(
          'Auth token exchange failed (${err.statusCode} ${err.code}).',
          module: 'profile_controller',
        );
        await _handleUnauthenticated();
        return;
      }
    }

    await _loadAuthenticatedWorkspace();
  }

  /// Refreshes both profile and legal consent state for the current session.
  Future<void> refresh() async {
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];
    _isLoadingProfile = true;
    notifyListeners();
    await _loadAuthenticatedWorkspace();
  }

  /// Validates [patch] client-side and applies `PATCH /user/profile/v1/`.
  Future<bool> updateProfile(UserProfilePatch patch) async {
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];

    if (patch.isEmpty) {
      notifyListeners();
      return true;
    }

    final List<ProfileValidationError> errors =
        ProfileValidation.validatePatch(patch);
    if (errors.isNotEmpty) {
      _validationErrors = errors;
      notifyListeners();
      return false;
    }

    _isSavingProfile = true;
    notifyListeners();

    try {
      final UserProfile updated = await _profileRepository.updateProfile(patch);
      _profile = updated;
      _session = AuthSessionState.authenticated(
        userUuidId: updated.userUuidId,
        email: updated.email,
        displayName: updated.displayName,
      );
      _lastFeedbackMessage = const ApiMessage(
        code: 'profile_updated',
        text: 'Profile changes saved.',
      );
      return true;
    } on ApiException catch (err) {
      if (err.isUnauthorized) {
        await _handleUnauthenticated();
      } else {
        _lastError = err;
      }
      return false;
    } finally {
      _isSavingProfile = false;
      notifyListeners();
    }
  }

  /// Switches active UI language (`en`, `pt`, or `th`) and persists it to browser storage.
  void setLanguage(String code) {
    final String normalized = ProfileStrings.normalizeLanguageCode(code);
    _browserPlatform.writeStorage(languageStorageKey, normalized);
    if (_languageCode == normalized) {
      return;
    }
    _languageCode = normalized;
    notifyListeners();
  }

  /// Toggles between Light and Dark theme mode.
  ///
  /// When authenticated, persists via `PATCH /user/profile/v1/`. When on the
  /// unauthenticated portal gate, toggles local preview theme without calling
  /// protected APIs.
  Future<bool> toggleThemeMode({required bool currentlyDark}) {
    final ProfileThemeMode nextMode =
        currentlyDark ? ProfileThemeMode.light : ProfileThemeMode.dark;
    if (_profile == null) {
      _localThemeOverride = nextMode;
      _browserPlatform.writeStorage(themeStorageKey, nextMode.apiValue);
      notifyListeners();
      return Future<bool>.value(true);
    }
    return updateProfile(
      UserProfilePatch(
        themeMode: PatchField<String>.value(nextMode.apiValue),
      ),
    );
  }

  /// Validates and uploads an avatar image via `POST /user/avatar/v1/`.
  Future<AvatarUploadResult?> uploadAvatar(AvatarUploadPayload payload) async {
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];

    final ProfileValidationError? validationError =
        AvatarValidation.validate(payload);
    if (validationError != null) {
      _validationErrors = List<ProfileValidationError>.unmodifiable(
        <ProfileValidationError>[validationError],
      );
      notifyListeners();
      return null;
    }

    _isUploadingAvatar = true;
    notifyListeners();

    try {
      final AvatarUploadResult result =
          await _profileRepository.uploadAvatar(payload);
      final UserProfile? current = _profile;
      if (current != null) {
        _profile = current.copyWith(
          details: current.details.copyWith(
            avatarReference: () => result.avatarReference,
            avatarUrl: () => result.avatarUrl,
            updatedAt: () => result.updatedAt,
          ),
        );
      }
      _avatarVersion++;
      try {
        final UserProfile refreshed = await _profileRepository.fetchProfile();
        if (refreshed.hasAvatar) {
          _profile = refreshed;
          _session = AuthSessionState.authenticated(
            userUuidId: refreshed.userUuidId,
            email: refreshed.email,
            displayName: refreshed.displayName,
          );
        }
      } catch (_) {
        // Immediate in-memory update already reflects the uploaded avatar.
      }
      _lastFeedbackMessage = const ApiMessage(
        code: 'avatar_uploaded',
        text: 'Shared avatar updated across all Asodya apps.',
      );
      return result;
    } on ApiException catch (err) {
      if (err.isUnauthorized) {
        await _handleUnauthenticated();
      } else {
        _lastError = err;
      }
      return null;
    } finally {
      _isUploadingAvatar = false;
      notifyListeners();
    }
  }

  /// Deletes the authenticated user's avatar via `DELETE /user/avatar/v1/`.
  Future<AvatarDeleteResult?> deleteAvatar() async {
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];
    _isUploadingAvatar = true;
    notifyListeners();

    try {
      final AvatarDeleteResult result = await _profileRepository.deleteAvatar();
      final UserProfile? current = _profile;
      if (current != null) {
        _profile = current.copyWith(
          details: current.details.copyWith(
            avatarReference: () => null,
            avatarUrl: () => null,
            updatedAt: () => DateTime.now().toUtc(),
          ),
        );
      }
      _avatarVersion++;
      _lastFeedbackMessage = const ApiMessage(
        code: 'avatar_removed',
        text: 'Shared avatar removed.',
      );
      return result;
    } on ApiException catch (err) {
      if (err.isUnauthorized) {
        await _handleUnauthenticated();
      } else {
        _lastError = err;
      }
      return null;
    } finally {
      _isUploadingAvatar = false;
      notifyListeners();
    }
  }

  /// Refreshes legal consent status via `GET /apps/domain/v1/legal/status`.
  Future<void> refreshLegalStatus() async {
    _lastError = null;
    _isUpdatingLegal = true;
    notifyListeners();
    try {
      _legalStatus = await _legalRepository.fetchStatus();
    } on ApiException catch (err) {
      logWarning(
        'Legal consent status lookup failed (${err.statusCode} ${err.code}).',
        module: 'profile_controller',
      );
      _lastError = err;
    } finally {
      _isUpdatingLegal = false;
      notifyListeners();
    }
  }

  /// Accepts a shared legal document via `POST /apps/domain/v1/legal/accept`.
  Future<LegalDocumentConsent?> acceptLegalDocument(
    LegalDocumentType documentType,
  ) async {
    _lastError = null;
    _lastFeedbackMessage = null;
    _isUpdatingLegal = true;
    notifyListeners();

    try {
      final LegalDocumentConsent accepted =
          await _legalRepository.accept(documentType);
      final LegalConsentStatus existing =
          _legalStatus ??
          LegalConsentStatus(documents: const <String, LegalDocumentConsent>{});
      _legalStatus = existing.withUpdatedDocument(accepted);
      _lastFeedbackMessage = ApiMessage(
        code: 'legal_accepted',
        text: '${documentType.label} accepted (version ${accepted.version ?? accepted.currentVersion}).',
      );
      return accepted;
    } on ApiException catch (err) {
      if (err.isUnauthorized) {
        await _handleUnauthenticated();
      } else {
        _lastError = err;
      }
      return null;
    } finally {
      _isUpdatingLegal = false;
      notifyListeners();
    }
  }

  /// Redirects straight to `auth.asodya.com` login for this portal.
  Future<Uri> signIn() {
    return _authRepository.redirectToLogin(replace: true);
  }

  /// Ends the active session and clears local profile and consent state.
  Future<void> signOut({bool redirectAfterSignOut = true}) async {
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];
    try {
      await _authRepository.logOut();
    } on ApiException catch (err) {
      logWarning(
        'Sign-out request returned ${err.statusCode} (${err.code}).',
        module: 'profile_controller',
      );
    } finally {
      _browserPlatform.writeStorage(sectionStorageKey, '');
      _profile = null;
      _legalStatus = null;
      _session = const AuthSessionState.unauthenticated();
      notifyListeners();
    }
    if (redirectAfterSignOut) {
      await _authRepository.redirectToLogin(replace: true);
    }
  }

  /// Clears visible API, feedback, and validation errors.
  void clearErrors() {
    _lastError = null;
    _lastFeedbackMessage = null;
    _validationErrors = const <ProfileValidationError>[];
    notifyListeners();
  }

  /// Clears only the success feedback banner.
  void clearFeedback() {
    if (_lastFeedbackMessage == null) {
      return;
    }
    _lastFeedbackMessage = null;
    notifyListeners();
  }

  Future<void> _loadVersionMetadata(String origin) async {
    final AppVersionInfo loaded = await _versionLoader.load(origin: origin);
    if (loaded != _versionInfo) {
      _versionInfo = loaded;
      notifyListeners();
    }
  }

  Future<void> _loadAuthenticatedWorkspace() async {
    try {
      final UserProfile loadedProfile = await _profileRepository.fetchProfile();
      _profile = loadedProfile;
      _localThemeOverride = null;
      final String? storedLang = _browserPlatform.readStorage(
        languageStorageKey,
      );
      if ((storedLang == null || storedLang.trim().isEmpty) &&
          loadedProfile.locale != null &&
          loadedProfile.locale!.trim().isNotEmpty) {
        _languageCode = ProfileStrings.normalizeLanguageCode(
          loadedProfile.locale,
        );
      }
      _session = AuthSessionState.authenticated(
        userUuidId: loadedProfile.userUuidId,
        email: loadedProfile.email,
        displayName: loadedProfile.displayName,
      );
      _isLoadingProfile = false;
      notifyListeners();

      // Legal status is synced right after profile verification without blocking
      // the primary profile render if domain_api is temporarily unreachable.
      try {
        _legalStatus = await _legalRepository.fetchStatus();
        notifyListeners();
      } on ApiException catch (err) {
        logWarning(
          'Legal consent sync failed during bootstrap (${err.statusCode} ${err.code}).',
          module: 'profile_controller',
        );
      }
    } on ApiException catch (err) {
      _isLoadingProfile = false;
      if (err.isUnauthorized || err.isForbidden) {
        await _handleUnauthenticated();
        return;
      }
      _lastError = err;
      _session = AuthSessionState.error(code: err.code, message: err.text);
      notifyListeners();
    }
  }

  Future<void> _handleUnauthenticated() async {
    _isLoadingProfile = false;
    _profile = null;
    _legalStatus = null;
    _session = const AuthSessionState.unauthenticated();
    notifyListeners();
    if (autoRedirectOnUnauthenticated) {
      await _authRepository.redirectToLogin(replace: true);
    }
  }
}
