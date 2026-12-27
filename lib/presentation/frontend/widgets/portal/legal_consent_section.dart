import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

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
  });

  final LegalConsentStatus? legalStatus;
  final ProfilePortalHandler handler;
  final bool isUpdating;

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
            title: ProfileSection.legal.title,
            subtitle: ProfileSection.legal.subtitle,
            badge: status == null
                ? const AsodyaBadge(
                    key: ValueKey<String>('legal_status_unavailable_badge'),
                    label: 'Unavailable',
                    tone: AsodyaBadgeTone.neutral,
                  )
                : AsodyaBadge(
                    key: const ValueKey<String>('legal_status_summary_badge'),
                    label: status.allAccepted
                        ? 'All current'
                        : '$pendingCount pending',
                    tone: status.allAccepted
                        ? AsodyaBadgeTone.success
                        : AsodyaBadgeTone.warning,
                    showDot: true,
                  ),
            trailing: AsodyaButton(
              key: const ValueKey<String>('legal_refresh_button'),
              label: 'Refresh',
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
            title: 'Legal consent status unavailable',
            body:
                'Reload to check your Terms of Service and Privacy Policy acceptance records.',
            primaryAction: AsodyaButton(
              key: const ValueKey<String>('legal_retry_button'),
              label: 'Reload Status',
              variant: AsodyaButtonVariant.primary,
              loading: isUpdating,
              onPressed: isUpdating ? null : handler.refreshLegalStatus,
            ),
          )
        else
          AsodyaCanvasSection(
            title: 'Consent Records',
            lead: 'Review document versions and record required acceptance.',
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
                  isUpdating: isUpdating,
                  showBottomDivider: true,
                ),
                _LegalDocumentRow(
                  type: LegalDocumentType.privacyPolicy,
                  record: status.privacyPolicy,
                  documentUri: settings.privacyPolicyUri,
                  handler: handler,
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
      title: 'Central Asodya Policies',
      lead:
          'Official legal documents and consent details are published centrally on asodya.com.',
      showTopDivider: true,
      maxWidth: 640,
      child: Wrap(
        spacing: AsodyaSpacing.sm,
        runSpacing: AsodyaSpacing.sm,
        children: <Widget>[
          AsodyaButton(
            key: const ValueKey<String>('legal_link_privacy'),
            label: 'Privacy Policy',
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
            label: 'Terms of Service',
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
            label: 'Consent Overview',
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
    required this.isUpdating,
    required this.showBottomDivider,
  });

  final LegalDocumentType type;
  final LegalDocumentConsent? record;
  final Uri documentUri;
  final ProfilePortalHandler handler;
  final bool isUpdating;
  final bool showBottomDivider;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LegalDocumentConsent? current = record;
    final bool requiresAcceptance = current == null || current.requiresAcceptance;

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
                  type.label,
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
                          ? 'Update required'
                          : 'Pending')
                    : 'Accepted',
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
            label: 'Current version',
            value: (current?.currentVersion.isNotEmpty ?? false)
                ? current!.currentVersion
                : 'Unknown',
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          _buildInfoRow(
            context,
            colors,
            label: 'Accepted version',
            value: (current?.version != null && current!.version!.isNotEmpty)
                ? current.version!
                : 'Not accepted',
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          _buildInfoRow(
            context,
            colors,
            label: 'Accepted at',
            value: ProfilePortalHandler.formatDateTime(current?.acceptedAt),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              if (requiresAcceptance)
                AsodyaButton(
                  key: ValueKey<String>('legal_accept_${type.apiValue}'),
                  label: 'Accept ${type.label}',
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
                label: 'Read Document',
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
