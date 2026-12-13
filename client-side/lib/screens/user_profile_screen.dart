import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart' show DatabaseException;

import '../database/user_database.dart';
import '../models/in_memory/daily_summary_snapshot.dart';
import '../models/tables/user_profile.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_tokens.dart';
import '../widgets/bottom_navigation.dart';
import '../widgets/diary_date_header.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_equal_row.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/saved_notification.dart';
import 'edit_profile_goals_dialog.dart';

class UserProfileScreen extends StatefulWidget {
  final UserProfile? _previewProfile;
  final UserDatabase? userDatabase;
  final ValueChanged<int>? onNavigationTap;

  const UserProfileScreen({super.key, this.userDatabase, this.onNavigationTap})
    : _previewProfile = null;

  const UserProfileScreen.preview({super.key, required UserProfile profile})
    : _previewProfile = profile,
      userDatabase = null,
      onNavigationTap = null;

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _personalForm = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _ageFormatter = DecimalNumberInputFormatter(
    maxIntegerDigits: 3,
    maxFractionDigits: 0,
  );
  bool _personalSubmitted = false;
  UserProfile? _profile;
  String? _gender;
  bool _loading = false;
  bool _loadFailed = false;
  bool _saving = false;
  bool _goalsDialogOpen = false;

  UserDatabase get _database => widget.userDatabase ?? UserDatabase.instance;
  bool get _isPreview => widget._previewProfile != null;

  @override
  void initState() {
    super.initState();
    if (_isPreview) {
      _loadFields(widget._previewProfile);
    } else {
      _loadProfile();
    }
  }

  static String? _normalizeGender(String? gender) =>
      switch (gender?.toLowerCase()) {
        'f' || 'žena' => 'F',
        'm' || 'muž' => 'M',
        _ => null,
      };

  void _loadFields(UserProfile? profile) {
    _profile = profile;
    _name.text = profile?.name ?? '';
    final age = profile?.age ?? 0;
    _age.text = age > 0 ? age.toString() : '';
    _gender = _normalizeGender(profile?.gender);
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final profile = await _database.getUserProfile();
      if (!mounted) return;
      setState(() => _loadFields(profile));
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _age.dispose();
    super.dispose();
  }

  Future<void> _savePersonalDetails() async {
    if (_saving || !_validatePersonalDetails()) return;
    FocusScope.of(context).unfocus();
    final changes = _personalChanges();
    final existing = _profile;
    if (existing == null) {
      await _editGoals(personalChanges: changes);
      return;
    }
    final hasChanges =
        changes['name'] != existing.name ||
        changes['age'] != existing.age ||
        changes['gender'] != _normalizeGender(existing.gender);
    if (!hasChanges) return;
    final saved = await _saveProfile(
      (current) => UserProfile.fromMap({...current!.toMap(), ...changes}),
    );
    if (saved && mounted && !_isPreview) {
      showSavedNotification(context, 'Osobní údaje byly uloženy.');
    }
  }

  Map<String, Object?> _personalChanges() => {
    'name': _name.text.trim(),
    'age': int.parse(_age.text.trim(), radix: 10),
    'gender': _gender!,
  };

  bool _validatePersonalDetails() {
    if (!_personalSubmitted) setState(() => _personalSubmitted = true);
    final invalid = _personalForm.currentState!.validateGranularly();
    if (invalid.isEmpty) return true;
    Scrollable.ensureVisible(invalid.first.context);
    return false;
  }

