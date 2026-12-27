import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/profile_strings.dart';
import '../../../../domain/models/user_profile.dart';
import '../../components/profile_section_header.dart';
import '../../components/unsaved_changes_dialog.dart';
import '../../handlers/profile_portal_handler.dart';

/// Shared Avatar Manager section previewing `/user/avatar/v1/{user_uuid_id}`,
/// validating and uploading PNG/JPEG/WebP files up to 5 MiB (`POST /user/avatar/v1/`),
/// and removing avatars (`DELETE /user/avatar/v1/`) with instant cache-busted
/// refresh across both this preview and the portal shell.
class ProfileAvatarSection extends StatefulWidget {
  const ProfileAvatarSection({
    super.key,
    required this.profile,
    required this.handler,
    required this.isUploading,
    required this.avatarVersion,
    this.strings = ProfileStrings.en,
    this.avatarImageProviderOverride,
  });

  final UserProfile profile;
  final ProfilePortalHandler handler;
  final bool isUploading;
  final int avatarVersion;
  final ProfileStrings strings;
  final ImageProvider? avatarImageProviderOverride;

  @override
  State<ProfileAvatarSection> createState() => _ProfileAvatarSectionState();
}

class _ProfileAvatarSectionState extends State<ProfileAvatarSection> {
  bool _copiedUrl = false;

  Future<void> _handleUpload() async {
    await widget.handler.pickAndUploadAvatar();
  }

  Future<void> _handleRemove() async {
    final bool confirmed = await showConfirmRemoveAvatarDialog(
      context,
      strings: widget.strings,
    );
    if (!confirmed || !mounted) {
      return;
    }
    await widget.handler.removeAvatar();
  }

