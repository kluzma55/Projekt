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
import '../widgets/diary_action_flows.dart';
import 'ean_scanner_screen.dart';
import 'food_detail_screen.dart';

class CustomFoodScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final CustomFood? editingFood;
  final UserDatabase? userDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final bool embedded;
  final String? initialEan;
  final bool returnEntryOnSave;

  /// Volitelný callback po uložení (např. při výběru potraviny do receptu).
  final ValueChanged<CustomFood>? onFoodSaved;

  const CustomFoodScreen({
    super.key,
    this.selectedDate,
    this.editingFood,
    this.userDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.embedded = false,
    this.initialEan,
    this.returnEntryOnSave = false,
    this.onFoodSaved,
  });

  @override
  State<CustomFoodScreen> createState() => _CustomFoodScreenState();
}

class _CustomFoodScreenState extends State<CustomFoodScreen> {
  static const int _recentFoodsLimit = 5;
  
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
  final TextEditingController _searchController = TextEditingController();

  String _unit = 'g';
  CustomFood? _editingFood;
  bool _isSaving = false;
  bool _isLoadingList = true;
  List<CustomFood> _customFoods = [];

  static final List<TextInputFormatter> _decimalFormatters = [
    TextInputFormatter.withFunction((oldValue, newValue) {
      final text = newValue.text;
      if (text.isEmpty) return newValue;
      // Povolí pouze číslice a maximálně jednu desetinnou čárku nebo tečku
      if (RegExp(r'^\d*([.,]\d{0,2})?$').hasMatch(text)) {
        return newValue;
      }
      return oldValue;
    }),
  ];

  static final List<TextInputFormatter> _integerFormatters = [
    FilteringTextInputFormatter.digitsOnly,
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

    if (_editingFood != null) {
      _fillForm(_editingFood!);
    } else if (widget.initialEan != null && widget.initialEan!.trim().isNotEmpty) {
      _eanController.text = widget.initialEan!.trim();
    }
    _loadCustomFoods();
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
    _searchController.dispose();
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
    _proteinController.text =
        food.proteinG == 0 ? '' : _formatNumber(food.proteinG);
    _carbsController.text = food.carbsG == 0 ? '' : _formatNumber(food.carbsG);
    _sugarsController.text =
        food.sugarsG == 0 ? '' : _formatNumber(food.sugarsG);
    _fatController.text = food.fatG == 0 ? '' : _formatNumber(food.fatG);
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

  Future<void> _loadCustomFoods([String query = '']) async {
    setState(() => _isLoadingList = true);
    try {
      final trimmed = query.trim();
      final items = trimmed.isEmpty
          ? await _db.getAllCustomFoods()
          : await _db.searchCustomFoodsByName(trimmed);
      if (!mounted) return;
      setState(() {
        _customFoods = items;
        _isLoadingList = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingList = false);
    }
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

  CustomFood? _buildFoodFromInputs() {
    final name = _nameController.text.trim();
    final kcal = CustomFood.parseNullableNumber(_kcalController.text);
    final protein = CustomFood.parseNullableNumber(_proteinController.text) ?? 0.0;
    final carbs = CustomFood.parseNullableNumber(_carbsController.text) ?? 0.0;
    final sugars = CustomFood.parseNullableNumber(_sugarsController.text) ?? 0.0;
    final fat = CustomFood.parseNullableNumber(_fatController.text) ?? 0.0;
    final satFat =
        CustomFood.parseNullableNumber(_saturatedFatController.text) ?? 0.0;
    final fibers = CustomFood.parseNullableNumber(_fibersController.text) ?? 0.0;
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

  Future<void> _saveProduct({bool logToDiaryAfterSave = false}) async {
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (!isFormValid) return;

    setState(() => _isSaving = true);
    try {
      final validatedFood = _buildFoodFromInputs()!;
      CustomFood savedFood;

      if (_editingFood == null) {
        final newId = await _db.insertCustomFood(validatedFood);
        savedFood = validatedFood.copyWith(id: newId);
      } else {
        await _db.updateCustomFood(validatedFood);
        savedFood = validatedFood;
      }

      widget.onFoodSaved?.call(savedFood);
      await _loadCustomFoods(_searchController.text);

      if (!mounted) return;

      final wasEditing = _editingFood != null;
      _resetForm();

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              wasEditing
                  ? 'Potravina „${savedFood.name}“ byla upravena.'
                  : 'Potravina „${savedFood.name}“ byla uložena.',
            ),
            backgroundColor: AppColors.green,
          ),
        );

      if (logToDiaryAfterSave && savedFood.id != null) {
        await _openFoodDetailForDiary(savedFood);
      }
    } on CustomFoodValidationException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(e.message),
            backgroundColor: Colors.red.shade700,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _openFoodDetailForDiary(CustomFood food) async {
    if (food.id == null) return;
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
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            child: const Text('Smazat'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _db.deleteCustomFood(food.id!);
    if (_editingFood?.id == food.id) {
      _resetForm();
    }
    await _loadCustomFoods(_searchController.text);

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Potravina „${food.name}“ byla smazána.'),
        ),
      );
  }

  String? _validateOptionalNonNegative(
    String? raw, {
    required String label,
    String? parentRaw,
    String? parentLabel,
  }) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return null; // Nepovinné pole -> uloží se jako 0
    final value = CustomFood.parseNullableNumber(trimmed);
    if (value == null || value.isNaN || value.isInfinite) {
      return 'Neplatné číslo';
    }
    if (value < 0) {
      return '$label nesmí být záporné';
    }
    if (parentRaw != null && parentLabel != null) {
      final parentVal = CustomFood.parseNullableNumber(parentRaw) ?? 0.0;
      if (parentVal >= 0 && value > parentVal) {
        return 'Nesmí být vyšší než $parentLabel';
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _editingFood != null;
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFormCard(isEditing),
          const SizedBox(height: 24),
          _buildSavedFoodsSection(),
        ],
      ),
    );

