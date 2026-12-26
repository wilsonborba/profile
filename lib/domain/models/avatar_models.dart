import 'package:flutter/foundation.dart';

/// Allowed avatar image formats verified by magic bytes on client and server.
enum AvatarImageType {
  png('image/png', 'png'),
  jpeg('image/jpeg', 'jpg'),
  webp('image/webp', 'webp');

  const AvatarImageType(this.mimeType, this.extension);

  final String mimeType;
  final String extension;
}

/// Immutable multipart upload input for `POST /user/avatar/v1/`.
@immutable
class AvatarUploadPayload {
  AvatarUploadPayload({
    required Uint8List bytes,
    required this.fileName,
    this.declaredContentType,
  }) : bytes = Uint8List.fromList(bytes);

  final Uint8List bytes;
  final String fileName;
  final String? declaredContentType;

  int get sizeBytes => bytes.length;
  bool get isEmpty => bytes.isEmpty;
}

/// Response payload from `POST /user/avatar/v1/`.
@immutable
class AvatarUploadResult {
  const AvatarUploadResult({
    required this.userUuidId,
    required this.avatarReference,
    required this.avatarUrl,
    required this.contentType,
    required this.sizeBytes,
    required this.updatedAt,
  });

  final String userUuidId;
  final String avatarReference;
  final String avatarUrl;
  final String contentType;
  final int sizeBytes;
  final DateTime updatedAt;

  factory AvatarUploadResult.fromJson(Map<String, dynamic> json) {
    final String rawUpdated = (json['updated_at'] as String? ?? '').trim();
    return AvatarUploadResult(
      userUuidId: (json['user_uuid_id'] as String? ?? '').trim(),
      avatarReference: (json['avatar_reference'] as String? ?? '').trim(),
      avatarUrl: (json['avatar_url'] as String? ?? '').trim(),
      contentType: (json['content_type'] as String? ?? '').trim(),
      sizeBytes: json['size_bytes'] is num
          ? (json['size_bytes'] as num).toInt()
          : 0,
      updatedAt: DateTime.tryParse(rawUpdated) ?? DateTime.now().toUtc(),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AvatarUploadResult &&
          runtimeType == other.runtimeType &&
          userUuidId == other.userUuidId &&
          avatarReference == other.avatarReference &&
          avatarUrl == other.avatarUrl &&
          contentType == other.contentType &&
          sizeBytes == other.sizeBytes &&
          updatedAt.isAtSameMomentAs(other.updatedAt);

  @override
  int get hashCode => Object.hash(
    userUuidId,
    avatarReference,
    avatarUrl,
    contentType,
    sizeBytes,
    updatedAt.toUtc(),
  );
}

/// Response payload from `DELETE /user/avatar/v1/`.
@immutable
class AvatarDeleteResult {
  const AvatarDeleteResult({
    required this.userUuidId,
    required this.avatarReference,
    required this.avatarUrl,
    required this.removed,
  });

  final String userUuidId;
  final String? avatarReference;
  final String? avatarUrl;
  final bool removed;

  factory AvatarDeleteResult.fromJson(Map<String, dynamic> json) {
    return AvatarDeleteResult(
      userUuidId: (json['user_uuid_id'] as String? ?? '').trim(),
      avatarReference: json['avatar_reference'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      removed: json['removed'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AvatarDeleteResult &&
          runtimeType == other.runtimeType &&
          userUuidId == other.userUuidId &&
          avatarReference == other.avatarReference &&
          avatarUrl == other.avatarUrl &&
          removed == other.removed;

  @override
  int get hashCode => Object.hash(
    userUuidId,
    avatarReference,
    avatarUrl,
    removed,
  );
}

/// Cached avatar stream result returned by `GET /user/avatar/v1/{user_uuid_id}`.
@immutable
class AvatarFetchResult {
  AvatarFetchResult({
    Uint8List? bytes,
    this.contentType,
    this.etag,
    this.cacheControl,
    this.notModified = false,
  }) : bytes = bytes == null ? null : Uint8List.fromList(bytes);

  final Uint8List? bytes;
  final String? contentType;
  final String? etag;
  final String? cacheControl;
  final bool notModified;
}
