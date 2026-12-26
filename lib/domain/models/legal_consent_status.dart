import 'package:flutter/foundation.dart';

/// Shared legal documents tracked by `domain_api` across all Asodya apps.
enum LegalDocumentType {
  termsOfService('terms_of_service', 'Terms of Service'),
  privacyPolicy('privacy_policy', 'Privacy Policy');

  const LegalDocumentType(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static LegalDocumentType? tryParse(String? raw) {
    if (raw == null) {
      return null;
    }
    final String normalized = raw.trim().toLowerCase();
    for (final LegalDocumentType doc in LegalDocumentType.values) {
      if (doc.apiValue == normalized) {
        return doc;
      }
    }
    return null;
  }
}

/// Acceptance record for a single legal document returned by `domain_api`.
@immutable
class LegalDocumentConsent {
  const LegalDocumentConsent({
    required this.documentType,
    required this.accepted,
    required this.version,
    required this.acceptedAt,
    required this.currentVersion,
  });

  final String documentType;
  final bool accepted;
  final String? version;
  final DateTime? acceptedAt;
  final String currentVersion;

  /// True when the user has not accepted the active [currentVersion].
  bool get requiresAcceptance => !accepted || version != currentVersion;

  factory LegalDocumentConsent.fromJson(
    String documentType,
    Map<String, dynamic> json,
  ) {
    final String? rawAcceptedAt = json['accepted_at'] as String?;
    return LegalDocumentConsent(
      documentType: documentType,
      accepted: json['accepted'] as bool? ?? false,
      version: json['version'] as String?,
      acceptedAt: rawAcceptedAt == null ? null : DateTime.tryParse(rawAcceptedAt),
      currentVersion: (json['current_version'] as String? ?? '').trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'accepted': accepted,
      'version': version,
      'accepted_at': acceptedAt?.toUtc().toIso8601String(),
      'current_version': currentVersion,
    };
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LegalDocumentConsent &&
          runtimeType == other.runtimeType &&
          documentType == other.documentType &&
          accepted == other.accepted &&
          version == other.version &&
          currentVersion == other.currentVersion &&
          _sameInstant(acceptedAt, other.acceptedAt);

  @override
  int get hashCode => Object.hash(
    documentType,
    accepted,
    version,
    currentVersion,
    acceptedAt?.toUtc(),
  );
}

/// Aggregated user legal consent state from `GET /apps/domain/v1/legal/status`.
@immutable
class LegalConsentStatus {
  LegalConsentStatus({
    required Map<String, LegalDocumentConsent> documents,
  }) : documents = Map<String, LegalDocumentConsent>.unmodifiable(documents);

  final Map<String, LegalDocumentConsent> documents;

  LegalDocumentConsent? get termsOfService =>
      documents[LegalDocumentType.termsOfService.apiValue];

  LegalDocumentConsent? get privacyPolicy =>
      documents[LegalDocumentType.privacyPolicy.apiValue];

  /// True when every tracked legal document has been accepted at its current version.
  bool get allAccepted =>
      documents.isNotEmpty &&
      documents.values.every(
        (LegalDocumentConsent doc) => !doc.requiresAcceptance,
      );

  /// Document keys still requiring acceptance.
  List<LegalDocumentConsent> get pendingDocuments => documents.values
      .where((LegalDocumentConsent doc) => doc.requiresAcceptance)
      .toList(growable: false);

  factory LegalConsentStatus.fromJson(Map<String, dynamic> json) {
    final Map<String, LegalDocumentConsent> parsed =
        <String, LegalDocumentConsent>{};
    json.forEach((String key, Object? value) {
      if (value is Map<String, dynamic>) {
        parsed[key] = LegalDocumentConsent.fromJson(key, value);
      }
    });
    return LegalConsentStatus(documents: parsed);
  }

  LegalConsentStatus withUpdatedDocument(LegalDocumentConsent updated) {
    final Map<String, LegalDocumentConsent> next =
        Map<String, LegalDocumentConsent>.of(documents);
    next[updated.documentType] = updated;
    return LegalConsentStatus(documents: next);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LegalConsentStatus &&
          runtimeType == other.runtimeType &&
          mapEquals(documents, other.documents);

  @override
  int get hashCode => Object.hashAllUnordered(documents.values);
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
