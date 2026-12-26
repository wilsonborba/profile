import '../../core/utils/api_envelope.dart';
import '../../dal/remote/auth_session_client.dart';
import '../../dal/remote/legal_consent_api_client.dart';
import '../../dal/remote/profile_api_client.dart';
import '../models/avatar_models.dart';
import '../models/legal_consent_status.dart';
import '../models/user_profile.dart';

/// Domain repository contract for unified user profile and shared avatar state.
abstract interface class ProfileRepository {
  Uri avatarUri(String userUuidId);
  Future<UserProfile> fetchProfile();
  Future<UserProfile> updateProfile(UserProfilePatch patch);
  Future<AvatarUploadResult> uploadAvatar(AvatarUploadPayload payload);
  Future<AvatarDeleteResult> deleteAvatar();
  Future<AvatarFetchResult> fetchAvatar(
    String userUuidId, {
    String? ifNoneMatch,
  });
  Future<LegacyUserInfo> fetchLegacyUserInfo();
}

/// Domain repository contract for shared Asodya legal consent records.
abstract interface class LegalConsentRepository {
  Future<LegalConsentStatus> fetchStatus();
  Future<LegalDocumentConsent> accept(LegalDocumentType documentType);
}

/// Domain repository contract for wildcard `.asodya.com` SSO lifecycle.
abstract interface class AuthSessionRepository {
  String? readCsrfToken();
  bool get hasReadableCsrfCookie;
  String? extractExchangeToken(Uri uri);
  Future<Uri> buildLoginUri({String? originOverride});
  Future<Uri> redirectToLogin({bool replace = true});
  Future<void> exchangeAuthToken(String authExchangeToken);
  void clearSyncCallbackFromHistory();
  Future<void> logOut();
}

/// Remote implementation backed by [ProfileApiClient].
class RemoteProfileRepository implements ProfileRepository {
  RemoteProfileRepository({required ProfileApiClient apiClient})
    : _apiClient = apiClient;

  final ProfileApiClient _apiClient;

  @override
  Uri avatarUri(String userUuidId) => _apiClient.avatarUri(userUuidId);

  @override
  Future<UserProfile> fetchProfile() async {
    final ApiEnvelope<UserProfile> envelope = await _apiClient.getProfile();
    return envelope.requireData();
  }

  @override
  Future<UserProfile> updateProfile(UserProfilePatch patch) async {
    final ApiEnvelope<UserProfile> envelope =
        await _apiClient.patchProfile(patch);
    return envelope.requireData();
  }

  @override
  Future<AvatarUploadResult> uploadAvatar(AvatarUploadPayload payload) async {
    final ApiEnvelope<AvatarUploadResult> envelope =
        await _apiClient.uploadAvatar(payload);
    return envelope.requireData();
  }

  @override
  Future<AvatarDeleteResult> deleteAvatar() async {
    final ApiEnvelope<AvatarDeleteResult> envelope =
        await _apiClient.deleteAvatar();
    return envelope.requireData();
  }

  @override
  Future<AvatarFetchResult> fetchAvatar(
    String userUuidId, {
    String? ifNoneMatch,
  }) {
    return _apiClient.getAvatar(userUuidId, ifNoneMatch: ifNoneMatch);
  }

  @override
  Future<LegacyUserInfo> fetchLegacyUserInfo() async {
    final ApiEnvelope<LegacyUserInfo> envelope =
        await _apiClient.getLegacyUserInfo();
    return envelope.requireData();
  }
}

/// Remote implementation backed by [LegalConsentApiClient].
class RemoteLegalConsentRepository implements LegalConsentRepository {
  RemoteLegalConsentRepository({required LegalConsentApiClient apiClient})
    : _apiClient = apiClient;

  final LegalConsentApiClient _apiClient;

  @override
  Future<LegalConsentStatus> fetchStatus() async {
    final ApiEnvelope<LegalConsentStatus> envelope =
        await _apiClient.getLegalStatus();
    return envelope.requireData();
  }

  @override
  Future<LegalDocumentConsent> accept(LegalDocumentType documentType) async {
    final ApiEnvelope<LegalDocumentConsent> envelope =
        await _apiClient.acceptLegalDocument(documentType);
    return envelope.requireData();
  }
}

/// Remote implementation backed by [AuthSessionClient].
class RemoteAuthSessionRepository implements AuthSessionRepository {
  RemoteAuthSessionRepository({required AuthSessionClient client})
    : _client = client;

  final AuthSessionClient _client;

  @override
  String? readCsrfToken() => _client.readCsrfToken();

  @override
  bool get hasReadableCsrfCookie => _client.hasReadableCsrfCookie;

  @override
  String? extractExchangeToken(Uri uri) => _client.extractExchangeToken(uri);

  @override
  Future<Uri> buildLoginUri({String? originOverride}) =>
      _client.buildLoginUri(originOverride: originOverride);

  @override
  Future<Uri> redirectToLogin({bool replace = true}) =>
      _client.redirectToLogin(replace: replace);

  @override
  Future<void> exchangeAuthToken(String authExchangeToken) async {
    final ApiEnvelope<Object?> envelope =
        await _client.exchangeAuthToken(authExchangeToken);
    if (!envelope.isSuccess) {
      throw ApiException.fromEnvelope(envelope);
    }
  }

  @override
  void clearSyncCallbackFromHistory() => _client.clearSyncCallbackFromHistory();

  @override
  Future<void> logOut() async {
    final ApiEnvelope<Object?> envelope = await _client.logOut();
    if (!envelope.isSuccess && !envelope.isUnauthorizedOrForbidden) {
      throw ApiException.fromEnvelope(envelope);
    }
  }
}

extension on ApiEnvelope<Object?> {
  bool get isUnauthorizedOrForbidden => statusCode == 401 || statusCode == 403;
}
