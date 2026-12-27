import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/i18n/profile_strings.dart';
import '../../../../domain/models/user_profile.dart';
import '../../components/profile_section_header.dart';
import '../../handlers/profile_portal_handler.dart';

/// Account & Profile section editing all 13 `PATCH /user/profile/v1/` fields
/// with live client-side validation, unsaved-changes dirty state, and open
/// L0 canvas Archetype C layout (`AS3.LAWS.v1`, `AS3.RULE.01`, `AS3.RULE.02`).
class ProfileAccountSection extends StatefulWidget {
  const ProfileAccountSection({
    super.key,
    required this.profile,
    required this.handler,
    required this.isSaving,
    required this.onNavigateToAvatar,
    this.strings = ProfileStrings.en,
    this.avatarImageProviderOverride,
    this.onDirtyChanged,
  });

  final UserProfile profile;
  final ProfilePortalHandler handler;
  final bool isSaving;
  final VoidCallback onNavigateToAvatar;
  final ProfileStrings strings;
  final ImageProvider? avatarImageProviderOverride;
  final ValueChanged<bool>? onDirtyChanged;

  @override
  State<ProfileAccountSection> createState() => ProfileAccountSectionState();
}

class ProfileAccountSectionState extends State<ProfileAccountSection> {
  static const List<String> _timezonePresets = <String>[
    'Asia/Bangkok',
    'UTC',
    'Asia/Dubai',
    'Europe/London',
    'America/New_York',
  ];

  static const List<String> _localePresets = <String>[
    'en',
    'th',
    'pt-BR',
    'en-US',
  ];

  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _bioController;
  late final TextEditingController _addressController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateRegionController;
  late final TextEditingController _postalCodeController;
  late final TextEditingController _countryCodeController;
  late final TextEditingController _timezoneController;
  late final TextEditingController _localeController;

  late ProfileThemeMode _themeMode;
  late bool _minimal3dMode;
  bool _isDirty = false;
  bool _copiedUuid = false;
  Map<String, String> _fieldErrors = const <String, String>{};

  bool get hasUnsavedChanges => _isDirty;

  @override
  void initState() {
    super.initState();
    _firstNameController = TextEditingController();
    _lastNameController = TextEditingController();
    _phoneController = TextEditingController();
    _bioController = TextEditingController();
    _addressController = TextEditingController();
    _cityController = TextEditingController();
    _stateRegionController = TextEditingController();
    _postalCodeController = TextEditingController();
    _countryCodeController = TextEditingController();
    _timezoneController = TextEditingController();
    _localeController = TextEditingController();

    _syncAllFromProfile(widget.profile, notifyParent: false);
    for (final TextEditingController ctrl in _allTextControllers) {
      ctrl.addListener(_recomputeDraftState);
    }
  }

