import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:profile/domain/models/avatar_models.dart';
import 'package:profile/domain/models/legal_consent_status.dart';
import 'package:profile/domain/models/profile_validation.dart';
import 'package:profile/domain/models/user_profile.dart';

Uint8List _samplePngBytes() => Uint8List.fromList(<int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
]);

Uint8List _sampleJpegBytes() =>
    Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10]);

Uint8List _sampleWebpBytes() => Uint8List.fromList(<int>[
  0x52, 0x49, 0x46, 0x46, // RIFF
  0x24, 0x00, 0x00, 0x00, // size
  0x57, 0x45, 0x42, 0x50, // WEBP
  0x56, 0x50, 0x38, 0x20,
]);

void main() {
  group('UserProfile, UserProfileDetails, and ConnectedAppSummary', () {
    test('deserializes merged Rust GET /user/profile/v1/ payload accurately', () {
      final UserProfile profile = UserProfile.fromJson(<String, dynamic>{
        'user_uuid_id': 'usr-uuid-42',
        'email': 'member@asodya.com',
        'username': 'member42',
        'first_name': 'Alex',
        'last_name': 'Silva',
        'phone_number': '+66 81-555-0101',
        'access_level': 2,
        'is_active': true,
        'last_login': '2026-12-26T10:00:00Z',
        'date_joined': '2026-01-15T08:30:00Z',
        'avatar_reference': 'fsm:profile/user-usr-uuid-42/avatar.webp',
        'avatar_url': '/user/avatar/v1/usr-uuid-42',
        'bio': 'Distributed systems engineer.',
        'address_line': '100 Sukhumvit Rd',
        'city': 'Bangkok',
        'state_region': 'Bangkok',
        'postal_code': '10110',
        'country_code': 'TH',
        'timezone': 'Asia/Bangkok',
        'locale': 'en',
        'theme_mode': 'dark',
        'minimal_3d_mode': true,
        'updated_at': '2026-12-26T20:00:00Z',
        'connected_apps': <Map<String, dynamic>>[
          <String, dynamic>{
            'app_id': 'tasks',
            'name': 'Tasks',
            'is_active': true,
            'origin': 'https://tasks.asodya.com',
            'has_activity': true,
            'session_count': 12,
            'last_seen_at': '2026-12-26T19:45:00Z',
          },
          <String, dynamic>{
            'app_id': 'supports',
            'name': 'Supports',
            'is_active': true,
            'origin': 'https://supports.asodya.com',
            'has_activity': false,
            'session_count': 0,
            'last_seen_at': null,
          },
        ],
      });

      expect(profile.userUuidId, 'usr-uuid-42');
      expect(profile.displayName, 'Alex Silva');
      expect(profile.hasAvatar, isTrue);
      expect(profile.avatarUrl, '/user/avatar/v1/usr-uuid-42');
      expect(profile.details.countryCode, 'TH');
      expect(profile.themeMode, ProfileThemeMode.dark);
      expect(profile.minimal3dMode, isTrue);
      expect(profile.connectedApps.length, 2);
      expect(profile.connectedApps.first.appId, 'tasks');
      expect(profile.connectedApps.first.sessionCount, 12);
      expect(profile.connectedApps.last.hasActivity, isFalse);
      expect(
        () => profile.connectedApps.add(profile.connectedApps.first),
        throwsUnsupportedError,
      );
    });

    test('UserProfilePatch omits absent fields, serializes explicit null, and normalizes values', () {
      const UserProfilePatch patch = UserProfilePatch(
        firstName: PatchField<String>.value('Alex'),
        bio: PatchField<String>.clear(),
        countryCode: PatchField<String>.value('th'),
        themeMode: PatchField<String>.value('DARK'),
        minimal3dMode: PatchField<bool>.value(true),
      );

      final Map<String, dynamic> json = patch.toJson();
      expect(json.keys.toSet(), <String>{
        'first_name',
        'bio',
        'country_code',
        'theme_mode',
        'minimal_3d_mode',
      });
      expect(json['first_name'], 'Alex');
      expect(json.containsKey('bio'), isTrue);
      expect(json['bio'], isNull);
      expect(json['country_code'], 'TH');
      expect(json['theme_mode'], 'dark');
      expect(json['minimal_3d_mode'], isTrue);
    });
  });

  group('ProfileValidation rules', () {
    test('accepts valid timezone, locale, theme_mode, minimal_3d_mode, and contact fields', () {
      const UserProfilePatch patch = UserProfilePatch(
        firstName: PatchField<String>.value('Alex'),
        phoneNumber: PatchField<String>.value('+66 (2) 555-0199'),
        bio: PatchField<String>.value('Line 1\nLine 2\tTab ok'),
        countryCode: PatchField<String>.value('TH'),
        timezone: PatchField<String>.value('Asia/Bangkok'),
        locale: PatchField<String>.value('pt_BR'),
        themeMode: PatchField<String>.value('dark'),
        minimal3dMode: PatchField<bool>.value(false),
      );

      expect(ProfileValidation.validatePatch(patch), isEmpty);
    });

    test('rejects invalid timezone, locale, theme_mode, minimal_3d_mode, phone, and country_code', () {
      const UserProfilePatch invalidPatch = UserProfilePatch(
        firstName: PatchField<String>.value('Bad\nName'),
        phoneNumber: PatchField<String>.value('abc-123'),
        countryCode: PatchField<String>.value('12'),
        timezone: PatchField<String>.value('Asia Bangkok!'),
        locale: PatchField<String>.value('e'),
        themeMode: PatchField<String>.value('neon'),
        minimal3dMode: PatchField<bool>.clear(),
      );

      final List<ProfileValidationError> errors =
          ProfileValidation.validatePatch(invalidPatch);
      final Set<String> fields =
          errors.map((ProfileValidationError e) => e.field).toSet();

      expect(fields, <String>{
        'first_name',
        'phone_number',
        'country_code',
        'timezone',
        'locale',
        'theme_mode',
        'minimal_3d_mode',
      });
    });

    test('rejects null theme_mode explicitly', () {
      const UserProfilePatch patch = UserProfilePatch(
        themeMode: PatchField<String>.clear(),
      );
      final List<ProfileValidationError> errors =
          ProfileValidation.validatePatch(patch);
      expect(errors.length, 1);
      expect(errors.single.field, 'theme_mode');
    });
  });

  group('AvatarValidation rules (5 MiB limit and PNG/JPEG/WebP magic bytes)', () {
    test('detects PNG, JPEG, and WebP magic bytes and accepts payloads up to 5 MiB', () {
      expect(
        AvatarValidation.detectImageType(_samplePngBytes()),
        AvatarImageType.png,
      );
      expect(
        AvatarValidation.detectImageType(_sampleJpegBytes()),
        AvatarImageType.jpeg,
      );
      expect(
        AvatarValidation.detectImageType(_sampleWebpBytes()),
        AvatarImageType.webp,
      );

      final Uint8List exactMaxPng = Uint8List(AvatarValidation.maxBytes);
      exactMaxPng.setRange(0, 8, _samplePngBytes().sublist(0, 8));
      expect(
        AvatarValidation.validate(
          AvatarUploadPayload(bytes: exactMaxPng, fileName: 'max.png'),
        ),
        isNull,
      );
    });

    test('rejects empty files, payloads over 5 MiB, and unsupported image types', () {
      final ProfileValidationError? emptyErr = AvatarValidation.validate(
        AvatarUploadPayload(bytes: Uint8List(0), fileName: 'empty.png'),
      );
      expect(emptyErr?.code, 'empty_avatar_file');

      final Uint8List tooLargePng = Uint8List(AvatarValidation.maxBytes + 1);
      tooLargePng.setRange(0, 8, _samplePngBytes().sublist(0, 8));
      final ProfileValidationError? largeErr = AvatarValidation.validate(
        AvatarUploadPayload(bytes: tooLargePng, fileName: 'huge.png'),
      );
      expect(largeErr?.code, 'avatar_too_large');

      final ProfileValidationError? unsupportedErr = AvatarValidation.validate(
        AvatarUploadPayload(
          bytes: Uint8List.fromList('GIF89a......'.codeUnits),
          fileName: 'anim.gif',
        ),
      );
      expect(unsupportedErr?.code, 'unsupported_avatar_type');
    });
  });

  group('LegalConsentStatus', () {
    test('parses terms_of_service and privacy_policy status and updates immutably', () {
      final LegalConsentStatus status = LegalConsentStatus.fromJson(<String, dynamic>{
        'terms_of_service': <String, dynamic>{
          'accepted': true,
          'version': '2026-09-14',
          'accepted_at': '2026-10-01T12:00:00Z',
          'current_version': '2026-09-14',
        },
        'privacy_policy': <String, dynamic>{
          'accepted': false,
          'version': null,
          'accepted_at': null,
          'current_version': '2026-09-14',
        },
      });

      expect(status.allAccepted, isFalse);
      expect(status.termsOfService?.accepted, isTrue);
      expect(status.privacyPolicy?.accepted, isFalse);
      expect(status.pendingDocuments.length, 1);
      expect(status.pendingDocuments.single.documentType, 'privacy_policy');

      final LegalConsentStatus updated = status.withUpdatedDocument(
        LegalDocumentConsent(
          documentType: LegalDocumentType.privacyPolicy.apiValue,
          accepted: true,
          version: '2026-09-14',
          acceptedAt: DateTime.utc(2026, 12, 26, 20, 0),
          currentVersion: '2026-09-14',
        ),
      );

      expect(updated.allAccepted, isTrue);
      expect(updated.pendingDocuments, isEmpty);
      expect(status.allAccepted, isFalse);
    });

    test('marks allAccepted false when accepted version lags behind current_version', () {
      final LegalConsentStatus stale = LegalConsentStatus.fromJson(<String, dynamic>{
        'terms_of_service': <String, dynamic>{
          'accepted': true,
          'version': '2026-01-01',
          'accepted_at': '2026-02-01T00:00:00Z',
          'current_version': '2026-09-14',
        },
        'privacy_policy': <String, dynamic>{
          'accepted': true,
          'version': '2026-09-14',
          'accepted_at': '2026-10-01T00:00:00Z',
          'current_version': '2026-09-14',
        },
      });

      expect(stale.termsOfService?.requiresAcceptance, isTrue);
      expect(stale.allAccepted, isFalse);
      expect(stale.pendingDocuments.length, 1);
      expect(stale.pendingDocuments.single.documentType, 'terms_of_service');
    });
  });
}
