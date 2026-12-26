import 'package:flutter/foundation.dart';

import '../../core/settings.dart';
import 'avatar_models.dart';
import 'user_profile.dart';

/// Domain validation error mirroring Rust `api_for_apps` field rules.
@immutable
class ProfileValidationError {
  const ProfileValidationError({
    required this.field,
    required this.code,
    required this.message,
  });

  final String field;
  final String code;
  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ProfileValidationError &&
          runtimeType == other.runtimeType &&
          field == other.field &&
          code == other.code &&
          message == other.message;

  @override
  int get hashCode => Object.hash(field, code, message);

  @override
  String toString() => 'ProfileValidationError($field, $code): $message';
}

/// Client-side avatar file validation matching Rust `profile::upload_avatar`.
abstract final class AvatarValidation {
  static const int maxBytes = ProfileSettings.maxAvatarBytes;

  static const List<int> _pngMagic = <int>[
    0x89,
    0x50,
    0x4E,
    0x47,
    0x0D,
    0x0A,
    0x1A,
    0x0A,
  ];
  static const List<int> _jpegMagic = <int>[0xFF, 0xD8, 0xFF];

  /// Detects PNG, JPEG, or WebP strictly from leading magic bytes.
  static AvatarImageType? detectImageType(Uint8List bytes) {
    if (bytes.length >= 8) {
      bool isPng = true;
      for (int i = 0; i < _pngMagic.length; i++) {
        if (bytes[i] != _pngMagic[i]) {
          isPng = false;
          break;
        }
      }
      if (isPng) {
        return AvatarImageType.png;
      }
    }

    if (bytes.length >= 3 &&
        bytes[0] == _jpegMagic[0] &&
        bytes[1] == _jpegMagic[1] &&
        bytes[2] == _jpegMagic[2]) {
      return AvatarImageType.jpeg;
    }

    // RIFF....WEBP
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return AvatarImageType.webp;
    }

    return null;
  }

  /// Validates [payload] against empty, 5 MiB limit, and PNG/JPEG/WebP magic bytes.
  ///
  /// Returns `null` when valid, or a [ProfileValidationError] when rejected.
  static ProfileValidationError? validate(AvatarUploadPayload payload) {
    if (payload.bytes.isEmpty) {
      return const ProfileValidationError(
        field: 'file',
        code: 'empty_avatar_file',
        message: 'Avatar file must not be empty.',
      );
    }
    if (payload.bytes.length > maxBytes) {
      return const ProfileValidationError(
        field: 'file',
        code: 'avatar_too_large',
        message: 'Avatar exceeds the maximum allowed size of 5 MiB.',
      );
    }
    if (detectImageType(payload.bytes) == null) {
      return const ProfileValidationError(
        field: 'file',
        code: 'unsupported_avatar_type',
        message: 'Avatar must be a valid PNG, JPEG, or WebP image.',
      );
    }
    return null;
  }
}

/// Client-side profile patch validation matching Rust `api_for_apps/src/domain/services/profile.rs`.
abstract final class ProfileValidation {
  static final RegExp _userUuidPattern = RegExp(r'^[A-Za-z0-9_-]{1,64}$');
  static final RegExp _phonePattern = RegExp(r'^[0-9+\- ()]{1,32}$');
  static final RegExp _countryCodePattern = RegExp(r'^[A-Za-z]{2,8}$');
  static final RegExp _timezonePattern = RegExp(r'^[A-Za-z0-9/_+-]{1,64}$');
  static final RegExp _localePattern = RegExp(r'^[A-Za-z0-9_-]{2,16}$');

  /// Checks whether [userUuidId] matches the gateway UUID path constraint.
  static bool isValidUserUuid(String userUuidId) {
    return _userUuidPattern.hasMatch(userUuidId);
  }

  /// Validates all present fields in [patch]. Returns an empty list when valid.
  static List<ProfileValidationError> validatePatch(UserProfilePatch patch) {
    final List<ProfileValidationError> errors = <ProfileValidationError>[];

    _validateSingleLine(errors, 'first_name', patch.firstName, 150);
    _validateSingleLine(errors, 'last_name', patch.lastName, 150);
    _validatePhone(errors, patch.phoneNumber);
    _validateBio(errors, patch.bio);
    _validateSingleLine(errors, 'address_line', patch.addressLine, 255);
    _validateSingleLine(errors, 'city', patch.city, 120);
    _validateSingleLine(errors, 'state_region', patch.stateRegion, 120);
    _validateSingleLine(errors, 'postal_code', patch.postalCode, 32);
    _validateCountryCode(errors, patch.countryCode);
    _validateTimezone(errors, patch.timezone);
    _validateLocale(errors, patch.locale);
    _validateThemeMode(errors, patch.themeMode);
    _validateMinimal3dMode(errors, patch.minimal3dMode);

    return List<ProfileValidationError>.unmodifiable(errors);
  }

