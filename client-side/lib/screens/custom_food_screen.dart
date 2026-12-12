import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/user_database.dart';
import '../models/in_memory/food_search_result.dart';
import '../models/tables/custom_food.dart';
import '../models/tables/diary_entry.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/diary_action_flows.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_labeled_input_row.dart';
import '../widgets/primitives/app_macro_pill.dart';
import '../widgets/primitives/app_search_bar.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/save_entry_button.dart';
import '../widgets/saved_notification.dart';
import 'ean_scanner_screen.dart';
import 'food_detail_screen.dart';
import 'saved_custom_items_screen.dart';

/// Form screen for creating or editing a user's custom food item (`CustomFood`).
class CustomFoodScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final CustomFood? editingFood;
  final UserDatabase? userDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final bool embedded;
  final bool openedFromSaved;
  final String? initialEan;
  final bool returnEntryOnSave;

  /// Optional callback invoked after saving (e.g., when launched from EAN scan).
  final ValueChanged<CustomFood>? onFoodSaved;

  const CustomFoodScreen({
    super.key,
    this.selectedDate,
    this.editingFood,
    this.userDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.embedded = false,
    this.openedFromSaved = false,
    this.initialEan,
    this.returnEntryOnSave = false,
    this.onFoodSaved,
  });

  @override
  State<CustomFoodScreen> createState() => _CustomFoodScreenState();
}

class _CustomFoodScreenState extends State<CustomFoodScreen> {
  UserDatabase get _db => widget.userDatabase ?? UserDatabase.instance;

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _eanController;
  late final TextEditingController _kcalController;
  late final TextEditingController _proteinController;
  late final TextEditingController _carbsController;
  late final TextEditingController _sugarsController;
  late final TextEditingController _fatController;
  late final TextEditingController _saturatedFatController;
  late final TextEditingController _fibersController;
  late final TextEditingController _saltController;

  late final FocusNode _eanFocusNode;
  late final FocusNode _kcalFocusNode;
  late final FocusNode _proteinFocusNode;
  late final FocusNode _carbsFocusNode;
  late final FocusNode _sugarsFocusNode;
  late final FocusNode _fatFocusNode;
  late final FocusNode _saturatedFatFocusNode;
  late final FocusNode _fibersFocusNode;
  late final FocusNode _saltFocusNode;

  String _unit = 'g';
  CustomFood? _editingFood;
  bool _isSaving = false;
  final Map<String, String?> _fieldErrors = {};
  String? _errorMessage;

  static final List<TextInputFormatter> _decimalFormatters = [
    DecimalNumberInputFormatter(
      maxIntegerDigits: 5,
      maxFractionDigits: 2,
      allowDecimalComma: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _editingFood = widget.editingFood;
    _nameController = TextEditingController();
    _eanController = TextEditingController();
    _kcalController = TextEditingController();
    _proteinController = TextEditingController();
    _carbsController = TextEditingController();
    _sugarsController = TextEditingController();
    _fatController = TextEditingController();
    _saturatedFatController = TextEditingController();
    _fibersController = TextEditingController();
    _saltController = TextEditingController();

    _eanFocusNode = FocusNode();
    _kcalFocusNode = FocusNode();
    _proteinFocusNode = FocusNode();
    _carbsFocusNode = FocusNode();
    _sugarsFocusNode = FocusNode();
    _fatFocusNode = FocusNode();
    _saturatedFatFocusNode = FocusNode();
    _fibersFocusNode = FocusNode();
    _saltFocusNode = FocusNode();

    if (_editingFood != null) {
      _fillForm(_editingFood!);
    } else if (widget.initialEan != null &&
        widget.initialEan!.trim().isNotEmpty) {
      _eanController.text = widget.initialEan!.trim();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _eanController.dispose();
    _kcalController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _sugarsController.dispose();
    _fatController.dispose();
    _saturatedFatController.dispose();
    _fibersController.dispose();
    _saltController.dispose();
    _eanFocusNode.dispose();
    _kcalFocusNode.dispose();
    _proteinFocusNode.dispose();
    _carbsFocusNode.dispose();
    _sugarsFocusNode.dispose();
    _fatFocusNode.dispose();
    _saturatedFatFocusNode.dispose();
    _fibersFocusNode.dispose();
    _saltFocusNode.dispose();
    super.dispose();
  }

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString().replaceAll('.', ',');
  }

  void _fillForm(CustomFood food) {
    _editingFood = food;
    _unit = food.unit == 'ml' ? 'ml' : 'g';
    _nameController.text = food.name;
    _eanController.text = food.ean;
    _kcalController.text = _formatNumber(food.kcalPer100);
    _proteinController.text = _formatNumber(food.proteinG);
    _carbsController.text = _formatNumber(food.carbsG);
    _sugarsController.text =
        food.sugarsG == 0 ? '' : _formatNumber(food.sugarsG);
    _fatController.text = _formatNumber(food.fatG);
    _saturatedFatController.text =
        food.saturatedFatG == 0 ? '' : _formatNumber(food.saturatedFatG);
    _fibersController.text =
        food.fibersG == 0 ? '' : _formatNumber(food.fibersG);
    _saltController.text = food.saltG == 0 ? '' : _formatNumber(food.saltG);
  }

  void _resetForm() {
    setState(() {
      _editingFood = null;
      _unit = 'g';
      _fieldErrors.clear();
      _errorMessage = null;
      _nameController.clear();
      _eanController.clear();
      _kcalController.clear();
      _proteinController.clear();
      _carbsController.clear();
      _sugarsController.clear();
      _fatController.clear();
      _saturatedFatController.clear();
      _fibersController.clear();
      _saltController.clear();
    });
  }

  Future<void> _openSavedItems() async {
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (widget.openedFromSaved && Navigator.canPop(context)) {
      Navigator.pop(context);
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SavedCustomItemsScreen(
          selectedDate: widget.selectedDate,
          userDatabase: widget.userDatabase,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
        ),
      ),
    );
  }