  Future<void> _copyEndpoint(String url) async {
    await widget.handler.copyText(url);
    if (!mounted) {
      return;
    }
    setState(() => _copiedUrl = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedUrl = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final ProfileStrings s = widget.strings;
    final UserProfile profile = widget.profile;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: ProfileSectionHeader(
            title: s.sectionTitle(ProfileSection.avatar.id),
            subtitle: s.sectionSubtitle(ProfileSection.avatar.id),
            badge: AsodyaBadge(
              key: const ValueKey<String>('avatar_status_badge'),
              label: profile.hasAvatar
                  ? s.avatarActiveBadge
                  : s.initials,
              tone: profile.hasAvatar
                  ? AsodyaBadgeTone.success
                  : AsodyaBadgeTone.neutral,
              showDot: true,
            ),
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xl),
        _buildManagerSection(context, colors, s),
        const SizedBox(height: AsodyaSpacing.xxl),
        _buildPreviewAndRulesSection(context, colors, s),
      ],
    );
  }

  Widget _buildManagerSection(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final UserProfile profile = widget.profile;
    final Uri? endpointUri = widget.handler.controller.baseAvatarEndpointUri;
    final String displayUrl =
        endpointUri?.toString() ??
        '${widget.handler.controller.settings.apiBaseUrl}/user/avatar/v1/${profile.userUuidId}';

    return AsodyaCanvasSection(
      key: const ValueKey<String>('avatar_manager_card'),
      title: s.avatarPhotoTitle,
      lead: profile.hasAvatar
          ? s.avatarPhotoActiveLead
          : s.avatarPhotoEmptyLead,
      showTopDivider: false,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _buildAvatarVisual(context, colors, size: 96, includeKey: true),
              const SizedBox(width: AsodyaSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.displayName,
                      style: textTheme.titleLarge?.copyWith(
                        color: colors.inkPrimary,
                      ),
                    ),
                    if (profile.updatedAt != null) ...<Widget>[
                      const SizedBox(height: AsodyaSpacing.xs),
                      Text(
                        '${s.updatedAtPrefix}: ${ProfilePortalHandler.formatDateTime(profile.updatedAt, fallback: s.notRecorded)}',
                        style: AsodyaTypography.monoStyle(
                          fontSize: 11,
                          color: colors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AsodyaSpacing.md,
              vertical: AsodyaSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: colors.surfaceL2,
              borderRadius: AsodyaRadius.controlBorder,
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: <Widget>[
                AsodyaIcon(
                  AsodyaIcons.link,
                  size: 14,
                  color: colors.brandCyan,
                ),
                const SizedBox(width: AsodyaSpacing.sm),
                Expanded(
                  child: AsodyaTruncatedText(
                    displayUrl,
                    key: const ValueKey<String>('avatar_endpoint_url_text'),
                    style: AsodyaTypography.monoStyle(
                      fontSize: 12,
                      color: colors.inkPrimary,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey<String>('avatar_copy_url_button'),
                  tooltip: _copiedUrl ? s.copiedUrl : s.copyAvatarUrl,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _copyEndpoint(displayUrl),
                  icon: AsodyaIcon(
                    _copiedUrl ? AsodyaIcons.check : AsodyaIcons.copy,
                    size: 14,
                    color: _copiedUrl ? colors.brandGreen : colors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Wrap(
            spacing: AsodyaSpacing.md,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              AsodyaButton(
                key: const ValueKey<String>('avatar_upload_button'),
                label: profile.hasAvatar ? s.replaceAvatar : s.uploadAvatar,
                variant: AsodyaButtonVariant.primary,
                loading: widget.isUploading,
                leading: AsodyaIcon(
                  AsodyaIcons.upload,
                  size: 16,
                  color: colors.onBrandPurple,
                ),
                onPressed: widget.isUploading ? null : _handleUpload,
              ),
              AsodyaButton(
                key: const ValueKey<String>('avatar_remove_button'),
                label: s.removeAvatar,
                variant: AsodyaButtonVariant.danger,
                leading: AsodyaIcon(
                  AsodyaIcons.delete,
                  size: 16,
                  color: colors.ceramicWhite,
                ),
                onPressed: (profile.hasAvatar && !widget.isUploading)
                    ? _handleRemove
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewAndRulesSection(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    return AsodyaCanvasSection(
      key: const ValueKey<String>('avatar_rules_card'),
      title: s.avatarPreviewTitle,
      lead: s.avatarPreviewLead,
      showTopDivider: true,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AsodyaSpacing.xl,
            runSpacing: AsodyaSpacing.md,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: <Widget>[
              _buildSizedPreview(context, colors, 24, '24 px'),
              _buildSizedPreview(context, colors, 34, '34 px'),
              _buildSizedPreview(context, colors, 48, '48 px'),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: AsodyaSpacing.md),
          _buildRuleItem(context, colors, s.avatarRuleFormats),
          const SizedBox(height: AsodyaSpacing.sm),
          _buildRuleItem(context, colors, s.avatarRuleSize),
          const SizedBox(height: AsodyaSpacing.sm),
          _buildRuleItem(context, colors, s.avatarRuleSync),
        ],
      ),
    );
  }

  Widget _buildSizedPreview(
    BuildContext context,
    AsodyaColorTokens colors,
    double size,
    String caption,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _buildAvatarVisual(context, colors, size: size, includeKey: false),
        const SizedBox(height: AsodyaSpacing.xs),
        Text(
          caption,
          style: AsodyaTypography.monoStyle(
            fontSize: 11,
            color: colors.inkMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildAvatarVisual(
    BuildContext context,
    AsodyaColorTokens colors, {
    required double size,
    required bool includeKey,
  }) {
    final UserProfile profile = widget.profile;
    if (!profile.hasAvatar) {
      final String initials = computeAsodyaInitials(
        displayName: profile.displayName,
        email: profile.email,
      );
      return Container(
        key: includeKey
            ? const ValueKey<String>('avatar_manager_initials_preview')
            : null,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: colors.brightness == Brightness.dark
              ? colors.obsidianSurface
              : colors.surfaceL2,
          border: Border.all(color: colors.border, width: 1.5),
        ),
        alignment: Alignment.center,
        child: initials.isNotEmpty
            ? Text(
                initials,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: (size * 0.36).clamp(11.0, 34.0),
                  fontWeight: FontWeight.w700,
                  color: colors.brandPurple,
                  height: 1.0,
                ),
              )
            : AsodyaIcon(
                AsodyaIcons.userAvatar,
                size: (size * 0.5).clamp(14.0, 44.0),
                color: colors.inkMuted,
              ),
      );
    }

    return AsodyaUserAvatar.fromProfile(
      widget.handler.buildShellUser(profile),
      key: includeKey
          ? ValueKey<String>('avatar_manager_live_${widget.avatarVersion}')
          : null,
      app: AsodyaAppId.profile,
      size: size,
      enableMenu: false,
      apiBaseUrl: widget.handler.controller.settings.apiBaseUrl,
      imageProviderOverride: widget.avatarImageProviderOverride,
    );
  }

  Widget _buildRuleItem(
    BuildContext context,
    AsodyaColorTokens colors,
    String text,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: AsodyaIcon(
            AsodyaIcons.checkCircle,
            size: 14,
            color: colors.brandGreen,
          ),
        ),
        const SizedBox(width: AsodyaSpacing.sm),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colors.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}
