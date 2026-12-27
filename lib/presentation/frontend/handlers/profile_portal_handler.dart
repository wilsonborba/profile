import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../../../core/i18n/profile_strings.dart';
import '../../../core/utils/version_loader.dart';
import '../../../dal/local/browser_platform.dart';
import '../../../domain/models/avatar_models.dart';
import '../../../domain/models/legal_consent_status.dart';
import '../../../domain/models/profile_validation.dart';
import '../../../domain/models/user_profile.dart';
import '../../../domain/services/profile_controller.dart';

/// Primary sections inside the Auth-First Profile workspace shell.
enum ProfileSection {
  account(
    id: 'account',
    label: 'Account',
    route: '/account',
    title: 'Account and Profile',
    subtitle: 'Manage your identity details, address, and shared preferences.',
  ),
  avatar(
    id: 'avatar',
    label: 'Avatar',
    route: '/avatar',
    title: 'Shared Avatar',
    subtitle: 'Upload or remove the profile photo used across all Asodya apps.',
  ),
  apps(
    id: 'apps',
    label: 'Connected Apps',
    route: '/apps',
    title: 'Connected Apps',
    subtitle: 'Review active Asodya applications and launch any connected workspace.',
  ),
  legal(
    id: 'legal',
    label: 'Legal & Privacy',
    route: '/legal',
    title: 'Legal and Privacy Consent',
    subtitle: 'Review acceptance records for shared Asodya terms and privacy policies.',
  );

  const ProfileSection({
    required this.id,
    required this.label,
    required this.route,
    required this.title,
    required this.subtitle,
  });

  final String id;
  final String label;
  final String route;
  final String title;
  final String subtitle;

  static ProfileSection fromId(String id) {
    for (final ProfileSection section in ProfileSection.values) {
      if (section.id == id) {
        return section;
      }
    }
    return ProfileSection.account;
  }
}

/// Immutable form draft covering all 13 editable fields of `PATCH /user/profile/v1/`.
class ProfileFormDraft {
  const ProfileFormDraft({
    required this.firstName,
    required this.lastName,
    required this.phoneNumber,
    required this.bio,
    required this.addressLine,
    required this.city,
    required this.stateRegion,
    required this.postalCode,
    required this.countryCode,
    required this.timezone,
    required this.locale,
    required this.themeMode,
    required this.minimal3dMode,
  });

  factory ProfileFormDraft.fromProfile(UserProfile profile) {
    return ProfileFormDraft(
      firstName: profile.firstName ?? '',
      lastName: profile.lastName ?? '',
      phoneNumber: profile.phoneNumber ?? '',
      bio: profile.bio ?? '',
      addressLine: profile.addressLine ?? '',
      city: profile.city ?? '',
      stateRegion: profile.stateRegion ?? '',
      postalCode: profile.postalCode ?? '',
      countryCode: profile.countryCode ?? '',
      timezone: profile.timezone ?? '',
      locale: profile.locale ?? '',
      themeMode: profile.themeMode,
      minimal3dMode: profile.minimal3dMode,
    );
  }

  final String firstName;
  final String lastName;
  final String phoneNumber;
  final String bio;
  final String addressLine;
  final String city;
  final String stateRegion;
  final String postalCode;
  final String countryCode;
  final String timezone;
  final String locale;
  final ProfileThemeMode themeMode;
  final bool minimal3dMode;

  /// Builds a minimal typed [UserProfilePatch] containing only fields changed
  /// relative to [baseline].
  UserProfilePatch diffAgainst(UserProfile baseline) {
    return UserProfilePatch(
      firstName: _diffText(baseline.firstName, firstName),
      lastName: _diffText(baseline.lastName, lastName),
      phoneNumber: _diffText(baseline.phoneNumber, phoneNumber),
      bio: _diffText(baseline.bio, bio),
      addressLine: _diffText(baseline.addressLine, addressLine),
      city: _diffText(baseline.city, city),
      stateRegion: _diffText(baseline.stateRegion, stateRegion),
      postalCode: _diffText(baseline.postalCode, postalCode),
      countryCode: _diffCountryCode(baseline.countryCode, countryCode),
      timezone: _diffText(baseline.timezone, timezone),
      locale: _diffText(baseline.locale, locale),
      themeMode: themeMode == baseline.themeMode
          ? const PatchField<String>.absent()
          : PatchField<String>.value(themeMode.apiValue),
      minimal3dMode: minimal3dMode == baseline.minimal3dMode
          ? const PatchField<bool>.absent()
          : PatchField<bool>.value(minimal3dMode),
    );
  }

  /// Validates the draft diff against [ProfileValidation] and maps `field -> message`.
  Map<String, String> validateAgainst(UserProfile baseline) {
    final UserProfilePatch patch = diffAgainst(baseline);
    if (patch.isEmpty) {
      return const <String, String>{};
    }
    final List<ProfileValidationError> errors =
        ProfileValidation.validatePatch(patch);
    return <String, String>{
      for (final ProfileValidationError error in errors)
        error.field: error.message,
    };
  }

