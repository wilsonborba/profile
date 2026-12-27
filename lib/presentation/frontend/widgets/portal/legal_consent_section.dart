import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/profile_strings.dart';
import '../../../../core/settings.dart';
import '../../../../domain/models/legal_consent_status.dart';
import '../../components/profile_section_header.dart';
import '../../handlers/profile_portal_handler.dart';

/// Legal & Privacy Consent section wired to `GET /apps/domain/v1/legal/status`
/// and `POST /apps/domain/v1/legal/accept`, linking centrally to `asodya.com`
/// legal documents (`AS3.RULE.04`).
class ProfileLegalConsentSection extends StatelessWidget {
  const ProfileLegalConsentSection({
    super.key,
    required this.legalStatus,
    required this.handler,
    required this.isUpdating,
    this.strings = ProfileStrings.en,
  });

  final LegalConsentStatus? legalStatus;
  final ProfilePortalHandler handler;
  final bool isUpdating;
  final ProfileStrings strings;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final ProfileSettings settings = handler.controller.settings;
    final LegalConsentStatus? status = legalStatus;
    final int pendingCount = status?.pendingDocuments.length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: ProfileSectionHeader(
            title: strings.sectionTitle(ProfileSection.legal.id),
            subtitle: strings.sectionSubtitle(ProfileSection.legal.id),
            badge: status == null
                ? AsodyaBadge(
                    key: const ValueKey<String>('legal_status_unavailable_badge'),
                    label: strings.unavailableBadge,
                    tone: AsodyaBadgeTone.neutral,
                  )
                : AsodyaBadge(
                    key: const ValueKey<String>('legal_status_summary_badge'),
                    label: status.allAccepted
                        ? strings.allCurrentBadge
                        : strings.pendingBadgeCount(pendingCount),
                    tone: status.allAccepted
                        ? AsodyaBadgeTone.success
                        : AsodyaBadgeTone.warning,
                    showDot: true,
                  ),
            trailing: AsodyaButton(
              key: const ValueKey<String>('legal_refresh_button'),
              label: strings.refresh,
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              loading: isUpdating,
              leading: AsodyaIcon(
                AsodyaIcons.refresh,
                size: 14,
                color: colors.inkPrimary,
              ),
              onPressed: isUpdating ? null : handler.refreshLegalStatus,
            ),
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xl),
        if (status == null)
          AsodyaEmptyState(
            key: const ValueKey<String>('legal_empty_state'),
            state: AsodyaVisualState.documents,
            size: AsodyaStateSize.compact,
            title: strings.legalUnavailableTitle,
            body: strings.legalUnavailableBody,
            primaryAction: AsodyaButton(
              key: const ValueKey<String>('legal_retry_button'),
              label: strings.reloadStatus,
              variant: AsodyaButtonVariant.primary,
              loading: isUpdating,
              onPressed: isUpdating ? null : handler.refreshLegalStatus,
            ),
          )
        else
          AsodyaCanvasSection(
            title: strings.consentRecordsTitle,
            lead: strings.consentRecordsLead,
            showTopDivider: false,
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _LegalDocumentRow(
                  type: LegalDocumentType.termsOfService,
                  record: status.termsOfService,
                  documentUri: settings.termsOfServiceUri,
                  handler: handler,
                  strings: strings,
                  isUpdating: isUpdating,
                  showBottomDivider: true,
                ),
                _LegalDocumentRow(
                  type: LegalDocumentType.privacyPolicy,
                  record: status.privacyPolicy,
                  documentUri: settings.privacyPolicyUri,
                  handler: handler,
                  strings: strings,
                  isUpdating: isUpdating,
                  showBottomDivider: false,
                ),
              ],
            ),
          ),
        const SizedBox(height: AsodyaSpacing.xxl),
        _buildCentralResourcesSection(context, settings),
      ],
    );
  }

  Widget _buildCentralResourcesSection(
    BuildContext context,
    ProfileSettings settings,
  ) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;

    return AsodyaCanvasSection(
      key: const ValueKey<String>('legal_central_resources_card'),
      title: strings.centralPoliciesTitle,
      lead: strings.centralPoliciesLead,
      showTopDivider: true,
      maxWidth: 640,
      child: Wrap(
        spacing: AsodyaSpacing.sm,
        runSpacing: AsodyaSpacing.sm,
        children: <Widget>[
          AsodyaButton(
            key: const ValueKey<String>('legal_link_privacy'),
            label: strings.privacyPolicy,
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            trailing: AsodyaIcon(
              AsodyaIcons.externalLink,
              size: 13,
              color: colors.inkPrimary,
            ),
            onPressed: () =>
                handler.openExternalUri(settings.privacyPolicyUri),
          ),
          AsodyaButton(
            key: const ValueKey<String>('legal_link_terms'),
            label: strings.termsOfService,
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            trailing: AsodyaIcon(
              AsodyaIcons.externalLink,
              size: 13,
              color: colors.inkPrimary,
            ),
            onPressed: () =>
                handler.openExternalUri(settings.termsOfServiceUri),
          ),
          AsodyaButton(
            key: const ValueKey<String>('legal_link_consent'),
            label: strings.consentOverview,
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            trailing: AsodyaIcon(
              AsodyaIcons.externalLink,
              size: 13,
              color: colors.inkPrimary,
            ),
            onPressed: () => handler.openExternalUri(settings.consentUri),
          ),
        ],
      ),
    );
  }
}

