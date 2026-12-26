import 'package:flutter/foundation.dart';

/// Allowed values for `user_profile_details.theme_mode`.
enum ProfileThemeMode {
  system('system'),
  light('light'),
  dark('dark');

  const ProfileThemeMode(this.apiValue);

  final String apiValue;

  static ProfileThemeMode? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final ProfileThemeMode mode in ProfileThemeMode.values) {
      if (mode.apiValue == normalized) {
        return mode;
      }
    }
    return null;
  }

  static ProfileThemeMode fromApiValue(String? raw) {
    return tryParse(raw) ?? ProfileThemeMode.system;
  }
}

/// Distinguishes an omitted PATCH field from an explicit JSON `null` or value.
@immutable
class PatchField<T> {
  /// Field is omitted from the PATCH JSON object.
  const PatchField.absent()
    : isPresent = false,
      isExplicitNull = false,
      value = null;

  /// Field is explicitly serialized as JSON `null` to clear a nullable column.
  const PatchField.clear()
    : isPresent = true,
      isExplicitNull = true,
      value = null;

  /// Field is explicitly serialized with [value].
  const PatchField.value(T this.value)
    : isPresent = true,
      isExplicitNull = false;

  final bool isPresent;
  final bool isExplicitNull;
  final T? value;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PatchField<T> &&
          runtimeType == other.runtimeType &&
          isPresent == other.isPresent &&
          isExplicitNull == other.isExplicitNull &&
          value == other.value;

  @override
  int get hashCode => Object.hash(isPresent, isExplicitNull, value);
}

/// Connected Asodya application summary returned inside `GET /user/profile/v1/`.
@immutable
class ConnectedAppSummary {
  const ConnectedAppSummary({
    required this.appId,
    required this.name,
    required this.isActive,
    required this.origin,
    required this.hasActivity,
    required this.sessionCount,
    required this.lastSeenAt,
  });

  final String appId;
  final String name;
  final bool isActive;
  final String? origin;
  final bool hasActivity;
  final int sessionCount;
  final DateTime? lastSeenAt;