  static PatchField<String> _diffText(String? original, String current) {
    final String baseNormalized = (original ?? '').trim();
    final String nextNormalized = current.trim();
    if (baseNormalized == nextNormalized) {
      return const PatchField<String>.absent();
    }
    if (nextNormalized.isEmpty) {
      return const PatchField<String>.clear();
    }
    return PatchField<String>.value(current);
  }

  static PatchField<String> _diffCountryCode(String? original, String current) {
    final String baseNormalized = (original ?? '').trim().toUpperCase();
    final String nextNormalized = current.trim().toUpperCase();
    if (baseNormalized == nextNormalized) {
      return const PatchField<String>.absent();
    }
    if (nextNormalized.isEmpty) {
      return const PatchField<String>.clear();
    }
    return PatchField<String>.value(nextNormalized);
  }
}

/// Presentation descriptor for a quick-launch ecosystem application card.
class EcosystemAppEntry {
  const EcosystemAppEntry({
    required this.appId,
    required this.name,
    required this.origin,
    required this.description,
  });

  final AsodyaAppId appId;
  final String name;
  final Uri origin;
  final String description;
}

/// Presentation handler coordinating authenticated Profile portal interactions
/// with [ProfileController] without placing business logic in UI widgets.
class ProfilePortalHandler {
  const ProfilePortalHandler(this.controller);

  final ProfileController controller;

  static final List<EcosystemAppEntry> quickLaunchDirectory =
      <EcosystemAppEntry>[
        EcosystemAppEntry(
          appId: AsodyaAppId.oryzelo,
          name: 'Oryzelo',
          origin: Uri.parse('https://oryzelo.asodya.com'),
          description: 'Competitive ranking and ELO leaderboard workspace.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.tasks,
          name: 'Tasks',
          origin: Uri.parse('https://tasks.asodya.com'),
          description: 'Personal task lists, boards, calendars, and goals.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.supports,
          name: 'Supports',
          origin: Uri.parse('https://supports.asodya.com'),
          description: 'Support tickets, replies, and attachment history.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.annotations,
          name: 'Annotations',
          origin: Uri.parse('https://annotations.asodya.com'),
          description: 'Notes, ink canvas, and instant editing workspace.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.certifications,
          name: 'Certifications',
          origin: Uri.parse('https://certifications.asodya.com'),
          description: 'Study plans, practice exams, and progress tracking.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.cortex,
          name: 'Cortex',
          origin: Uri.parse('https://cortex.asodya.com'),
          description: 'Interactive assistant and voice transcription tools.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.reports,
          name: 'Reports',
          origin: Uri.parse('https://reports.asodya.com'),
          description: 'Statistical dashboards and quantitative analytics.',
        ),
        EcosystemAppEntry(
          appId: AsodyaAppId.parallax,
          name: 'Parallax',
          origin: Uri.parse('https://parallax.asodya.com'),
          description: 'Structured side-by-side comparison workspace.',
        ),
      ];

  /// Maps the active [UserProfile] to `asodya_ui`'s [AsodyaUserProfile]
  /// with cache-busted `/user/avatar/v1/{user_uuid_id}` resolution.
  AsodyaUserProfile buildShellUser(UserProfile profile) {
    String? avatarOverride = controller.currentAvatarUri?.toString();
    if (avatarOverride == null && controller.avatarVersion > 0) {
      final Uri? base = controller.baseAvatarEndpointUri;
      if (base != null) {
        avatarOverride = base
            .replace(
              queryParameters: <String, String>{
                ...base.queryParameters,
                'v': '${controller.avatarVersion}',
              },
            )
            .toString();
      }
    }
    return AsodyaUserProfile(
      userUuidId: profile.userUuidId,
      displayName: profile.displayName,
      email: profile.email,
      accessLevel: profile.accessLevel,
      avatarUrl: avatarOverride,
      avatarUrlOverride: avatarOverride,
    );
  }

  /// Active localized copy for the current controller language.
  ProfileStrings get strings => controller.strings;

  /// Switches the active UI language (`en`, `pt`, or `th`).
  void selectLanguage(String code) => controller.setLanguage(code);

  /// Saves modified profile fields via `PATCH /user/profile/v1/`.
  Future<bool> saveDraft(UserProfile baseline, ProfileFormDraft draft) {
    final UserProfilePatch patch = draft.diffAgainst(baseline);
    return controller.updateProfile(patch);
  }

  /// Opens the browser image picker, validates PNG/JPEG/WebP up to 5 MiB,
  /// uploads via `POST /user/avatar/v1/`, and evicts stale image cache entries.
  Future<AvatarUploadResult?> pickAndUploadAvatar() async {
    final PickedBrowserFile? picked = await controller.pickAvatarFile();
    if (picked == null) {
      return null;
    }
    return uploadAvatarBytes(
      AvatarUploadPayload(
        bytes: picked.bytes,
        fileName: picked.fileName,
        declaredContentType: picked.contentType,
      ),
    );
  }