    if (widget.embedded) {
      return content;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppScreenHeader(
              title: isEditing ? 'Upravit potravinu' : 'Vlastní potravina',
              showDates: false,
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }

  Widget _buildFormCard(bool isEditing) {
    return Form(
      key: _formKey,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Název potraviny *',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('custom_food_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Např. Ovesné vločky jemné',
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Vyplňte název potraviny';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            const Text(
              'EAN (volitelné)',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('custom_food_ean_field'),
              controller: _eanController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(14),
              ],
              validator: (value) {
                final trimmed = (value ?? '').trim();
                if (trimmed.isEmpty) return null; //EAN je velitelný
                if (!RegExp(r'^(\d{8}|\d{12}|\d{13}|\d{14})$').hasMatch(trimmed)) {
                  return 'EAN musí mít 8, 12, 13 nebo 14 číslic';
                }
                return null;
              },
              decoration: InputDecoration(
                hintText: 'Např. 8594001234567',
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  tooltip: 'Naskenovat čárový kód',
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: _scanEan,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Výživové údaje',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                Container(
                  width: 86,
                  padding:
                      const EdgeInsets.fromLTRB(14, 4, 10, 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.foodSoftGreen,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'NA 100 $_unit',
                    style: TextStyle(
                      color: AppColors.green,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _buildUnitRow(),
            const Divider(height: 20),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_kcal_field'),
              label: 'Energie *',
              suffix: 'kcal',
              controller: _kcalController,
              hint: '0',
              allowDecimal: false,
              validator: (raw) {
                final trimmed = (raw ?? '').trim();
                if (trimmed.isEmpty) {
                  return 'Vyplňte energii';
                }
                final val = CustomFood.parseNullableNumber(trimmed);
                if (val == null || val.isNaN || val.isInfinite) {
                  return 'Neplatná hodnota';
                }
                if (val < 0) {
                  return 'Energie nesmí být záporná';
                }
                return null;
              },
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_protein_field'),
              label: 'Bílkoviny',
              suffix: 'g',
              controller: _proteinController,
              validator: (v) =>
                  _validateOptionalNonNegative(v, label: 'Bílkoviny'),
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_carbs_field'),
              label: 'Sacharidy',
              suffix: 'g',
              controller: _carbsController,
              validator: (v) =>
                  _validateOptionalNonNegative(v, label: 'Sacharidy'),
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_sugars_field'),
              label: 'z toho cukry',
              suffix: 'g',
              indented: true,
              controller: _sugarsController,
              validator: (v) => _validateOptionalNonNegative(
                v,
                label: 'Cukry',
                parentRaw: _carbsController.text,
                parentLabel: 'sacharidy',
              ),
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_fat_field'),
              label: 'Tuky',
              suffix: 'g',
              controller: _fatController,
              validator: (v) => _validateOptionalNonNegative(v, label: 'Tuky'),
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_sat_fat_field'),
              label: 'z toho nasycené mastné kyseliny',
              suffix: 'g',
              indented: true,
              controller: _saturatedFatController,
              validator: (v) => _validateOptionalNonNegative(
                v,
                label: 'Nasycené MK',
                parentRaw: _fatController.text,
                parentLabel: 'tuky',
              ),
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_fibers_field'),
              label: 'Vláknina',
              suffix: 'g',
              controller: _fibersController,
              validator: (v) =>
                  _validateOptionalNonNegative(v, label: 'Vláknina'),
            ),
            _buildNutrientRow(
              fieldKey: const Key('custom_food_salt_field'),
              label: 'Sůl',
              suffix: 'g',
              controller: _saltController,
              validator: (v) => _validateOptionalNonNegative(v, label: 'Sůl'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('custom_food_save_button'),
                onPressed: _isSaving ? null : () => _saveProduct(),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : Text(isEditing ? 'Uložit změny' : 'Uložit potravinu'),
              ),
            ),
            if (!isEditing) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('custom_food_save_and_log_button'),
                onPressed: _isSaving
                    ? null
                    : () => _saveProduct(logToDiaryAfterSave: true),
                icon: const Icon(Icons.restaurant, size: 18),
                label: const Text('Uložit a zapsat do deníku'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.green,
                  side: BorderSide(color: AppColors.green),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
            if (isEditing && _editingFood != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('custom_food_delete_editing_button'),
                onPressed:
                    _isSaving ? null : () => _confirmAndDelete(_editingFood!),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Smazat potravinu'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                  side: BorderSide(color: Colors.red.shade300),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUnitRow() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Jednotka',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment<String>(value: 'g', label: Text('g')),
            ButtonSegment<String>(value: 'ml', label: Text('ml')),
          ],
          selected: {_unit},
          onSelectionChanged: (selection) {
            setState(() => _unit = selection.first);
          },
        ),
      ],
    );
  }

  Widget _buildNutrientRow({
    required Key fieldKey,
    required String label,
    required String suffix,
    required TextEditingController controller,
    String hint = '0',
    bool indented = false,
    bool allowDecimal = true,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Padding(
              padding: EdgeInsets.only(left: indented ? 12 : 0),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: indented ? 13 : 14,
                  color: indented ? Colors.grey.shade700 : Colors.black87,
                  fontWeight: indented ? FontWeight.w400 : FontWeight.w500,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 135,
            child: _NutrientInputField(
              fieldKey: fieldKey,
              controller: controller,
              hint: hint,
              suffix: suffix,
              allowDecimal: allowDecimal,
              inputFormatters: allowDecimal ? _decimalFormatters : _integerFormatters,
              validator: validator,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSavedFoodsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Moje vlastní potraviny',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('custom_food_search_field'),
          controller: _searchController,
          onChanged: _loadCustomFoods,
          decoration: InputDecoration(
            hintText: 'Vyhledat vlastní potravinu...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      _loadCustomFoods();
                    },
                  )
                : null,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_isLoadingList)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_customFoods.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              _searchController.text.trim().isEmpty
                  ? 'Zatím nemáte uložené žádné vlastní potraviny.'
                  : 'Žádná vlastní potravina neodpovídá hledání.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          )
        else ...[
          Builder(
            builder: (context) {
              final isSearching = _searchController.text.trim().isNotEmpty;
              final sortedFoods = [..._customFoods]
                ..sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
              final displayedFoods = isSearching
                  ? sortedFoods
                  : sortedFoods.take(_recentFoodsLimit).toList();
              final hiddenCount = sortedFoods.length - displayedFoods.length;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: displayedFoods.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final food = displayedFoods[index];
                      return Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          title: Text(
                            food.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${_formatNumber(food.kcalPer100)} kcal / 100 ${food.unit}  •  '
                            'B: ${_formatNumber(food.proteinG)}g  '
                            'S: ${_formatNumber(food.carbsG)}g  '
                            'T: ${_formatNumber(food.fatG)}g',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          onTap: () => _openFoodDetailForDiary(food),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: Key('edit_custom_food_${food.id}'),
                                tooltip: 'Upravit',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () {
                                  setState(() {
                                    _fillForm(food);
                                  });
                                },
                              ),
                              IconButton(
                                key: Key('delete_custom_food_${food.id}'),
                                tooltip: 'Smazat',
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: Colors.red.shade700,
                                ),
                                onPressed: () => _confirmAndDelete(food),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  if (!isSearching && hiddenCount > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Zobrazeno posledních ${displayedFoods.length} z ${sortedFoods.length} potravin. Další najdete vyhledáváním.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _NutrientInputField extends StatefulWidget {
  final Key fieldKey;
  final TextEditingController controller;
  final String hint;
  final String suffix;
  final bool allowDecimal;
  final List<TextInputFormatter> inputFormatters;
  final String? Function(String?)? validator;

  const _NutrientInputField({
    required this.fieldKey,
    required this.controller,
    required this.hint,
    required this.suffix,
    this.allowDecimal = true,
    required this.inputFormatters,
    this.validator,
  });

  @override
  State<_NutrientInputField> createState() => _NutrientInputFieldState();
}

class _NutrientInputFieldState extends State<_NutrientInputField> {
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_focusNode, widget.controller]),
      builder: (context, _) {
        final showSuffix =
            _focusNode.hasFocus || widget.controller.text.isNotEmpty;
        return TextFormField(
          key: widget.fieldKey,
          focusNode: _focusNode,
          controller: widget.controller,
          textAlign: TextAlign.right,
          keyboardType: widget.allowDecimal
              ? const TextInputType.numberWithOptions(decimal: true)
              : TextInputType.number,
          inputFormatters: widget.inputFormatters,
          validator: widget.validator,
          decoration: InputDecoration(
            hintText: widget.hint,
            suffixText: showSuffix ? ' ${widget.suffix}' : null,
            isDense: true,
            errorMaxLines: 3,
            errorStyle: const TextStyle(
              fontSize: 11, 
              height: 1.15,
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            filled: true,
            fillColor: AppColors.background,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        );
      },
    );
  }
}