  factory ConnectedAppSummary.fromJson(Map<String, dynamic> json) {
    final String? rawLastSeen = _nullableString(json['last_seen_at']);
    return ConnectedAppSummary(
      appId: (json['app_id'] as String? ?? '').trim(),
      name: (json['name'] as String? ?? '').trim(),
      isActive: json['is_active'] as bool? ?? false,
      origin: _nullableString(json['origin']),
      hasActivity: json['has_activity'] as bool? ?? false,
      sessionCount: _parseInt(json['session_count']),
      lastSeenAt: rawLastSeen == null ? null : DateTime.tryParse(rawLastSeen),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'app_id': appId,
      'name': name,
      'is_active': isActive,
      'origin': origin,
      'has_activity': hasActivity,
      'session_count': sessionCount,
      'last_seen_at': lastSeenAt?.toUtc().toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConnectedAppSummary &&
          runtimeType == other.runtimeType &&
          appId == other.appId &&
          name == other.name &&
          isActive == other.isActive &&
          origin == other.origin &&
          hasActivity == other.hasActivity &&
          sessionCount == other.sessionCount &&
          _sameInstant(lastSeenAt, other.lastSeenAt);

  @override
  int get hashCode => Object.hash(
    appId,
    name,
    isActive,
    origin,
    hasActivity,
    sessionCount,
    lastSeenAt?.toUtc(),
  );
}

/// Normalized 1-to-1 user profile details matching `user_profile_details`.
@immutable
class UserProfileDetails {
  const UserProfileDetails({
    required this.userUuidId,
    this.avatarReference,
    this.avatarUrl,
    this.bio,
    this.addressLine,
    this.city,
    this.stateRegion,
    this.postalCode,
    this.countryCode,
    this.timezone,
    this.locale,
    this.themeMode = ProfileThemeMode.system,
    this.minimal3dMode = false,
    this.updatedAt,
  });

  final String userUuidId;
  final String? avatarReference;
  final String? avatarUrl;
  final String? bio;
  final String? addressLine;
  final String? city;
  final String? stateRegion;
  final String? postalCode;
  final String? countryCode;
  final String? timezone;
  final String? locale;
  final ProfileThemeMode themeMode;
  final bool minimal3dMode;
  final DateTime? updatedAt;

  bool get hasAvatar =>
      (avatarReference != null && avatarReference!.isNotEmpty) ||
      (avatarUrl != null && avatarUrl!.isNotEmpty);

  factory UserProfileDetails.fromJson(Map<String, dynamic> json) {
    final String? rawUpdatedAt = _nullableString(json['updated_at']);
    return UserProfileDetails(
      userUuidId: (json['user_uuid_id'] as String? ?? '').trim(),
      avatarReference: _nullableString(json['avatar_reference']),
      avatarUrl: _nullableString(json['avatar_url']),
      bio: _nullableString(json['bio']),
      addressLine: _nullableString(json['address_line']),
      city: _nullableString(json['city']),
      stateRegion: _nullableString(json['state_region']),
      postalCode: _nullableString(json['postal_code']),
      countryCode: _nullableString(json['country_code']),
      timezone: _nullableString(json['timezone']),
      locale: _nullableString(json['locale']),
      themeMode: ProfileThemeMode.fromApiValue(json['theme_mode'] as String?),
      minimal3dMode: json['minimal_3d_mode'] as bool? ?? false,
      updatedAt: rawUpdatedAt == null ? null : DateTime.tryParse(rawUpdatedAt),
    );
  }

  UserProfileDetails copyWith({
    String? userUuidId,
    String? Function()? avatarReference,
    String? Function()? avatarUrl,
    String? Function()? bio,
    String? Function()? addressLine,
    String? Function()? city,
    String? Function()? stateRegion,
    String? Function()? postalCode,
    String? Function()? countryCode,
    String? Function()? timezone,
    String? Function()? locale,
    ProfileThemeMode? themeMode,
    bool? minimal3dMode,
    DateTime? Function()? updatedAt,
  }) {
    return UserProfileDetails(
      userUuidId: userUuidId ?? this.userUuidId,
      avatarReference:
          avatarReference != null ? avatarReference() : this.avatarReference,
      avatarUrl: avatarUrl != null ? avatarUrl() : this.avatarUrl,
      bio: bio != null ? bio() : this.bio,
      addressLine: addressLine != null ? addressLine() : this.addressLine,
      city: city != null ? city() : this.city,
      stateRegion: stateRegion != null ? stateRegion() : this.stateRegion,
      postalCode: postalCode != null ? postalCode() : this.postalCode,
      countryCode: countryCode != null ? countryCode() : this.countryCode,
      timezone: timezone != null ? timezone() : this.timezone,
      locale: locale != null ? locale() : this.locale,
      themeMode: themeMode ?? this.themeMode,
      minimal3dMode: minimal3dMode ?? this.minimal3dMode,
      updatedAt: updatedAt != null ? updatedAt() : this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'user_uuid_id': userUuidId,
      'avatar_reference': avatarReference,
      'avatar_url': avatarUrl,
      'bio': bio,
      'address_line': addressLine,
      'city': city,
      'state_region': stateRegion,
      'postal_code': postalCode,
      'country_code': countryCode,
      'timezone': timezone,
      'locale': locale,
      'theme_mode': themeMode.apiValue,
      'minimal_3d_mode': minimal3dMode,
      'updated_at': updatedAt?.toUtc().toIso8601String(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfileDetails &&
          runtimeType == other.runtimeType &&
          userUuidId == other.userUuidId &&
          avatarReference == other.avatarReference &&
          avatarUrl == other.avatarUrl &&
          bio == other.bio &&
          addressLine == other.addressLine &&
          city == other.city &&
          stateRegion == other.stateRegion &&
          postalCode == other.postalCode &&
          countryCode == other.countryCode &&
          timezone == other.timezone &&
          locale == other.locale &&
          themeMode == other.themeMode &&
          minimal3dMode == other.minimal3dMode &&
          _sameInstant(updatedAt, other.updatedAt);

  @override
  int get hashCode => Object.hash(
    userUuidId,
    avatarReference,
    avatarUrl,
    bio,
    addressLine,
    city,
    stateRegion,
    postalCode,
    countryCode,
    timezone,
    locale,
    themeMode,
    minimal3dMode,
    updatedAt?.toUtc(),
  );
}

/// Merged response payload from `GET /user/profile/v1/` and `PATCH /user/profile/v1/`.
@immutable
class UserProfile {
  UserProfile({
    required this.userUuidId,
    required this.email,
    this.username,
    this.firstName,
    this.lastName,
    this.phoneNumber,
    required this.accessLevel,
    required this.isActive,
    this.lastLogin,
    this.dateJoined,
    required this.details,
    List<ConnectedAppSummary> connectedApps = const <ConnectedAppSummary>[],
  }) : connectedApps = List<ConnectedAppSummary>.unmodifiable(connectedApps);

  final String userUuidId;
  final String email;
  final String? username;
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final int accessLevel;
  final bool isActive;
  final String? lastLogin;
  final String? dateJoined;
  final UserProfileDetails details;
  final List<ConnectedAppSummary> connectedApps;

  String? get avatarReference => details.avatarReference;
  String? get avatarUrl => details.avatarUrl;
  String? get bio => details.bio;
  String? get addressLine => details.addressLine;
  String? get city => details.city;
  String? get stateRegion => details.stateRegion;
  String? get postalCode => details.postalCode;
  String? get countryCode => details.countryCode;
  String? get timezone => details.timezone;
  String? get locale => details.locale;
  ProfileThemeMode get themeMode => details.themeMode;
  bool get minimal3dMode => details.minimal3dMode;
  DateTime? get updatedAt => details.updatedAt;
  bool get hasAvatar => details.hasAvatar;

  /// Combines first and last names when set.
  String get fullName {
    final List<String> parts = <String>[
      if (firstName != null && firstName!.trim().isNotEmpty) firstName!.trim(),
      if (lastName != null && lastName!.trim().isNotEmpty) lastName!.trim(),
    ];
    return parts.join(' ');
  }

  /// Resolves the best visible account label in priority order: full name,
  /// username, email.
  String get displayName {
    if (fullName.isNotEmpty) {
      return fullName;
    }
    if (username != null && username!.trim().isNotEmpty) {
      return username!.trim();
    }
    return email;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final List<ConnectedAppSummary> apps = <ConnectedAppSummary>[];
    final Object? rawApps = json['connected_apps'];
    if (rawApps is List<dynamic>) {
      for (final Object? entry in rawApps) {
        if (entry is Map<String, dynamic>) {
          apps.add(ConnectedAppSummary.fromJson(entry));
        }
      }
    }

    return UserProfile(
      userUuidId: (json['user_uuid_id'] as String? ?? '').trim(),
      email: (json['email'] as String? ?? '').trim(),
      username: _nullableString(json['username']),
      firstName: _nullableString(json['first_name']),
      lastName: _nullableString(json['last_name']),
      phoneNumber: _nullableString(json['phone_number']),
      accessLevel: _parseInt(json['access_level']),
      isActive: json['is_active'] as bool? ?? true,
      lastLogin: _nullableString(json['last_login']),
      dateJoined: _nullableString(json['date_joined']),
      details: UserProfileDetails.fromJson(json),
      connectedApps: apps,
    );
  }

  UserProfile copyWith({
    String? userUuidId,
    String? email,
    String? Function()? username,
    String? Function()? firstName,
    String? Function()? lastName,
    String? Function()? phoneNumber,
    int? accessLevel,
    bool? isActive,
    String? Function()? lastLogin,
    String? Function()? dateJoined,
    UserProfileDetails? details,
    List<ConnectedAppSummary>? connectedApps,
  }) {
    return UserProfile(
      userUuidId: userUuidId ?? this.userUuidId,
      email: email ?? this.email,
      username: username != null ? username() : this.username,
      firstName: firstName != null ? firstName() : this.firstName,
      lastName: lastName != null ? lastName() : this.lastName,
      phoneNumber: phoneNumber != null ? phoneNumber() : this.phoneNumber,
      accessLevel: accessLevel ?? this.accessLevel,
      isActive: isActive ?? this.isActive,
      lastLogin: lastLogin != null ? lastLogin() : this.lastLogin,
      dateJoined: dateJoined != null ? dateJoined() : this.dateJoined,
      details: details ?? this.details,
      connectedApps: connectedApps ?? this.connectedApps,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'user_uuid_id': userUuidId,
      'email': email,
      'username': username,
      'first_name': firstName,
      'last_name': lastName,
      'phone_number': phoneNumber,
      'access_level': accessLevel,
      'is_active': isActive,
      'last_login': lastLogin,
      'date_joined': dateJoined,
      ...details.toJson(),
      'connected_apps': connectedApps.map((ConnectedAppSummary app) => app.toJson()).toList(),
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UserProfile &&
          runtimeType == other.runtimeType &&
          userUuidId == other.userUuidId &&
          email == other.email &&
          username == other.username &&
          firstName == other.firstName &&
          lastName == other.lastName &&
          phoneNumber == other.phoneNumber &&
          accessLevel == other.accessLevel &&
          isActive == other.isActive &&
          lastLogin == other.lastLogin &&
          dateJoined == other.dateJoined &&
          details == other.details &&
          listEquals(connectedApps, other.connectedApps);

  @override
  int get hashCode => Object.hash(
    userUuidId,
    email,
    username,
    firstName,
    lastName,
    phoneNumber,
    accessLevel,
    isActive,
    lastLogin,
    dateJoined,
    details,
    Object.hashAll(connectedApps),
  );
}

/// Backward-compatible projection returned by legacy `GET /user/info/v1/`.
@immutable
class LegacyUserInfo {
  const LegacyUserInfo({
    this.id,
    required this.userUuidId,
    required this.email,
    this.username,
    this.firstName,
    this.lastName,
    this.phoneNumber,
    required this.accessLevel,
    required this.isActive,
    this.lastLogin,
    this.dateJoined,
  });

  final int? id;
  final String userUuidId;
  final String email;
  final String? username;
  final String? firstName;
  final String? lastName;
  final String? phoneNumber;
  final int accessLevel;
  final bool isActive;
  final String? lastLogin;
  final String? dateJoined;

  factory LegacyUserInfo.fromJson(Map<String, dynamic> json) {
    final String uuid =
        _nullableString(json['user_uuid_id']) ??
        _nullableString(json['uuid_id']) ??
        '';
    return LegacyUserInfo(
      id: json['id'] is num ? (json['id'] as num).toInt() : null,
      userUuidId: uuid,
      email: (json['email'] as String? ?? '').trim(),
      username: _nullableString(json['username']),
      firstName: _nullableString(json['first_name']),
      lastName: _nullableString(json['last_name']),
      phoneNumber: _nullableString(json['phone_number']),
      accessLevel: _parseInt(json['access_level']),
      isActive: json['is_active'] as bool? ?? true,
      lastLogin: _nullableString(json['last_login']),
      dateJoined: _nullableString(json['date_joined']),
    );
  }
}

/// Typed partial update payload for `PATCH /user/profile/v1/`.
///
/// Mirrors Rust `#[serde(deny_unknown_fields)] ProfilePatch` exactly.
@immutable
class UserProfilePatch {
  const UserProfilePatch({
    this.firstName = const PatchField<String>.absent(),
    this.lastName = const PatchField<String>.absent(),
    this.phoneNumber = const PatchField<String>.absent(),
    this.bio = const PatchField<String>.absent(),
    this.addressLine = const PatchField<String>.absent(),
    this.city = const PatchField<String>.absent(),
    this.stateRegion = const PatchField<String>.absent(),
    this.postalCode = const PatchField<String>.absent(),
    this.countryCode = const PatchField<String>.absent(),
    this.timezone = const PatchField<String>.absent(),
    this.locale = const PatchField<String>.absent(),
    this.themeMode = const PatchField<String>.absent(),
    this.minimal3dMode = const PatchField<bool>.absent(),
  });

  final PatchField<String> firstName;
  final PatchField<String> lastName;
  final PatchField<String> phoneNumber;
  final PatchField<String> bio;
  final PatchField<String> addressLine;
  final PatchField<String> city;
  final PatchField<String> stateRegion;
  final PatchField<String> postalCode;
  final PatchField<String> countryCode;
  final PatchField<String> timezone;
  final PatchField<String> locale;
  final PatchField<String> themeMode;
  final PatchField<bool> minimal3dMode;

  bool get hasChanges =>
      firstName.isPresent ||
      lastName.isPresent ||
      phoneNumber.isPresent ||
      bio.isPresent ||
      addressLine.isPresent ||
      city.isPresent ||
      stateRegion.isPresent ||
      postalCode.isPresent ||
      countryCode.isPresent ||
      timezone.isPresent ||
      locale.isPresent ||
      themeMode.isPresent ||
      minimal3dMode.isPresent;

  bool get isEmpty => !hasChanges;

  /// Serializes only explicitly set fields to match `deny_unknown_fields`.
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> body = <String, dynamic>{};

    void putString(
      String key,
      PatchField<String> field, {
      String Function(String raw)? transform,
    }) {
      if (!field.isPresent) {
        return;
      }
      if (field.isExplicitNull) {
        body[key] = null;
        return;
      }
      final String raw = field.value ?? '';
      body[key] = transform != null ? transform(raw) : raw;
    }

    putString('first_name', firstName);
    putString('last_name', lastName);
    putString('phone_number', phoneNumber);
    putString('bio', bio);
    putString('address_line', addressLine);
    putString('city', city);
    putString('state_region', stateRegion);
    putString('postal_code', postalCode);
    putString(
      'country_code',
      countryCode,
      transform: (String raw) {
        final String trimmed = raw.trim();
        return trimmed.isEmpty ? '' : trimmed.toUpperCase();
      },
    );
    putString('timezone', timezone);
    putString('locale', locale);
    putString(
      'theme_mode',
      themeMode,
      transform: (String raw) => raw.trim().toLowerCase(),
    );

    if (minimal3dMode.isPresent) {
      body['minimal_3d_mode'] =
          minimal3dMode.isExplicitNull ? null : minimal3dMode.value;
    }

    return body;
  }
}

String? _nullableString(Object? value) {
  if (value is! String) {
    return null;
  }
  return value;
}

int _parseInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  return 0;
}

bool _sameInstant(DateTime? a, DateTime? b) {
  if (a == null && b == null) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return a.isAtSameMomentAs(b);
}