  /// Uploads an explicit [AvatarUploadPayload] and evicts prior cached avatars.
  Future<AvatarUploadResult?> uploadAvatarBytes(
    AvatarUploadPayload payload,
  ) async {
    final Uri? previousUri = controller.currentAvatarUri;
    final Uri? baseUri = controller.baseAvatarEndpointUri;
    final AvatarUploadResult? result = await controller.uploadAvatar(payload);
    if (result != null) {
      await _evictAvatarUrls(<Uri?>[
        previousUri,
        baseUri,
        controller.currentAvatarUri,
      ]);
    }
    return result;
  }

  /// Removes the shared avatar via `DELETE /user/avatar/v1/` and evicts cache.
  Future<AvatarDeleteResult?> removeAvatar() async {
    final Uri? previousUri = controller.currentAvatarUri;
    final Uri? baseUri = controller.baseAvatarEndpointUri;
    final AvatarDeleteResult? result = await controller.deleteAvatar();
    if (result != null) {
      await _evictAvatarUrls(<Uri?>[previousUri, baseUri]);
    }
    return result;
  }

  /// Accepts a legal document via `POST /apps/domain/v1/legal/accept`.
  Future<LegalDocumentConsent?> acceptLegalDocument(
    LegalDocumentType documentType,
  ) {
    return controller.acceptLegalDocument(documentType);
  }

  /// Reloads legal status via `GET /apps/domain/v1/legal/status`.
  Future<void> refreshLegalStatus() => controller.refreshLegalStatus();

  /// Reloads profile and legal status.
  Future<void> refreshAll() => controller.refresh();

  /// Toggles Dark and Light mode and persists the change to `/user/profile/v1/`.
  Future<bool> toggleTheme({required bool currentlyDark}) {
    return controller.toggleThemeMode(currentlyDark: currentlyDark);
  }

  /// Signs out the current browser session.
  Future<void> signOut() => controller.signOut();

  /// Dismisses active error and success banners.
  void clearMessages() => controller.clearErrors();

  /// Opens an external Asodya URL cleanly.
  void openExternalUri(Uri uri) => controller.openExternalUri(uri);

  /// Copies a value such as `user_uuid_id` to the system clipboard.
  Future<void> copyText(String text) {
    return Clipboard.setData(ClipboardData(text: text));
  }

  /// Resolves an ecosystem [AsodyaAppId] from a backend `app_id` slug.
  static AsodyaAppId? resolveAppId(String rawSlug) {
    final String slug = rawSlug.trim().toLowerCase();
    if (slug.isEmpty) {
      return null;
    }
    if (slug == 'oryzaelo' || slug == 'oryza-elo') {
      return AsodyaAppId.oryzelo;
    }
    if (slug == 'support') {
      return AsodyaAppId.supports;
    }
    if (slug == 'domain') {
      return AsodyaAppId.asodya;
    }
    return AsodyaAppId.fromSlug(slug);
  }

  /// Resolves the canonical launch URI for a [ConnectedAppSummary].
  static Uri? resolveConnectedAppUri(ConnectedAppSummary app) {
    final AsodyaAppId? known = resolveAppId(app.appId);
    final String? rawOrigin = app.origin?.trim();
    if (rawOrigin != null && rawOrigin.isNotEmpty) {
      final Uri? parsed = Uri.tryParse(rawOrigin);
      if (parsed != null && parsed.hasScheme && parsed.host.isNotEmpty) {
        if (parsed.host == 'oryza-elo.asodya.com') {
          return AsodyaAppId.oryzelo.uri;
        }
        return parsed;
      }
    }
    return known?.uri;
  }

  /// Returns quick-launch directory entries not already present in [connectedApps].
  static List<EcosystemAppEntry> remainingQuickLaunchApps(
    List<ConnectedAppSummary> connectedApps,
  ) {
    final Set<AsodyaAppId> existing = <AsodyaAppId>{};
    for (final ConnectedAppSummary app in connectedApps) {
      final AsodyaAppId? resolved = resolveAppId(app.appId);
      if (resolved != null) {
        existing.add(resolved);
      }
    }
    return quickLaunchDirectory
        .where((EcosystemAppEntry entry) => !existing.contains(entry.appId))
        .toList(growable: false);
  }

  /// Formats a [DateTime] strictly in ICT (`YYYY-MM-DD HH:mm:ss ICT`).
  static String formatDateTime(DateTime? dt, {String fallback = 'Not recorded'}) {
    if (dt == null) {
      return fallback;
    }
    return formatIctTimestamp(dt);
  }

  /// Parses an ISO timestamp string and formats it cleanly in ICT.
  static String formatIsoTimestamp(
    String? raw, {
    String fallback = 'Not recorded',
  }) {
    if (raw == null || raw.trim().isEmpty) {
      return fallback;
    }
    final DateTime? parsed = DateTime.tryParse(raw.trim());
    if (parsed == null) {
      return raw.trim();
    }
    return formatIctTimestamp(parsed);
  }

  Future<void> _evictAvatarUrls(List<Uri?> uris) async {
    for (final Uri? uri in uris) {
      if (uri == null) {
        continue;
      }
      try {
        await NetworkImage(uri.toString()).evict();
      } catch (_) {
        // Cache eviction is best-effort and must never fail an upload or delete.
      }
    }
  }
}