  @override
  void didUpdateWidget(covariant ProfileAccountSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) {
      final bool accountSwitched =
          oldWidget.profile.userUuidId != widget.profile.userUuidId;
      final bool savedJustFinished = oldWidget.isSaving && !widget.isSaving;
      if (accountSwitched || savedJustFinished || !_isDirty) {
        _syncAllFromProfile(widget.profile, notifyParent: true);
      } else if (oldWidget.profile.themeMode != widget.profile.themeMode &&
          _themeMode == oldWidget.profile.themeMode) {
        // Keep form in sync when user toggles theme from top bar.
        setState(() {
          _themeMode = widget.profile.themeMode;
        });
        _recomputeDraftState();
      }
    }
  }

  @override
  void dispose() {
    for (final TextEditingController ctrl in _allTextControllers) {
      ctrl.removeListener(_recomputeDraftState);
      ctrl.dispose();
    }
    super.dispose();
  }

  List<TextEditingController> get _allTextControllers =>
      <TextEditingController>[
        _firstNameController,
        _lastNameController,
        _phoneController,
        _bioController,
        _addressController,
        _cityController,
        _stateRegionController,
        _postalCodeController,
        _countryCodeController,
        _timezoneController,
        _localeController,
      ];

  ProfileFormDraft _buildDraft() {
    return ProfileFormDraft(
      firstName: _firstNameController.text,
      lastName: _lastNameController.text,
      phoneNumber: _phoneController.text,
      bio: _bioController.text,
      addressLine: _addressController.text,
      city: _cityController.text,
      stateRegion: _stateRegionController.text,
      postalCode: _postalCodeController.text,
      countryCode: _countryCodeController.text,
      timezone: _timezoneController.text,
      locale: _localeController.text,
      themeMode: _themeMode,
      minimal3dMode: _minimal3dMode,
    );
  }

  void _syncAllFromProfile(UserProfile profile, {required bool notifyParent}) {
    _setTextSilently(_firstNameController, profile.firstName ?? '');
    _setTextSilently(_lastNameController, profile.lastName ?? '');
    _setTextSilently(_phoneController, profile.phoneNumber ?? '');
    _setTextSilently(_bioController, profile.bio ?? '');
    _setTextSilently(_addressController, profile.addressLine ?? '');
    _setTextSilently(_cityController, profile.city ?? '');
    _setTextSilently(_stateRegionController, profile.stateRegion ?? '');
    _setTextSilently(_postalCodeController, profile.postalCode ?? '');
    _setTextSilently(_countryCodeController, profile.countryCode ?? '');
    _setTextSilently(_timezoneController, profile.timezone ?? '');
    _setTextSilently(_localeController, profile.locale ?? '');
    _themeMode = profile.themeMode;
    _minimal3dMode = profile.minimal3dMode;
    _fieldErrors = const <String, String>{};
    final bool changedDirty = _isDirty;
    _isDirty = false;
    if (notifyParent && changedDirty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.onDirtyChanged?.call(false);
        }
      });
    }
  }

  void _setTextSilently(TextEditingController controller, String text) {
    if (controller.text == text) {
      return;
    }
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _recomputeDraftState() {
    final ProfileFormDraft draft = _buildDraft();
    final UserProfilePatch patch = draft.diffAgainst(widget.profile);
    final bool nextDirty = patch.hasChanges;
    final Map<String, String> nextErrors = draft.validateAgainst(widget.profile);
    final bool dirtyChanged = nextDirty != _isDirty;

    setState(() {
      _isDirty = nextDirty;
      _fieldErrors = nextErrors;
    });

    if (dirtyChanged) {
      widget.onDirtyChanged?.call(nextDirty);
    }
  }

  /// Persists current draft changes via `PATCH /user/profile/v1/`.
  Future<bool> savePendingChanges() async {
    final ProfileFormDraft draft = _buildDraft();
    final Map<String, String> errors = draft.validateAgainst(widget.profile);
    if (errors.isNotEmpty) {
      setState(() => _fieldErrors = errors);
      return false;
    }
    final bool saved = await widget.handler.saveDraft(widget.profile, draft);
    if (saved && mounted) {
      _syncAllFromProfile(
        widget.handler.controller.profile ?? widget.profile,
        notifyParent: true,
      );
      setState(() {});
    }
    return saved;
  }

  /// Discards unsaved edits and restores values from [widget.profile].
  void discardPendingChanges() {
    widget.handler.clearMessages();
    setState(() {
      _syncAllFromProfile(widget.profile, notifyParent: true);
    });
  }

  Future<void> _copyUserUuid() async {
    await widget.handler.copyText(widget.profile.userUuidId);
    if (!mounted) {
      return;
    }
    setState(() => _copiedUuid = true);
    Future<void>.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copiedUuid = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final ProfileStrings s = widget.strings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: double.infinity,
          child: ProfileSectionHeader(
            title: s.sectionTitle(ProfileSection.account.id),
            subtitle: s.sectionSubtitle(ProfileSection.account.id),
            badge: _isDirty
                ? AsodyaBadge(
                    key: const ValueKey<String>('account_unsaved_badge'),
                    label: s.unsavedChanges,
                    tone: AsodyaBadgeTone.warning,
                    showDot: true,
                  )
                : AsodyaBadge(
                    key: const ValueKey<String>('account_synced_badge'),
                    label: s.synced,
                    tone: AsodyaBadgeTone.success,
                    showDot: true,
                  ),
            trailing: AsodyaButton(
              key: const ValueKey<String>('account_refresh_button'),
              label: s.refresh,
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              leading: AsodyaIcon(
                AsodyaIcons.refresh,
                size: 14,
                color: colors.inkPrimary,
              ),
              onPressed: widget.isSaving ? null : widget.handler.refreshAll,
            ),
          ),
        ),
        if (_isDirty) ...<Widget>[
          const SizedBox(height: AsodyaSpacing.lg),
          _buildUnsavedActionBar(context, colors, s),
        ],
        const SizedBox(height: AsodyaSpacing.xl),
        _buildIdentitySummarySection(context, colors, s),
        const SizedBox(height: AsodyaSpacing.xxl),
        _buildPersonalDetailsSection(context, colors, s),
        const SizedBox(height: AsodyaSpacing.xxl),
        _buildAddressRegionSection(context, colors, s),
        const SizedBox(height: AsodyaSpacing.xxl),
        _buildPreferencesSection(context, colors, s),
        const SizedBox(height: AsodyaSpacing.xxl),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Wrap(
            spacing: AsodyaSpacing.md,
            runSpacing: AsodyaSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AsodyaButton(
                key: const ValueKey<String>('account_save_button'),
                label: s.saveChanges,
                variant: AsodyaButtonVariant.primary,
                loading: widget.isSaving,
                leading: AsodyaIcon(
                  AsodyaIcons.save,
                  size: 16,
                  color: colors.onBrandPurple,
                ),
                onPressed:
                    (_isDirty && _fieldErrors.isEmpty && !widget.isSaving)
                    ? savePendingChanges
                    : null,
              ),
              AsodyaButton(
                key: const ValueKey<String>('account_discard_button'),
                label: s.discard,
                variant: AsodyaButtonVariant.ghost,
                onPressed: (_isDirty && !widget.isSaving)
                    ? discardPendingChanges
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUnsavedActionBar(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final AsodyaSemanticColorSet warning = colors.semantic.warning;
    final bool hasErrors = _fieldErrors.isNotEmpty;

    return AsodyaCard(
      key: const ValueKey<String>('account_dirty_bar'),
      accentEdge: AsodyaAccentEdge.left,
      accentColor: warning.accent,
      maxWidth: AsodyaSpacing.contentMaxWidth,
      backgroundColor: warning.restFill,
      borderColor: warning.border,
      padding: const EdgeInsets.symmetric(
        horizontal: AsodyaSpacing.lg,
        vertical: AsodyaSpacing.md,
      ),
      child: Wrap(
        spacing: AsodyaSpacing.lg,
        runSpacing: AsodyaSpacing.md,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AsodyaIcon(
                AsodyaIcons.warning,
                size: 18,
                color: warning.accent,
              ),
              const SizedBox(width: AsodyaSpacing.sm),
              Flexible(
                child: Text(
                  hasErrors
                      ? s.fixValidationErrors(_fieldErrors.length)
                      : s.unsavedProfileChanges,
                  style: textTheme.bodyMedium?.copyWith(
                    color: warning.restInk,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              AsodyaButton(
                key: const ValueKey<String>('account_dirty_discard_button'),
                label: s.discard,
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.ghost,
                onPressed: widget.isSaving ? null : discardPendingChanges,
              ),
              AsodyaButton(
                key: const ValueKey<String>('account_dirty_save_button'),
                label: s.saveChanges,
                size: AsodyaButtonSize.small,
                variant: AsodyaButtonVariant.secondary,
                loading: widget.isSaving,
                onPressed: (!hasErrors && !widget.isSaving)
                    ? savePendingChanges
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildIdentitySummarySection(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    final UserProfile profile = widget.profile;
    final bool isAdmin = profile.accessLevel == 1;

    return AsodyaCanvasSection(
      key: const ValueKey<String>('account_identity_card'),
      title: s.accountIdentityTitle,
      lead: s.accountIdentityLead,
      showTopDivider: false,
      maxWidth: 640,
      trailing: AsodyaButton(
        key: const ValueKey<String>('account_manage_avatar_button'),
        label: s.manageSharedAvatar,
        size: AsodyaButtonSize.small,
        variant: AsodyaButtonVariant.secondary,
        leading: AsodyaIcon(
          AsodyaIcons.camera,
          size: 14,
          color: colors.inkPrimary,
        ),
        onPressed: widget.onNavigateToAvatar,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              AsodyaUserAvatar.fromProfile(
                widget.handler.buildShellUser(profile),
                app: AsodyaAppId.profile,
                size: 56,
                enableMenu: false,
                apiBaseUrl: widget.handler.controller.settings.apiBaseUrl,
                imageProviderOverride: widget.avatarImageProviderOverride,
                onTap: widget.onNavigateToAvatar,
              ),
              const SizedBox(width: AsodyaSpacing.md),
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
                    const SizedBox(height: 2),
                    Text(
                      profile.email,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    if (profile.username != null &&
                        profile.username!.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        '@${profile.username!.trim()}',
                        style: AsodyaTypography.monoStyle(
                          fontSize: 12,
                          color: colors.inkMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              AsodyaBadge(
                label: isAdmin ? s.administratorBadge : s.memberBadge,
                tone: isAdmin ? AsodyaBadgeTone.info : AsodyaBadgeTone.neutral,
              ),
              AsodyaBadge(
                label: profile.isActive ? s.activeAccount : s.inactiveAccount,
                tone: profile.isActive
                    ? AsodyaBadgeTone.success
                    : AsodyaBadgeTone.danger,
                showDot: true,
              ),
              AsodyaBadge(
                label: profile.hasAvatar ? s.avatarActiveBadge : s.noAvatarBadge,
                tone: profile.hasAvatar
                    ? AsodyaBadgeTone.info
                    : AsodyaBadgeTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: AsodyaSpacing.md),
          _buildReadOnlyRow(
            context,
            colors,
            label: s.accountIdLabel,
            value: profile.userUuidId,
            mono: true,
            trailing: IconButton(
              key: const ValueKey<String>('copy_user_uuid_button'),
              tooltip: _copiedUuid ? s.copiedTooltip : s.copyIdTooltip,
              visualDensity: VisualDensity.compact,
              onPressed: _copyUserUuid,
              icon: AsodyaIcon(
                _copiedUuid ? AsodyaIcons.check : AsodyaIcons.copy,
                size: 15,
                color: _copiedUuid ? colors.brandGreen : colors.inkMuted,
              ),
            ),
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          _buildReadOnlyRow(
            context,
            colors,
            label: s.joinedLabel,
            value: ProfilePortalHandler.formatIsoTimestamp(
              profile.dateJoined,
              fallback: s.notRecorded,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          _buildReadOnlyRow(
            context,
            colors,
            label: s.lastSignInLabel,
            value: ProfilePortalHandler.formatIsoTimestamp(
              profile.lastLogin,
              fallback: s.notRecorded,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalDetailsSection(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    final int bioLength = _bioController.text.runes.length;

    return AsodyaCanvasSection(
      key: const ValueKey<String>('account_personal_card'),
      title: s.personalDetailsTitle,
      lead: s.personalDetailsLead,
      showTopDivider: true,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final bool sideBySide = box.maxWidth >= 380;
              final Widget firstField = _buildTextField(
                fieldKey: const ValueKey<String>('field_first_name'),
                label: s.firstNameLabel,
                controller: _firstNameController,
                errorText: _localizedFieldError('first_name', s),
                hintText: 'Alex',
              );
              final Widget lastField = _buildTextField(
                fieldKey: const ValueKey<String>('field_last_name'),
                label: s.lastNameLabel,
                controller: _lastNameController,
                errorText: _localizedFieldError('last_name', s),
                hintText: 'Costa',
              );
              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: firstField),
                    const SizedBox(width: AsodyaSpacing.md),
                    Expanded(child: lastField),
                  ],
                );
              }
              return Column(
                children: <Widget>[
                  firstField,
                  const SizedBox(height: AsodyaSpacing.md),
                  lastField,
                ],
              );
            },
          ),
          const SizedBox(height: AsodyaSpacing.md),
          _buildTextField(
            fieldKey: const ValueKey<String>('field_phone_number'),
            label: s.phoneLabel,
            controller: _phoneController,
            errorText: _localizedFieldError('phone_number', s),
            hintText: '+66 80-000-0000',
            helperText: s.phoneHelper,
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: AsodyaSpacing.md),
          _buildTextField(
            fieldKey: const ValueKey<String>('field_bio'),
            label: s.bioLabel,
            controller: _bioController,
            errorText: _localizedFieldError('bio', s),
            hintText: s.bioHint,
            helperText: s.bioCountHelper(bioLength),
            maxLines: 4,
            minLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildAddressRegionSection(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    return AsodyaCanvasSection(
      key: const ValueKey<String>('account_address_card'),
      title: s.addressRegionTitle,
      lead: s.addressRegionLead,
      showTopDivider: true,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildTextField(
            fieldKey: const ValueKey<String>('field_address_line'),
            label: s.addressLineLabel,
            controller: _addressController,
            errorText: _localizedFieldError('address_line', s),
            hintText: s.addressLineHint,
          ),
          const SizedBox(height: AsodyaSpacing.md),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final bool sideBySide = box.maxWidth >= 380;
              final Widget cityField = _buildTextField(
                fieldKey: const ValueKey<String>('field_city'),
                label: s.cityLabel,
                controller: _cityController,
                errorText: _localizedFieldError('city', s),
                hintText: 'Bangkok',
              );
              final Widget regionField = _buildTextField(
                fieldKey: const ValueKey<String>('field_state_region'),
                label: s.stateRegionLabel,
                controller: _stateRegionController,
                errorText: _localizedFieldError('state_region', s),
                hintText: 'Bangkok',
              );
              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: cityField),
                    const SizedBox(width: AsodyaSpacing.md),
                    Expanded(child: regionField),
                  ],
                );
              }
              return Column(
                children: <Widget>[
                  cityField,
                  const SizedBox(height: AsodyaSpacing.md),
                  regionField,
                ],
              );
            },
          ),
          const SizedBox(height: AsodyaSpacing.md),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final bool sideBySide = box.maxWidth >= 380;
              final Widget postalField = _buildTextField(
                fieldKey: const ValueKey<String>('field_postal_code'),
                label: s.postalCodeLabel,
                controller: _postalCodeController,
                errorText: _localizedFieldError('postal_code', s),
                hintText: '10110',
              );
              final Widget countryField = _buildTextField(
                fieldKey: const ValueKey<String>('field_country_code'),
                label: s.countryCodeLabel,
                controller: _countryCodeController,
                errorText: _localizedFieldError('country_code', s),
                hintText: 'TH',
                helperText: s.countryCodeHelper,
              );
              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: postalField),
                    const SizedBox(width: AsodyaSpacing.md),
                    Expanded(child: countryField),
                  ],
                );
              }
              return Column(
                children: <Widget>[
                  postalField,
                  const SizedBox(height: AsodyaSpacing.md),
                  countryField,
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  String? _localizedFieldError(String field, ProfileStrings s) {
    final String? raw = _fieldErrors[field];
    if (raw == null) {
      return null;
    }
    return s.localizeValidation(field, raw);
  }

  Widget _buildPreferencesSection(
    BuildContext context,
    AsodyaColorTokens colors,
    ProfileStrings s,
  ) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return AsodyaCanvasSection(
      key: const ValueKey<String>('account_preferences_card'),
      title: s.preferencesTitle,
      lead: s.preferencesLead,
      showTopDivider: true,
      maxWidth: 640,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildTextField(
            fieldKey: const ValueKey<String>('field_timezone'),
            label: s.timezoneLabel,
            controller: _timezoneController,
            errorText: _localizedFieldError('timezone', s),
            hintText: 'Asia/Bangkok',
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (final String tz in _timezonePresets)
                AsodyaBadge(
                  label: tz,
                  tone: _timezoneController.text.trim() == tz
                      ? AsodyaBadgeTone.info
                      : AsodyaBadgeTone.neutral,
                  onTap: () {
                    _timezoneController.text = tz;
                  },
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          _buildTextField(
            fieldKey: const ValueKey<String>('field_locale'),
            label: s.localeLabel,
            controller: _localeController,
            errorText: _localizedFieldError('locale', s),
            hintText: 'en',
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Wrap(
            spacing: AsodyaSpacing.xs,
            runSpacing: AsodyaSpacing.xs,
            children: <Widget>[
              for (final String locale in _localePresets)
                AsodyaBadge(
                  label: locale,
                  tone: _localeController.text.trim() == locale
                      ? AsodyaBadgeTone.info
                      : AsodyaBadgeTone.neutral,
                  onTap: () {
                    _localeController.text = locale;
                  },
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Text(
            s.themeModeLabel,
            style: textTheme.labelLarge?.copyWith(color: colors.inkPrimary),
          ),
          const SizedBox(height: AsodyaSpacing.sm),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            children: <Widget>[
              _ThemeModeOption(
                key: const ValueKey<String>('theme_mode_system'),
                label: s.themeSystem,
                semanticLabel: s.themeModeSemantic(s.themeSystem),
                icon: AsodyaIcons.deviceDesktop,
                selected: _themeMode == ProfileThemeMode.system,
                onTap: () {
                  setState(() => _themeMode = ProfileThemeMode.system);
                  _recomputeDraftState();
                },
              ),
              _ThemeModeOption(
                key: const ValueKey<String>('theme_mode_light'),
                label: s.themeLight,
                semanticLabel: s.themeModeSemantic(s.themeLight),
                icon: AsodyaIcons.sun,
                selected: _themeMode == ProfileThemeMode.light,
                onTap: () {
                  setState(() => _themeMode = ProfileThemeMode.light);
                  _recomputeDraftState();
                },
              ),
              _ThemeModeOption(
                key: const ValueKey<String>('theme_mode_dark'),
                label: s.themeDark,
                semanticLabel: s.themeModeSemantic(s.themeDark),
                icon: AsodyaIcons.moon,
                selected: _themeMode == ProfileThemeMode.dark,
                onTap: () {
                  setState(() => _themeMode = ProfileThemeMode.dark);
                  _recomputeDraftState();
                },
              ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.lg),
          Divider(height: 1, color: colors.border),
          const SizedBox(height: AsodyaSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      s.minimal3dTitle,
                      style: textTheme.labelLarge?.copyWith(
                        color: colors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.minimal3dBody,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AsodyaSpacing.md),
              Switch(
                key: const ValueKey<String>('field_minimal_3d_mode'),
                value: _minimal3dMode,
                activeThumbColor: colors.onBrandPurple,
                activeTrackColor: colors.brandPurple,
                onChanged: (bool value) {
                  setState(() => _minimal3dMode = value);
                  _recomputeDraftState();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyRow(
    BuildContext context,
    AsodyaColorTokens colors, {
    required String label,
    required String value,
    bool mono = false,
    Widget? trailing,
  }) {
    final TextTheme textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: colors.inkMuted,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: AsodyaTruncatedText(
            value,
            style: mono
                ? AsodyaTypography.monoStyle(
                    fontSize: 12,
                    color: colors.inkPrimary,
                  )
                : textTheme.bodySmall?.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w500,
                  ),
          ),
        ),
        ?trailing,
      ],
    );
  }

  Widget _buildTextField({
    required Key fieldKey,
    required String label,
    required TextEditingController controller,
    String? errorText,
    String? hintText,
    String? helperText,
    TextInputType? keyboardType,
    int maxLines = 1,
    int? minLines,
  }) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: textTheme.labelMedium?.copyWith(
            color: colors.inkPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: AsodyaSpacing.xs),
        TextFormField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          minLines: minLines,
          style: textTheme.bodyMedium?.copyWith(color: colors.inkPrimary),
          decoration: InputDecoration(
            hintText: hintText,
            helperText: errorText == null ? helperText : null,
            helperMaxLines: 2,
            errorText: errorText,
            errorMaxLines: 2,
          ),
        ),
      ],
    );
  }
}

class _ThemeModeOption extends StatelessWidget {
  const _ThemeModeOption({
    super.key,
    required this.label,
    required this.semanticLabel,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String semanticLabel;
  final AsodyaIconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens colors = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      child: Material(
        color: selected ? colors.surfaceL2 : colors.surfaceL1,
        borderRadius: AsodyaRadius.controlBorder,
        child: InkWell(
          onTap: onTap,
          borderRadius: AsodyaRadius.controlBorder,
          child: Container(
            constraints: const BoxConstraints(minWidth: 96),
            padding: const EdgeInsets.symmetric(
              horizontal: AsodyaSpacing.md,
              vertical: AsodyaSpacing.sm,
            ),
            decoration: BoxDecoration(
              borderRadius: AsodyaRadius.controlBorder,
              border: Border.all(
                color: selected ? colors.brandPurple : colors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AsodyaIcon(
                  icon,
                  size: 15,
                  color: selected ? colors.brandPurple : colors.inkMuted,
                ),
                const SizedBox(width: AsodyaSpacing.xs),
                Text(
                  label,
                  style: textTheme.labelMedium?.copyWith(
                    color: selected ? colors.inkPrimary : colors.inkMuted,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