  Future<void> _editGoals({Map<String, Object?>? personalChanges}) async {
    if (_saving || _goalsDialogOpen) return;
    final creating = _profile == null;
    if (creating && personalChanges == null && !_validatePersonalDetails()) {
      return;
    }
    FocusScope.of(context).unfocus();
    final initial =
        _profile ??
        UserProfile(
          name: _name.text.trim(),
          age: int.parse(_age.text.trim(), radix: 10),
          gender: _gender!,
          weightKg: 0,
          heightCm: 0,
          dailyKcalGoal: 0,
          dailyProteinGoal: 0,
          dailyCarbsGoal: 0,
          dailyFatGoal: 0,
          dailyWaterGoalMl: const DailySummarySnapshot().goalLiters * 1000,
        );
    setState(() => _goalsDialogOpen = true);
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EditProfileGoalsDialog(
        profile: initial,
        creatingProfile: creating,
        onSave: (profile) => _saveProfile(
          (current) {
            if (current == null && creating) return profile;
            if (current == null) {
              throw StateError('The profile no longer exists');
            }
            return UserProfile.fromMap({
              ...current.toMap(),
              if (profile.weightKg != initial.weightKg)
                'weight_kg': profile.weightKg,
              'target_weight_kg': profile.targetWeightKg,
              'height_cm': profile.heightCm,
              'daily_kcal_goal': profile.dailyKcalGoal,
              'daily_kcal_expenditure_goal': profile.dailyKcalExpenditureGoal,
              'daily_protein_goal': profile.dailyProteinGoal,
              'daily_carbs_goal': profile.dailyCarbsGoal,
              'daily_fat_goal': profile.dailyFatGoal,
              ...?personalChanges,
            });
          },
          showErrorBanner: false,
          weightDate: DiaryDateUtils.formatDateKey(DateTime.now()),
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _goalsDialogOpen = false);
    if (saved != true || _isPreview) return;
    showSavedNotification(
      context,
      creating
          ? 'Osobní údaje byly uloženy.\nCíle byly úspěšně uloženy.'
          : 'Cíle byly úspěšně uloženy.',
    );
  }

  Future<bool> _saveProfile(
    UserProfile Function(UserProfile? current) buildProfile, {
    bool showErrorBanner = true,
    String? weightDate,
  }) async {
    if (!mounted || _saving) return false;
    setState(() => _saving = true);
    final UserProfile saved;
    try {
      saved = _isPreview
          ? buildProfile(_profile)
          : await _database.saveUserProfile(
              buildProfile,
              weightDate: weightDate,
            );
    } catch (error, stackTrace) {
      final resultCode = error is DatabaseException
          ? error.getResultCode()
          : null;
      debugPrint(
        'Profile save failed (${error.runtimeType}, SQLite code: $resultCode).',
      );
      debugPrintStack(stackTrace: stackTrace, maxFrames: 8);
      if (mounted && showErrorBanner) {
        showErrorNotification(context, 'Profil se nepodařilo uložit.');
      }
      return false;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return false;
    setState(() => _profile = saved);
    return true;
  }

  void _showPlaceholder(String featureName) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$featureName – funkce bude doplněna později.'),
          duration: const Duration(milliseconds: 2500),
        ),
      );
  }

  String _goalDirectionLabel(UserProfile? profile) {
    final target = profile?.targetWeightKg;
    if (profile == null || target == null || target == profile.weightKg) {
      return 'Udržet aktuální váhu';
    }
    if (target < profile.weightKg) {
      return 'Pozvolna zhubnout';
    }
    return 'Pozvolna přibrat';
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScaffold(
      useSafeAreaForBody: true,
      bottomNavigationBar: AppBottomNavigation(
        selectedIndex: 3,
        onTap: _saving || _goalsDialogOpen ? null : widget.onNavigationTap,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Profil', style: AppTextStyles.screenTitle),
          const SizedBox(height: AppSpacing.sectionLarge),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_loadFailed) ...[
            const Text('Profil se nepodařilo načíst.'),
            TextButton(
              onPressed: _loadProfile,
              style: TextButton.styleFrom(
                textStyle: AppTextStyles.actionButtonLabel,
              ),
              child: const Text('Zkusit znovu'),
            ),
          ] else ...[
            _buildGuestAccountCard(),
            const SizedBox(height: AppSpacing.sectionGap),
            Form(
              key: _personalForm,
              autovalidateMode: _personalSubmitted
                  ? AutovalidateMode.onUserInteraction
                  : AutovalidateMode.disabled,
              child: _buildPersonalDetails(),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            FilledButton(
              onPressed: _saving ? null : _savePersonalDetails,
              style: FilledButton.styleFrom(
                textStyle: AppTextStyles.primaryButtonLabel,
                backgroundColor: AppColors.green,
                foregroundColor: AppColors.white,
                disabledBackgroundColor: AppColors.green,
                disabledForegroundColor: AppColors.white,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
              ),
              child: const Text('Uložit údaje'),
            ),
            if (_profile == null)
              const Padding(
                padding: EdgeInsets.only(top: AppSpacing.smallGap),
                child: Text(
                  'Při prvním uložení vyplňte osobní údaje i cíle.',
                  style: AppTextStyles.bodyMuted,
                ),
              ),
            const SizedBox(height: AppSpacing.sectionGap),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Moje cíle', style: AppTextStyles.sectionTitle),
                TextButton.icon(
                  onPressed: _saving ? null : _editGoals,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.green,
                    textStyle: AppTextStyles.actionButtonLabel,
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 19),
                  label: const Text('Upravit'),
                ),
              ],
            ),
            _buildGoals(),
            const SizedBox(height: AppSpacing.sectionLarge),
            const Text('Správa a pomoc', style: AppTextStyles.sectionTitle),
            const SizedBox(height: AppSpacing.itemGap),
            _buildManagementCard(),
            const SizedBox(height: AppSpacing.sectionGap),
            _buildHighlightActionCard(
              icon: Icons.verified_user_outlined,
              title: 'Aplikace bez reklam',
              subtitle: 'Odstraň reklamy za poplatek.',
              actionLabel: 'Zobrazit nabídku',
              onTap: () => _showPlaceholder('Aplikace bez reklam'),
            ),
            const SizedBox(height: AppSpacing.itemGap),
            _buildHighlightActionCard(
              icon: Icons.favorite_border,
              title: 'Dobrovolný příspěvek',
              subtitle: 'Podpoř vývoj aplikace. Je to na tobě.',
              actionLabel: 'Přispět na vývoj',
              onTap: () => _showPlaceholder('Dobrovolný příspěvek'),
            ),
          ],
        ],
      ),
    );
  }