  static bool _containsControlChar(String raw, {bool allowMultilineWhitespace = false}) {
    for (final int rune in raw.runes) {
      final bool isControl = rune < 0x20 || (rune >= 0x7F && rune <= 0x9F);
      if (!isControl) {
        continue;
      }
      if (allowMultilineWhitespace &&
          (rune == 0x0A || rune == 0x0D || rune == 0x09)) {
        continue;
      }
      return true;
    }
    return false;
  }

  static void _validateSingleLine(
    List<ProfileValidationError> errors,
    String field,
    PatchField<String> patch,
    int maxChars,
  ) {
    if (!patch.isPresent || patch.isExplicitNull) {
      return;
    }
    final String raw = patch.value ?? '';
    if (_containsControlChar(raw)) {
      errors.add(
        ProfileValidationError(
          field: field,
          code: 'invalid_profile_data',
          message: 'Must not contain control characters.',
        ),
      );
      return;
    }
    final String trimmed = raw.trim();
    if (trimmed.runes.length > maxChars) {
      errors.add(
        ProfileValidationError(
          field: field,
          code: 'invalid_profile_data',
          message: 'Must have at most $maxChars characters.',
        ),
      );
    }
  }

  static void _validateBio(
    List<ProfileValidationError> errors,
    PatchField<String> patch,
  ) {
    if (!patch.isPresent || patch.isExplicitNull) {
      return;
    }
    final String raw = patch.value ?? '';
    if (_containsControlChar(raw, allowMultilineWhitespace: true)) {
      errors.add(
        const ProfileValidationError(
          field: 'bio',
          code: 'invalid_profile_data',
          message: 'Must not contain disallowed control characters.',
        ),
      );
      return;
    }
    final String trimmed = raw.trim();
    if (trimmed.runes.length > 2000) {
      errors.add(
        const ProfileValidationError(
          field: 'bio',
          code: 'invalid_profile_data',
          message: 'Must have at most 2000 characters.',
        ),
      );
    }
  }

  static void _validatePhone(
    List<ProfileValidationError> errors,
    PatchField<String> patch,
  ) {
    if (!patch.isPresent || patch.isExplicitNull) {
      return;
    }
    final String trimmed = (patch.value ?? '').trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (!_phonePattern.hasMatch(trimmed)) {
      errors.add(
        const ProfileValidationError(
          field: 'phone_number',
          code: 'invalid_profile_data',
          message:
              'Must be up to 32 characters using digits, spaces, +, -, (, or ).',
        ),
      );
    }
  }

  static void _validateCountryCode(
    List<ProfileValidationError> errors,
    PatchField<String> patch,
  ) {
    if (!patch.isPresent || patch.isExplicitNull) {
      return;
    }
    final String trimmed = (patch.value ?? '').trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (!_countryCodePattern.hasMatch(trimmed)) {
      errors.add(
        const ProfileValidationError(
          field: 'country_code',
          code: 'invalid_profile_data',
          message: 'Must contain 2 to 8 ASCII letters.',
        ),
      );
    }
  }

  static void _validateTimezone(
    List<ProfileValidationError> errors,
    PatchField<String> patch,
  ) {
    if (!patch.isPresent || patch.isExplicitNull) {
      return;
    }
    final String trimmed = (patch.value ?? '').trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (!_timezonePattern.hasMatch(trimmed)) {
      errors.add(
        const ProfileValidationError(
          field: 'timezone',
          code: 'invalid_profile_data',
          message:
              'Must be a valid timezone identifier up to 64 ASCII characters.',
        ),
      );
    }
  }

  static void _validateLocale(
    List<ProfileValidationError> errors,
    PatchField<String> patch,
  ) {
    if (!patch.isPresent || patch.isExplicitNull) {
      return;
    }
    final String trimmed = (patch.value ?? '').trim();
    if (trimmed.isEmpty) {
      return;
    }
    if (!_localePattern.hasMatch(trimmed)) {
      errors.add(
        const ProfileValidationError(
          field: 'locale',
          code: 'invalid_profile_data',
          message:
              'Must be a valid locale tag between 2 and 16 ASCII characters.',
        ),
      );
    }
  }

  static void _validateThemeMode(
    List<ProfileValidationError> errors,
    PatchField<String> patch,
  ) {
    if (!patch.isPresent) {
      return;
    }
    if (patch.isExplicitNull) {
      errors.add(
        const ProfileValidationError(
          field: 'theme_mode',
          code: 'invalid_profile_data',
          message: 'Must not be null. Expected one of: system, light, dark.',
        ),
      );
      return;
    }
    if (ProfileThemeMode.tryParse(patch.value) == null) {
      errors.add(
        const ProfileValidationError(
          field: 'theme_mode',
          code: 'invalid_profile_data',
          message: 'Expected one of: system, light, dark.',
        ),
      );
    }
  }

  static void _validateMinimal3dMode(
    List<ProfileValidationError> errors,
    PatchField<bool> patch,
  ) {
    if (!patch.isPresent) {
      return;
    }
    if (patch.isExplicitNull || patch.value == null) {
      errors.add(
        const ProfileValidationError(
          field: 'minimal_3d_mode',
          code: 'invalid_profile_data',
          message: 'Must be a boolean value.',
        ),
      );
    }
  }
}
