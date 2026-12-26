import '../../core/settings.dart';
import '../../core/utils/api_envelope.dart';
import '../../domain/models/legal_consent_status.dart';
import 'gateway_http_client.dart';

/// Remote API client for shared legal consent endpoints owned by `domain_api`.
///
/// Consumes `GET /apps/domain/v1/legal/status` and
/// `POST /apps/domain/v1/legal/accept` through the `api_for_apps` gateway.
class LegalConsentApiClient {
  LegalConsentApiClient({
    required GatewayHttpClient gateway,
  }) : _gateway = gateway;

  final GatewayHttpClient _gateway;

  /// Fetches acceptance status for shared Asodya legal documents.
  Future<ApiEnvelope<LegalConsentStatus>> getLegalStatus() {
    return _gateway.getJson<LegalConsentStatus>(
      ProfileApiPaths.legalStatus,
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          return LegalConsentStatus(
            documents: const <String, LegalDocumentConsent>{},
          );
        }
        return LegalConsentStatus.fromJson(raw);
      },
    );
  }

  /// Records acceptance of [documentType] (`terms_of_service` or `privacy_policy`).
  Future<ApiEnvelope<LegalDocumentConsent>> acceptLegalDocument(
    LegalDocumentType documentType,
  ) {
    return _gateway.postJson<LegalDocumentConsent>(
      ProfileApiPaths.legalAccept,
      body: <String, dynamic>{
        'document_type': documentType.apiValue,
      },
      decodeData: (Object? raw) {
        if (raw is! Map<String, dynamic>) {
          throw const ApiException(
            statusCode: 500,
            code: 'invalid_legal_response',
            text: 'Legal consent response payload is missing required fields.',
          );
        }
        return LegalDocumentConsent.fromJson(documentType.apiValue, raw);
      },
    );
  }
}