Widget _buildGuestAccountCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.lightGreen,
                foregroundColor: AppColors.green,
                child: Icon(Icons.person_outline, size: 24),
              ),
              const SizedBox(width: AppSpacing.itemGap),
              const Expanded(
                child: Text(
                  'Pokračuješ bez účtu',
                  style: AppTextStyles.sectionTitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smallGap),
          const Text(
            'Při ztrátě zařízení přijdete o své záznamy.',
            style: AppTextStyles.bodyMuted,
          ),
          const SizedBox(height: AppSpacing.itemGap),
          AppEqualRow(
            gap: AppSpacing.smallGap,
            children: [
              FilledButton(
                onPressed: () => _showPlaceholder('Registrace'),
                style: FilledButton.styleFrom(
                  textStyle: AppTextStyles.primaryButtonLabel,
                  backgroundColor: AppColors.green,
                  foregroundColor: AppColors.white,
                  disabledBackgroundColor: AppColors.green,
                  disabledForegroundColor: AppColors.white,
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                ),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Registrovat se',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
              OutlinedButton(
                onPressed: () => _showPlaceholder('Přihlášení'),
                style: OutlinedButton.styleFrom(
                  textStyle: AppTextStyles.actionButtonLabel,
                  foregroundColor: AppColors.green,
                  side: const BorderSide(color: AppColors.green),
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                ),
                child: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Přihlásit se',
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalDetails() {
    final errorColor = Theme.of(context).colorScheme.error;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Jméno (přezdívka)', style: AppTextStyles.fieldLabel),
          const SizedBox(height: AppSpacing.smallGap),
          AppTextField(
            fieldKey: const ValueKey('Jméno (přezdívka)'),
            controller: _name,
            focusedErrorBorderColor: errorColor,
            validator: (value) => (value?.trim().isEmpty ?? true)
                ? 'Zadejte jméno nebo přezdívku.'
                : null,
            textCapitalization: TextCapitalization.words,
            fillColor: AppColors.background,
            borderRadius: AppRadii.chip,
          ),
          const SizedBox(height: AppSpacing.itemGap),
          const Text('Věk', style: AppTextStyles.fieldLabel),
          const SizedBox(height: AppSpacing.smallGap),
          AppTextField(
            fieldKey: const ValueKey('Věk'),
            controller: _age,
            focusedErrorBorderColor: errorColor,
            inputFormatters: [_ageFormatter],
            validator: (value) {
              final text = value?.trim() ?? '';
              final age = int.tryParse(text, radix: 10);
              return _ageFormatter.accepts(text) &&
                      age != null &&
                      age >= 1 &&
                      age <= 120
                  ? null
                  : 'Zadejte věk od 1 do 120 let.';
            },
            keyboardType: TextInputType.number,
            // Let the numeric formatter reject line breaks in pasted text.
            maxLines: null,
            fillColor: AppColors.background,
            borderRadius: AppRadii.chip,
          ),
          const SizedBox(height: AppSpacing.itemGap),
          const Text('Pohlaví', style: AppTextStyles.fieldLabel),
          const SizedBox(height: AppSpacing.smallGap),
          DropdownButtonFormField<String>(
            initialValue: _gender,
            isExpanded: true,
            style: AppTextStyles.body,
            decoration: InputDecoration(
              fillColor: AppColors.background,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.chip),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
            hint: const Text('Vyberte pohlaví', style: AppTextStyles.hint),
            items: const [
              DropdownMenuItem(value: 'F', child: Text('Žena')),
              DropdownMenuItem(value: 'M', child: Text('Muž')),
            ],
            validator: (value) => value == null ? 'Vyberte pohlaví.' : null,
            onChanged: (value) => _gender = value,
          ),
        ],
      ),
    );
  }

  Widget _buildGoals() {
    final profile = _profile;
    final targetWeight = profile?.targetWeightKg;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.track_changes,
                        color: AppColors.green,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.smallGap),
                      Expanded(
                        child: Text(
                          _goalDirectionLabel(profile),
                          style: AppTextStyles.body.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.itemGap),
                  AppEqualRow(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _metric(
                        'Aktuální váha',
                        _quantity(profile?.weightKg, 'kg'),
                      ),
                      _metric(
                        'Cílová váha',
                        targetWeight == null
                            ? '—'
                            : _quantity(targetWeight, 'kg'),
                      ),
                      _metric('Výška', _quantity(profile?.heightCm, 'cm')),
                    ],
                  ),
                ],
              ),
            ),
            ColoredBox(
              color: AppColors.lightGreen,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Denní příjem',
                                style: AppTextStyles.fieldLabel,
                              ),
                              const SizedBox(height: AppSpacing.smallGap),
                              Text.rich(
                                TextSpan(
                                  text: profile == null
                                      ? '—'
                                      : _formatNumber(profile.dailyKcalGoal),
                                  children: profile == null
                                      ? null
                                      : const [
                                          TextSpan(
                                            text: ' kcal',
                                            style: AppTextStyles.body,
                                          ),
                                        ],
                                ),
                                style: AppTextStyles.screenTitle.copyWith(
                                  color: AppColors.green,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.smallGap),
                        const CircleAvatar(
                          backgroundColor: AppColors.background,
                          foregroundColor: AppColors.green,
                          child: Icon(CupertinoIcons.flame),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.itemGap),
                    _metric(
                      'Denní výdej',
                      _quantity(profile?.dailyKcalExpenditureGoal, 'kcal'),
                    ),
                    const SizedBox(height: AppSpacing.itemGap),
                    const Divider(),
                    const SizedBox(height: AppSpacing.itemGap),
                    AppEqualRow(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _metric(
                          'Bílkoviny',
                          _quantity(profile?.dailyProteinGoal, 'g'),
                          compact: true,
                          labelColor: AppColors.macroProteinOver,
                        ),
                        _metric(
                          'Sacharidy',
                          _quantity(profile?.dailyCarbsGoal, 'g'),
                          compact: true,
                          labelColor: AppColors.macroCarbsOver,
                        ),
                        _metric(
                          'Tuky',
                          _quantity(profile?.dailyFatGoal, 'g'),
                          compact: true,
                          labelColor: AppColors.macroFatOver,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManagementCard() {
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card - 1),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            children: [
              _buildActionRow(
                icon: Icons.download_outlined,
                label: 'Export záznamů',
                onTap: () => _showPlaceholder('Export záznamů'),
              ),
              const Divider(height: 1),
              _buildActionRow(
                icon: Icons.bug_report_outlined,
                label: 'Nahlásit chybu',
                onTap: () => _showPlaceholder('Nahlásit chybu'),
              ),
              const Divider(height: 1),
              _buildActionRow(
                icon: Icons.sync_alt,
                label: 'Přejít na jiné zařízení',
                onTap: () => _showPlaceholder('Přejít na jiné zařízení'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionRow({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppColors.green),
      title: Text(
        label,
        style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
      ),
      trailing: const Icon(Icons.chevron_right, color: AppColors.muted),
      onTap: _saving ? null : onTap,
    );
  }

  Widget _buildHighlightActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onTap,
  }) {
    return Material(
      color: AppColors.lightGreen,
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.card),
        onTap: _saving ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppColors.white,
                foregroundColor: AppColors.green,
                child: Icon(icon, size: 22),
              ),
              const SizedBox(width: AppSpacing.itemGap),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTextStyles.sectionTitle),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppTextStyles.bodyMuted),
                    const SizedBox(height: AppSpacing.smallGap),
                    Text(
                      actionLabel,
                      style: AppTextStyles.actionButtonLabel.copyWith(
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(
    String label,
    String value, {
    bool compact = false,
    Color? labelColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: labelColor != null
              ? AppTextStyles.caption.copyWith(
                  color: labelColor,
                  fontWeight: FontWeight.w600,
                )
              : AppTextStyles.caption,
        ),
        const SizedBox(height: AppSpacing.smallGap),
        Text(
          value,
          style: compact
              ? AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)
              : AppTextStyles.sectionTitle,
        ),
      ],
    );
  }

  String _quantity(double? value, String unit) =>
      value == null ? '—' : '${_formatNumber(value)} $unit';

  String _formatNumber(double value) {
    final number = value.toString().replaceFirst(RegExp(r'\.0$'), '');
    final parts = number.split('.');
    final whole = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => '\u00a0',
    );
    return parts.length == 1 ? whole : '$whole,${parts.last}';
  }
}