import 'dart:convert';

import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../domain/models/avatar_models.dart';
import '../../domain/models/profile_validation.dart';
import '../../domain/models/user_profile.dart';
import 'gateway_http_client.dart';

/// Remote API client for unified user profile and shared avatar endpoints.
///
/// Strictly calls `/user/profile/v1/`, `/user/avatar/v1/`,
/// `/user/avatar/v1/{user_uuid_id}`, and backward-compatible `/user/info/v1/`.
/// Never constructs or invokes `/apps/profile/`.
class ProfileApiClient {
  ProfileApiClient({
    required GatewayHttpClient gateway,
  }) : _gateway = gateway;

  final GatewayHttpClient _gateway;

  /// Resolves the public cached avatar URL `GET /user/avatar/v1/{user_uuid_id}`.
  Uri avatarUri(String userUuidId) {
    if (!ProfileValidation.isValidUserUuid(userUuidId)) {
      throw ArgumentError.value(
        userUuidId,
        'userUuidId',
        'User UUID must contain 1 to 64 ASCII letters, digits, hyphens, or underscores.',
      );
    }
    return _gateway.settings.resolveGatewayUri(
      ProfileApiPaths.userAvatarById(userUuidId),
    );
  }

  /// Reads merged account, profile details, and connected apps from `GET /user/profile/v1/`.
  Future<ApiEnvelope<UserProfile>> getProfile() {
    return _gateway.getJson<UserProfile>(
      ProfileApiPaths.userProfile,
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          return throw const ApiException(
            statusCode: 500,
            code: 'invalid_profile_response',
            text: 'Profile payload is missing required fields.',
          );
        }
        return UserProfile.fromJson(raw);
      },
    );
  }

  /// Updates account fields and `user_profile_details` via `PATCH /user/profile/v1/`.
  Future<ApiEnvelope<UserProfile>> patchProfile(UserProfilePatch patch) {
    final List<ProfileValidationError> errors =
        ProfileValidation.validatePatch(patch);
    if (errors.isNotEmpty) {
      final ProfileValidationError first = errors.first;
      throw ApiException(
        statusCode: 422,
        code: first.code,
        text: first.message,
        details: <String, dynamic>{
          'field': first.field,
          'reason': first.message,
        },
      );
    }
    return _gateway.patchJson<UserProfile>(
      ProfileApiPaths.userProfile,
      body: patch.toJson(),
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          throw const ApiException(
            statusCode: 500,
            code: 'invalid_profile_response',
            text: 'Updated profile payload is missing required fields.',
          );
        }
        return UserProfile.fromJson(raw);
      },
    );
  }

  /// Uploads a PNG, JPEG, or WebP avatar up to 5 MiB to `POST /user/avatar/v1/`.
  ///
  /// Validates empty file, 5 MiB size limit, and magic bytes client-side before
  /// transmitting multipart field `file`.
  Future<ApiEnvelope<AvatarUploadResult>> uploadAvatar(
    AvatarUploadPayload payload,
  ) {
    final ProfileValidationError? validationError =
        AvatarValidation.validate(payload);
    if (validationError != null) {
      final int status = switch (validationError.code) {
        'avatar_too_large' => 413,
        'unsupported_avatar_type' => 415,
        _ => 422,
      };
      throw ApiException(
        statusCode: status,
        code: validationError.code,
        text: validationError.message,
        details: validationError.code == 'avatar_too_large'
            ? const <String, dynamic>{'max_bytes': AvatarValidation.maxBytes}
            : validationError.code == 'unsupported_avatar_type'
            ? const <String, dynamic>{
                'allowed_types': <String>[
                  'image/png',
                  'image/jpeg',
                  'image/webp',
                ],
              }
            : null,
      );
    }

    final AvatarImageType detected = AvatarValidation.detectImageType(
      payload.bytes,
    )!;
    final String safeFileName = payload.fileName.trim().isEmpty
        ? 'avatar.${detected.extension}'
        : payload.fileName.trim();

    return _gateway.postMultipartFile<AvatarUploadResult>(
      ProfileApiPaths.userAvatar,
      fieldName: 'file',
      bytes: payload.bytes,
      fileName: safeFileName,
      contentType: detected.mimeType,
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          throw const ApiException(
            statusCode: 500,
            code: 'invalid_avatar_response',
            text: 'Avatar upload payload is missing required fields.',
          );
        }
        return AvatarUploadResult.fromJson(raw);
      },
    );
  }

  /// Removes the authenticated user's avatar via `DELETE /user/avatar/v1/`.
  Future<ApiEnvelope<AvatarDeleteResult>> deleteAvatar() {
    return _gateway.deleteJson<AvatarDeleteResult>(
      ProfileApiPaths.userAvatar,
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          throw const ApiException(
            statusCode: 500,
            code: 'invalid_avatar_response',
            text: 'Avatar deletion payload is missing required fields.',
          );
        }
        return AvatarDeleteResult.fromJson(raw);
      },
    );
  }

  /// Fetches the cached shared avatar stream from `GET /user/avatar/v1/{user_uuid_id}`.
  ///
  /// Supports conditional `If-None-Match` validation (HTTP 304).
  Future<AvatarFetchResult> getAvatar(
    String userUuidId, {
    String? ifNoneMatch,
  }) async {
    if (!ProfileValidation.isValidUserUuid(userUuidId)) {
      throw const ApiException(
        statusCode: 404,
        code: 'avatar_not_found',
        text: 'User avatar not found.',
      );
    }

    final Map<String, String> headers = <String, String>{
      if (ifNoneMatch != null && ifNoneMatch.trim().isNotEmpty)
        'If-None-Match': ifNoneMatch.trim(),
    };
    final GatewayBinaryResponse response = await _gateway.getBinary(
      ProfileApiPaths.userAvatarById(userUuidId),
      headers: headers,
    );

    if (response.statusCode == 304) {
      return AvatarFetchResult(
        notModified: true,
        etag: response.header('etag'),
        cacheControl: response.header('cache-control'),
      );
    }

    if (response.statusCode == 200) {
      return AvatarFetchResult(
        bytes: response.bytes,
        contentType: response.header('content-type'),
        etag: response.header('etag'),
        cacheControl: response.header('cache-control'),
        notModified: false,
      );
    }

    final String bodyText = utf8.decode(
      response.bytes,
      allowMalformed: true,
    );
    final ApiEnvelope<Object?> errorEnvelope = ApiEnvelope.parse<Object?>(
      statusCode: response.statusCode,
      rawBody: bodyText,
    );
    throw ApiException.fromEnvelope(errorEnvelope);
  }

  /// Reads backward-compatible legacy account info from `GET /user/info/v1/`.
  Future<ApiEnvelope<LegacyUserInfo>> getLegacyUserInfo() {
    return _gateway.getJson<LegacyUserInfo>(
      ProfileApiPaths.userInfo,
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          throw const ApiException(
            statusCode: 500,
            code: 'invalid_user_info_response',
            text: 'User information payload is missing required fields.',
          );
        }
        return LegacyUserInfo.fromJson(raw);
      },
    );
  }

  /// Updates legacy account fields through `PATCH /user/info/v1/`.
  Future<ApiEnvelope<Object?>> patchLegacyUserInfo({
    String? firstName,
    String? lastName,
    String? phoneNumber,
  }) {
    return _gateway.patchJson<Object?>(
      ProfileApiPaths.userInfo,
      body: <String, dynamic>{
        'first_name': firstName,
        'last_name': lastName,
        'phone_number': phoneNumber,
      },
    );
  }
}
