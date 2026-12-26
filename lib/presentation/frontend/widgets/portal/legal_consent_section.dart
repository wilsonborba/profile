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
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ProfileSectionHeader(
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
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool twoColumn = constraints.maxWidth >= 960;
              final Widget termsCard = _LegalDocumentCard(
                type: LegalDocumentType.termsOfService,
                record: status.termsOfService,
                documentUri: settings.termsOfServiceUri,
                handler: handler,
                isUpdating: isUpdating,
              );
              final Widget privacyCard = _LegalDocumentCard(
                type: LegalDocumentType.privacyPolicy,
                record: status.privacyPolicy,
                documentUri: settings.privacyPolicyUri,
                handler: handler,
                isUpdating: isUpdating,
              );

              if (twoColumn) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: termsCard),
                    const SizedBox(width: AsodyaSpacing.xl),
                    Expanded(child: privacyCard),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  termsCard,
                  const SizedBox(height: AsodyaSpacing.xl),
                  privacyCard,
                ],
              );
            },
          ),
        const SizedBox(height: AsodyaSpacing.xl),
        _buildCentralResourcesCard(context, colors, settings),
      ],
    );
  }

  Widget _buildCentralResourcesCard(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileSettings settings,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return AsodyaCard(
      key: const ValueKey<String>('legal_central_resources_card'),
      accentEdge: AsodyaAccentEdge.left,
      accentColor: colors.brandCyan,
      maxWidth: AsodyaSpacing.formMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            'Central Asodya Policies',
            style: textTheme.titleMedium?.copyWith(color: colors.inkPrimary),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            'Official legal documents and consent details are published centrally on asodya.com.',
            style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Wrap(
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
        ],
      ),
    );
  }
}

class _LegalDocumentCard extends StatelessWidget {
  const _LegalDocumentCard({
    required this.type,
    required this.record,
    required this.documentUri,
    required this.handler,
    required this.isUpdating,
  });

  final LegalDocumentType type;
  final LegalDocumentConsent? record;
  final Uri documentUri;
  final ProfilePortalHandler handler;
  final bool isUpdating;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final LegalDocumentConsent? current = record;
    final bool requiresAcceptance = current == null || current.requiresAcceptance;
    final Color accentColor = requiresAcceptance
        ? colors.semantic.warning.accent
        : colors.semantic.success.accent;

    return AsodyaCard(
      key: ValueKey<String>('legal_card_${type.apiValue}'),
      accentEdge: AsodyaAccentEdge.left,
      accentColor: accentColor,
      maxWidth: AsodyaSpacing.formMaxWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              AsodyaIcon(
                AsodyaIcons.document,
                size: 18,
                color: accentColor,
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
          Divider(height: 1, color: colors.border),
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