class _LegalDocumentRow extends StatelessWidget {
  const _LegalDocumentRow({
    required this.type,
    required this.record,
    required this.documentUri,
    required this.handler,
    required this.strings,
    required this.isUpdating,
    required this.showBottomDivider,
  });

  final LegalDocumentType type;
  final LegalDocumentConsent? record;
  final Uri documentUri;
  final ProfilePortalHandler handler;
  final ProfileStrings strings;
  final bool isUpdating;
  final bool showBottomDivider;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LegalDocumentConsent? current = record;
    final bool requiresAcceptance = current == null || current.requiresAcceptance;
    final String docLabel = strings.legalDocumentLabel(type.apiValue);

    return Container(
      key: ValueKey<String>('legal_card_${type.apiValue}'),
      padding: const EdgeInsets.symmetric(vertical: AsodyaSpacing.lg),
      decoration: showBottomDivider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: colors.border)),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              AsodyaIcon(
                AsodyaIcons.document,
                size: 18,
                color: requiresAcceptance
                    ? colors.semantic.warning.accent
                    : colors.inkMuted,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Expanded(
                child: Text(
                  docLabel,
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              AsodyaBadge(
                key: ValueKey<String>('legal_badge_${type.apiValue}'),
                label: requiresAcceptance
                    ? (current?.accepted == true
                          ? strings.updateRequiredBadge
                          : strings.pendingBadge)
                    : strings.acceptedBadge,
                tone: requiresAcceptance
                    ? AsodyaBadgeTone.warning
                    : AsodyaBadgeTone.success,
                showDot: true,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          _buildInfoRow(
            context,
            colors,
            label: strings.currentVersionLabel,
            value: (current?.currentVersion.isNotEmpty ?? false)
                ? current!.currentVersion
                : strings.unknownValue,
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          _buildInfoRow(
            context,
            colors,
            label: strings.acceptedVersionLabel,
            value: (current?.version != null && current!.version!.isNotEmpty)
                ? current.version!
                : strings.notAcceptedValue,
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          _buildInfoRow(
            context,
            colors,
            label: strings.acceptedAtLabel,
            value: ProfilePortalHandler.formatDateTime(
              current?.acceptedAt,
              fallback: strings.notRecorded,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              if (requiresAcceptance)
                AsodyaButton(
                  key: ValueKey<String>('legal_accept_${type.apiValue}'),
                  label: strings.acceptDocumentButton(docLabel),
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.primary,
                  loading: isUpdating,
                  leading: AsodyaIcon(
                    AsodyaIcons.check,
                    size: 14,
                    color: colors.onBrandPurple,
                  ),
                  onPressed: isUpdating
                      ? null
                      : () => handler.acceptLegalDocument(type),
                ),
              AsodyaButton(
                key: ValueKey<String>('legal_read_${type.apiValue}'),
                label: strings.readDocumentButton,
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                trailing: AsodyaIcon(
                  AsodyaIcons.externalLink,
                  size: 13,
                  color: colors.inkPrimary,
                ),
                onPressed: () => handler.openExternalUri(documentUri),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    BuildContext context,
    AsodyaColorTokens colors, {
    required String label,
    required String value,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: colors.inkMuted,
          ),
        ),
        const SizedBox(width: AsodyaSpacing.md),
        Flexible(
          child: AsodyaTruncatedText(
            value,
            style: AsodyaTypography.monoStyle(
              fontSize: 12,
              color: colors.inkPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