  Future<void> _scanEan() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const EanScannerScreen(returnEanOnly: true),
      ),
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      setState(() {
        _eanController.text = scanned.trim();
      });
    }
  }

  CustomFood _buildFoodFromInputs() {
    final name = _nameController.text.trim();
    final kcal = CustomFood.parseNullableNumber(_kcalController.text);
    final protein =
        CustomFood.parseNullableNumber(_proteinController.text) ?? 0.0;
    final carbs = CustomFood.parseNullableNumber(_carbsController.text) ?? 0.0;
    final sugars =
        CustomFood.parseNullableNumber(_sugarsController.text) ?? 0.0;
    final fat = CustomFood.parseNullableNumber(_fatController.text) ?? 0.0;
    final satFat =
        CustomFood.parseNullableNumber(_saturatedFatController.text) ?? 0.0;
    final fibers =
        CustomFood.parseNullableNumber(_fibersController.text) ?? 0.0;
    final salt = CustomFood.parseNullableNumber(_saltController.text) ?? 0.0;

    if (kcal == null) {
      throw const CustomFoodValidationException(
        'Zadejte energetickou hodnotu (kcal).',
        field: 'kcalPer100',
      );
    }

    final food = CustomFood(
      id: _editingFood?.id,
      ean: _eanController.text.trim(),
      name: name,
      unit: _unit,
      kcalPer100: kcal,
      proteinG: protein,
      carbsG: carbs,
      sugarsG: sugars,
      fatG: fat,
      saturatedFatG: satFat,
      fibersG: fibers,
      saltG: salt,
    );
    food.validate();
    return food;
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Vyplňte název potraviny';
    }
    return null;
  }

  String? _validateEan(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    if (!RegExp(r'^(\d{8}|\d{12}|\d{13}|\d{14})$').hasMatch(trimmed)) {
      return 'EAN musí mít 8, 12, 13 nebo 14 číslic';
    }
    return null;
  }

  String? _validateKcal(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return 'Povinný údaj';
    final val = CustomFood.parseNullableNumber(trimmed);
    if (val == null || val.isNaN || val.isInfinite) {
      return 'Neplatná hodnota';
    }
    if (val < 0) return 'Energie nesmí být záporná';
    if (val > CustomFood.maxKcalPer100) return 'Max. 10 000 kcal';
    return null;
  }

  void _onFieldChanged(String key) {
    final hasError = _fieldErrors[key] != null ||
        _errorMessage != null ||
        (key == 'carbs' && _fieldErrors['sugars'] != null) ||
        (key == 'fat' && _fieldErrors['satFat'] != null);
    if (!hasError) return;
    setState(() {
      _fieldErrors[key] = null;
      _errorMessage = null;
      if (key == 'carbs') _fieldErrors['sugars'] = null;
      if (key == 'fat') _fieldErrors['satFat'] = null;
    });
  }

  bool _validateFormOnSave() {
    final errors = <String, String?>{
      'name': _validateName(_nameController.text),
      'ean': _validateEan(_eanController.text),
      'kcal': _validateKcal(_kcalController.text),
      'protein': _validateOptionalNonNegative(
        _proteinController.text,
        label: 'Bílkoviny',
        required: true,
      ),
      'carbs': _validateOptionalNonNegative(
        _carbsController.text,
        label: 'Sacharidy',
        required: true,
      ),
      'sugars': _validateOptionalNonNegative(
        _sugarsController.text,
        label: 'Cukry',
        parentRaw: _carbsController.text,
        parentLabel: 'sacharidy',
      ),
      'fat': _validateOptionalNonNegative(
        _fatController.text,
        label: 'Tuky',
        required: true,
      ),
      'satFat': _validateOptionalNonNegative(
        _saturatedFatController.text,
        label: 'Nasycené MK',
        parentRaw: _fatController.text,
        parentLabel: 'tuky',
      ),
      'fibers': _validateOptionalNonNegative(
        _fibersController.text,
        label: 'Vláknina',
      ),
      'salt': _validateOptionalNonNegative(
        _saltController.text,
        label: 'Sůl',
      ),
    };
    setState(() {
      _fieldErrors
        ..clear()
        ..addAll(errors);
      _errorMessage = null;
    });
    return errors.values.every((e) => e == null);
  }

  bool _hasFoodChanges(CustomFood next, CustomFood previous) {
    return next.name != previous.name ||
        next.ean != previous.ean ||
        next.unit != previous.unit ||
        next.kcalPer100 != previous.kcalPer100 ||
        next.proteinG != previous.proteinG ||
        next.carbsG != previous.carbsG ||
        next.sugarsG != previous.sugarsG ||
        next.fatG != previous.fatG ||
        next.saturatedFatG != previous.saturatedFatG ||
        next.fibersG != previous.fibersG ||
        next.saltG != previous.saltG;
  }

  Future<void> _saveProduct({bool logToDiaryAfterSave = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_validateFormOnSave()) return;

    setState(() => _isSaving = true);
    try {
      final validatedFood = _buildFoodFromInputs();
      final existing = _editingFood;
      final wasEditing = existing != null;

      if (wasEditing && !_hasFoodChanges(validatedFood, existing)) {
        if (logToDiaryAfterSave && existing.id != null) {
          await _openFoodDetailForDiary(existing);
          return;
        }
        if (widget.openedFromSaved && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        return;
      }

      CustomFood savedFood;

      if (!wasEditing) {
        final newId = await _db.insertCustomFood(validatedFood);
        savedFood = validatedFood.copyWith(id: newId);
      } else {
        await _db.updateCustomFood(validatedFood);
        savedFood = validatedFood;
      }

      widget.onFoodSaved?.call(savedFood);
      if (!mounted) return;

      final message = wasEditing
          ? 'Potravina „${savedFood.name}“ byla upravena.'
          : 'Potravina „${savedFood.name}“ byla uložena.';

      if (wasEditing && widget.openedFromSaved && Navigator.canPop(context)) {
        Navigator.pop(context, message);
        return;
      }

      if (!wasEditing) {
        _resetForm();
      } else {
        setState(() => _editingFood = savedFood);
      }

      if (logToDiaryAfterSave && savedFood.id != null) {
        await _openFoodDetailForDiary(savedFood);
        return;
      }

      showSavedNotification(context, message);
    } on CustomFoodValidationException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      showErrorNotification(context, 'Potravinu se nepodařilo uložit.');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _openFoodDetailForDiary(CustomFood food) async {
    if (food.id == null) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final result = FoodSearchResult(
      id: food.id!,
      name: food.name,
      source: FoodSource.custom,
      kcalPer100: food.kcalPer100,
      proteinPer100: food.proteinG,
      carbsPer100: food.carbsG,
      fatPer100: food.fatG,
      sugarsPer100: food.sugarsG,
      saturatedFatPer100: food.saturatedFatG,
      fibersPer100: food.fibersG,
      saltPer100: food.saltG,
      unit: food.unit,
      ean: food.ean,
    );

    final savedEntry = await Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodDetailScreen(
          food: result,
          selectedDate: widget.selectedDate ?? DateTime.now(),
          diaryEntryService: widget.diaryEntryService,
          userDatabase: widget.userDatabase,
        ),
      ),
    );
    if (!mounted || savedEntry == null) return;

    if (widget.returnEntryOnSave && Navigator.canPop(context)) {
      Navigator.pop(context, savedEntry);
      return;
    }

    DiaryActionFlows.redirectToTodayDiaryAfterFoodSave(
      context,
      userDatabase: widget.userDatabase,
      foodSearchService: widget.foodSearchService,
      diaryEntryService: widget.diaryEntryService,
    );
  }

  Future<void> _confirmAndDelete(CustomFood food) async {
    if (food.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Smazat vlastní potravinu?'),
        content: Text(
          'Opravdu chcete trvale odstranit potravinu „${food.name}“ z vaší databáze?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Zrušit'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.deleteRed),
            child: const Text('Smazat'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _db.deleteCustomFood(food.id!);
    if (!mounted) return;

    final message = 'Potravina „${food.name}“ byla smazána.';
    if (widget.openedFromSaved && Navigator.canPop(context)) {
      Navigator.pop(context, message);
      return;
    }

    _resetForm();
    showSavedNotification(context, message);
  }

  String? _validateOptionalNonNegative(
    String? raw, {
    required String label,
    bool required = false,
    String? parentRaw,
    String? parentLabel,
  }) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return required ? 'Povinný údaj' : null;
    }
    final value = CustomFood.parseNullableNumber(trimmed);
    if (value == null || value.isNaN || value.isInfinite) {
      return 'Neplatné číslo';
    }
    if (value < 0) {
      return '$label nesmí být záporná';
    }
    if (value > CustomFood.maxNutrientsPer100G) {
      return 'Max. 100 g';
    }
    if (parentRaw != null && parentLabel != null) {
      final parentVal = CustomFood.parseNullableNumber(parentRaw) ?? 0.0;
      if (parentVal >= 0 && value > parentVal) {
        return 'Vyšší než $parentLabel';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _editingFood != null;
    final formBody = _buildFormBody();
    final footer = _buildFooter(isEditing);

    if (widget.embedded) {
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageHorizontal,
                  4,
                  AppSpacing.pageHorizontal,
                  AppSpacing.pageVertical,
                ),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: formBody,
              ),
            ),
            footer,
          ],
        ),
      );
    }

    return AppFormScaffold(
      header: AppScreenHeader(
        title: isEditing ? 'Upravit potravinu' : 'Vlastní potravina',
        showDates: false,
        onBack: () {
          if (!_isSaving) Navigator.maybePop(context);
        },
        trailing: AppHeaderActionPill(
          key: const Key('custom_food_saved_button'),
          label: 'Vlastní jídla',
          icon: Icons.format_list_bulleted,
          onTap: _openSavedItems,
        ),
      ),
      body: formBody,
      footer: footer,
    );
  }

  Widget _buildFormBody() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Název', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 4),
          AppTextField(
            fieldKey: const Key('custom_food_name_field'),
            controller: _nameController,
            enabled: !_isSaving,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => _eanFocusNode.requestFocus(),
            onChanged: (_) => _onFieldChanged('name'),
            errorText: _fieldErrors['name'],
            hintText: 'Např. Ovesné vločky jemné',
            constraints: const BoxConstraints(minHeight: 46),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
          ),
          const SizedBox(height: 10),
          const Text('EAN (volitelné)', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 4),
          AppTextField(
            fieldKey: const Key('custom_food_ean_field'),
            controller: _eanController,
            focusNode: _eanFocusNode,
            enabled: !_isSaving,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            onFieldSubmitted: (_) => _kcalFocusNode.requestFocus(),
            onChanged: (_) => _onFieldChanged('ean'),
            errorText: _fieldErrors['ean'],
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(14),
            ],
            hintText: 'Např. 8594001234567',
            constraints: const BoxConstraints(minHeight: 46),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            suffixIcon: SizedBox(
              height: 44,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 1,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    color: AppColors.border,
                  ),
                  AppEanScanButton(
                    onTap: _isSaving ? null : _scanEan,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    iconSize: 18,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                const Expanded(
                  child: Text(
                    'Hodnoty z obalu',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.smallGap),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.65,
                  ),
                  child: AppUnitPillSwitch(
                    unit: _unit,
                    enabled: !_isSaving,
                    onChanged: (selectedUnit) {
                      setState(() => _unit = selectedUnit);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.smallGap),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              children: [
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_kcal_field'),
                  label: 'Energie',
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.green,
                  ),
                  hintText: '0',
                  unit: 'kcal',
                  controller: _kcalController,
                  focusNode: _kcalFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _proteinFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['kcal'],
                  onChanged: (_) => _onFieldChanged('kcal'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_protein_field'),
                  label: 'Bílkoviny',
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.macroProteinOver,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _proteinController,
                  focusNode: _proteinFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _carbsFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['protein'],
                  onChanged: (_) => _onFieldChanged('protein'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_carbs_field'),
                  label: 'Sacharidy',
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.macroCarbsOver,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _carbsController,
                  focusNode: _carbsFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _sugarsFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['carbs'],
                  onChanged: (_) => _onFieldChanged('carbs'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_sugars_field'),
                  label: 'z toho cukry',
                  labelLeftPadding: 14,
                  labelStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.muted,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _sugarsController,
                  focusNode: _sugarsFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _fatFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['sugars'],
                  onChanged: (_) => _onFieldChanged('sugars'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_fat_field'),
                  label: 'Tuky',
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.macroFatOver,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _fatController,
                  focusNode: _fatFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _saturatedFatFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['fat'],
                  onChanged: (_) => _onFieldChanged('fat'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_sat_fat_field'),
                  label: 'z toho nasycené',
                  labelLeftPadding: 14,
                  labelStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.muted,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _saturatedFatController,
                  focusNode: _saturatedFatFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _fibersFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['satFat'],
                  onChanged: (_) => _onFieldChanged('satFat'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_fibers_field'),
                  label: 'Vláknina',
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _fibersController,
                  focusNode: _fibersFocusNode,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _saltFocusNode.requestFocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['fibers'],
                  onChanged: (_) => _onFieldChanged('fibers'),
                ),
                const Divider(color: AppColors.border, height: 10),
                AppLabeledInputRow(
                  fieldKey: const Key('custom_food_salt_field'),
                  label: 'Sůl',
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkGreen,
                  ),
                  hintText: '0',
                  unit: 'g',
                  controller: _saltController,
                  focusNode: _saltFocusNode,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  enabled: !_isSaving,
                  minFieldWidth: 96,
                  maxFieldWidth: 126,
                  borderRadius: AppRadii.pill,
                  fieldConstraints: const BoxConstraints(minHeight: 34),
                  fieldContentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  inputFormatters: _decimalFormatters,
                  errorText: _fieldErrors['salt'],
                  onChanged: (_) => _onFieldChanged('salt'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(bool isEditing) {
    if (isEditing && _editingFood != null) {
      return AppActionFooter(
        secondaryButtonKey: const Key('custom_food_delete_editing_button'),
        secondaryLabel: 'Smazat potravinu',
        secondaryDestructive: true,
        onSecondaryPressed: () => _confirmAndDelete(_editingFood!),
        primaryButtonKey: const Key('custom_food_save_button'),
        primaryLabel: 'Uložit změny',
        onPrimaryPressed: () => _saveProduct(),
        loading: _isSaving,
        errorMessage: _errorMessage,
      );
    }

    return AppActionFooter(
      secondaryButtonKey: const Key('custom_food_save_and_log_button'),
      secondaryLabel: 'Uložit a zapsat do deníku',
      onSecondaryPressed: () => _saveProduct(logToDiaryAfterSave: true),
      primaryButtonKey: const Key('custom_food_save_button'),
      primaryLabel: 'Uložit potravinu',
      onPrimaryPressed: () => _saveProduct(),
      loading: _isSaving,
      errorMessage: _errorMessage,
    );
  }
}
