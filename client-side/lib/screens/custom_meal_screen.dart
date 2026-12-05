import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/user_database.dart';
import '../models/in_memory/food_search_result.dart';
import '../models/tables/custom_meal.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import 'ean_scanner_screen.dart';

class CustomMealScreen extends StatefulWidget {
  final CustomMeal? editingMeal;
  final UserDatabase? userDatabase;
  final FoodSearchService? foodSearchService;
  final bool embedded;

  /// Volitelný callback po uložení receptu.
  final ValueChanged<CustomMeal>? onMealSaved;

  const CustomMealScreen({
    super.key,
    this.editingMeal,
    this.userDatabase,
    this.foodSearchService,
    this.embedded = false,
    this.onMealSaved,
  });

  @override
  State<CustomMealScreen> createState() => _CustomMealScreenState();
}

class _CustomMealScreenState extends State<CustomMealScreen> {
  static const int _recentMealsLimit = 5;

  UserDatabase get _db => widget.userDatabase ?? UserDatabase.instance;
  FoodSearchService get _searchService =>
      widget.foodSearchService ?? FoodSearchService();

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  CustomMeal? _editingMeal;
  List<CustomMealIngredient> _ingredients = [];
  bool _isSaving = false;
  bool _isLoadingList = true;
  List<CustomMeal> _savedMeals = [];
  Map<int, List<CustomMealIngredient>> _savedMealsIngredients = {};

  @override
  void initState() {
    super.initState();
    _editingMeal = widget.editingMeal;
    if (_editingMeal != null) {
      _nameController.text = _editingMeal!.name;
      _loadEditingIngredients(_editingMeal!);
    }
    _loadSavedMeals();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadEditingIngredients(CustomMeal meal) async {
    if (meal.id == null) return;
    final items = await _db.getMealIngredients(meal.id!);
    if (!mounted) return;
    setState(() {
      _ingredients = items;
    });
  }

  Future<void> _loadSavedMeals([String query = '']) async {
    setState(() => _isLoadingList = true);
    try {
      final trimmed = query.trim().toLowerCase();
      final allMeals = await _db.getAllCustomMeals();
      final meals = trimmed.isEmpty
          ? allMeals
          : allMeals
              .where((m) => m.name.toLowerCase().contains(trimmed))
              .toList();

      final Map<int, List<CustomMealIngredient>> ingredientsMap = {};
      for (final meal in meals) {
        if (meal.id != null) {
          ingredientsMap[meal.id!] = await _db.getMealIngredients(meal.id!);
        }
      }

      if (!mounted) return;
      setState(() {
        _savedMeals = meals;
        _savedMealsIngredients = ingredientsMap;
        _isLoadingList = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingList = false);
    }
  }

  void _resetForm() {
    setState(() {
      _editingMeal = null;
      _nameController.clear();
      _ingredients = [];
    });
  }

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1).replaceAll('.', ',');
  }

  double get _totalWeightG =>
      _ingredients.fold(0.0, (sum, item) => sum + item.amountGrams);

  double get _totalKcal =>
      _ingredients.fold(0.0, (sum, item) => sum + item.kcal);

  double get _totalProteinG =>
      _ingredients.fold(0.0, (sum, item) => sum + item.proteinG);

  double get _totalCarbsG =>
      _ingredients.fold(0.0, (sum, item) => sum + item.carbsG);

  double get _totalFatG =>
      _ingredients.fold(0.0, (sum, item) => sum + item.fatG);

  Future<void> _openAddIngredientSheet() async {
    FocusScope.of(context).unfocus();
    final newIngredient = await showModalBottomSheet<CustomMealIngredient>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _IngredientPickerSheet(
        searchService: _searchService,
        mealId: _editingMeal?.id ?? 0,
      ),
    );

    if (newIngredient != null && mounted) {
      setState(() {
        _ingredients = [..._ingredients, newIngredient];
      });
    }
  }

  Future<void> _editIngredientAmount(int index) async {
  final ingredient = _ingredients[index];

  final updatedGrams = await showModalBottomSheet<double>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _EditIngredientAmountSheet(
      foodName: ingredient.foodName,
      initialGrams: ingredient.amountGrams,
    ),
  );

  if (!mounted || updatedGrams == null) return;

  final ratio = ingredient.amountGrams > 0
      ? updatedGrams / ingredient.amountGrams
      : 1.0;

  setState(() {
    _ingredients[index] = CustomMealIngredient(
      mealId: ingredient.mealId,
      foodId: ingredient.foodId,
      customFoodId: ingredient.customFoodId,
      foodName: ingredient.foodName,
      amountGrams: updatedGrams,
      kcal: ingredient.kcal * ratio,
      proteinG: ingredient.proteinG * ratio,
      carbsG: ingredient.carbsG * ratio,
      fatG: ingredient.fatG * ratio,
    );
  });
}

  void _removeIngredient(int index) {
    setState(() {
      final copy = [..._ingredients];
      copy.removeAt(index);
      _ingredients = copy;
    });
  }

  Future<void> _saveMeal() async {
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (!isFormValid) return;

    if (_ingredients.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Přidejte do receptu alespoň jednu surovinu.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final mealName = _nameController.text.trim();
      final wasEditing = _editingMeal != null;

      late final CustomMeal savedMeal;
      if (_editingMeal == null) {
        final newMeal = CustomMeal(
          name: mealName,
          totalPortions: 1,
        );
        final newId = await _db.insertCustomMeal(newMeal, _ingredients);
        savedMeal = CustomMeal(
          id: newId,
          name: mealName,
          totalPortions: 1,
        );
      } else {
        savedMeal = CustomMeal(
          id: _editingMeal!.id,
          name: mealName,
          totalPortions: _editingMeal!.totalPortions,
        );
        await _db.updateCustomMeal(savedMeal, _ingredients);
      }

      widget.onMealSaved?.call(savedMeal);
      await _loadSavedMeals(_searchController.text);

      if (!mounted) return;
      _resetForm();

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              wasEditing
                  ? 'Recept „${savedMeal.name}“ byl upraven.'
                  : 'Recept „${savedMeal.name}“ byl uložen.',
            ),
            backgroundColor: AppColors.green,
          ),
        );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _startEditingMeal(CustomMeal meal) async {
    if (meal.id == null) return;
    final ingredients = _savedMealsIngredients[meal.id!] ??
        await _db.getMealIngredients(meal.id!);
    if (!mounted) return;
    setState(() {
      _editingMeal = meal;
      _nameController.text = meal.name;
      _ingredients = [...ingredients];
    });
  }

  Future<void> _confirmAndDeleteMeal(CustomMeal meal) async {
    if (meal.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Smazat vlastní recept?'),
        content: Text(
          'Opravdu chcete trvale odstranit recept „${meal.name}“?',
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

    await _db.deleteCustomMeal(meal.id!);
    if (_editingMeal?.id == meal.id) {
      _resetForm();
    }
    await _loadSavedMeals(_searchController.text);

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Recept „${meal.name}“ byl smazán.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _editingMeal != null;
    final content = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFormCard(isEditing),
          const SizedBox(height: 24),
          _buildSavedMealsSection(),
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
              title: isEditing ? 'Upravit recept' : 'Vlastní recept',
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
              'Název receptu *',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
            const SizedBox(height: 6),
            TextFormField(
              key: const Key('custom_meal_name_field'),
              controller: _nameController,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Např. Kuřecí rizoto se zeleninou',
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Vyplňte název receptu';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Suroviny (${_ingredients.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                ),
                FilledButton.tonalIcon(
                  key: const Key('custom_meal_add_ingredient_button'),
                  onPressed: _openAddIngredientSheet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Přidat surovinu'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.foodSoftGreen,
                    foregroundColor: AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_ingredients.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Zatím jste nepřidali žádné suroviny. Klepněte na „Přidat surovinu“.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Colors.grey.shade600,
                  ),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _ingredients.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final ing = _ingredients[index];
                  return Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: Colors.grey.shade200),
                    ),
                    child: ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.only(left: 12, right: 4),
                      title: Text(
                        ing.foodName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        '${_formatNumber(ing.amountGrams)} g  •  '
                        '${_formatNumber(ing.kcal)} kcal  '
                        '(B: ${_formatNumber(ing.proteinG)}g, '
                        'S: ${_formatNumber(ing.carbsG)}g, '
                        'T: ${_formatNumber(ing.fatG)}g)',
                        style: const TextStyle(fontSize: 12),
                      ),
                      onTap: () => _editIngredientAmount(index),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Upravit množství',
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            onPressed: () => _editIngredientAmount(index),
                          ),
                          IconButton(
                            tooltip: 'Odebrat surovinu',
                            icon: Icon(
                              Icons.close,
                              size: 18,
                              color: Colors.red.shade700,
                            ),
                            onPressed: () => _removeIngredient(index),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 18),
            _buildNutritionSummaryCard(),
            const SizedBox(height: 16),
            SizedBox(
              height: 52,
              child: FilledButton(
                key: const Key('custom_meal_save_button'),
                onPressed: _isSaving ? null : _saveMeal,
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
                    : Text(isEditing ? 'Uložit změny' : 'Uložit recept'),
              ),
            ),
            if (isEditing && _editingMeal != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('custom_meal_cancel_edit_button'),
                onPressed: _isSaving ? null : _resetForm,
                icon: const Icon(Icons.close, size: 18),
                label: const Text('Zrušit úpravy'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('custom_meal_delete_editing_button'),
                onPressed:
                    _isSaving ? null : () => _confirmAndDeleteMeal(_editingMeal!),
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Smazat recept'),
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

  Widget _buildNutritionSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.foodSoftGreen,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Celkem za recept (${_formatNumber(_totalWeightG)} g)',
                  style: TextStyle(
                    color: AppColors.green,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${_formatNumber(_totalKcal)} kcal',
                style: TextStyle(
                  color: AppColors.green,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _macroChip('Bílkoviny', '${_formatNumber(_totalProteinG)} g'),
              _macroChip('Sacharidy', '${_formatNumber(_totalCarbsG)} g'),
              _macroChip('Tuky', '${_formatNumber(_totalFatG)} g'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _macroChip(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildSavedMealsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Moje vlastní recepty',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('custom_meal_search_field'),
          controller: _searchController,
          onChanged: _loadSavedMeals,
          decoration: InputDecoration(
            hintText: 'Vyhledat vlastní recept...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      _loadSavedMeals();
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
        else if (_savedMeals.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              _searchController.text.trim().isEmpty
                  ? 'Zatím nemáte uložené žádné vlastní recepty.'
                  : 'Žádný vlastní recept neodpovídá hledání.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600),
            ),
          )
        else
          Builder(
            builder: (context) {
              final isSearching = _searchController.text.trim().isNotEmpty;
              final sortedMeals = [..._savedMeals]
                ..sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
              final displayedMeals = isSearching
                  ? sortedMeals
                  : sortedMeals.take(_recentMealsLimit).toList();
              final hiddenCount = sortedMeals.length - displayedMeals.length;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: displayedMeals.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final meal = displayedMeals[index];
                      final ingredients =
                          _savedMealsIngredients[meal.id] ?? const [];
                      final mealKcal = ingredients.fold<double>(
                        0.0,
                        (sum, item) => sum + item.kcal,
                      );
                      final mealWeight = ingredients.fold<double>(
                        0.0,
                        (sum, item) => sum + item.amountGrams,
                      );

                      return Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: Colors.grey.shade200),
                        ),
                        child: ListTile(
                          title: Text(
                            meal.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${ingredients.length} surovin  •  '
                            '${_formatNumber(mealWeight)} g  •  '
                            '${_formatNumber(mealKcal)} kcal',
                            style: const TextStyle(fontSize: 12.5),
                          ),
                          onTap: () => _startEditingMeal(meal),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                key: Key('edit_custom_meal_${meal.id}'),
                                tooltip: 'Upravit',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _startEditingMeal(meal),
                              ),
                              IconButton(
                                key: Key('delete_custom_meal_${meal.id}'),
                                tooltip: 'Smazat',
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: Colors.red.shade700,
                                ),
                                onPressed: () => _confirmAndDeleteMeal(meal),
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
                      'Zobrazeno posledních ${displayedMeals.length} z ${sortedMeals.length} receptů. Další najdete vyhledáváním.',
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
    );
  }
}

class _IngredientPickerSheet extends StatefulWidget {
  final FoodSearchService searchService;
  final int mealId;

  const _IngredientPickerSheet({
    required this.searchService,
    required this.mealId,
  });

  @override
  State<_IngredientPickerSheet> createState() => _IngredientPickerSheetState();
}

class _IngredientPickerSheetState extends State<_IngredientPickerSheet> {
  final TextEditingController _queryController = TextEditingController();
  final TextEditingController _amountController =
      TextEditingController(text: '100');

  Timer? _debounce;
  bool _loading = false;
  List<FoodSearchResult> _results = [];
  FoodSearchResult? _selectedFood;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _queryController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      _search(value);
    });
  }

  Future<void> _search(String query) async {
    setState(() => _loading = true);
    try {
      final items = await widget.searchService.searchByName(
        query.trim(),
        limit: 40,
      );
      if (!mounted) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _scanEan() async {
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const EanScannerScreen()),
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;

    final matches = await widget.searchService.searchByEan(scanned.trim());
    if (!mounted) return;
    if (matches.isNotEmpty) {
      setState(() {
        _selectedFood = matches.first;
      });
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Potravina s tímto EAN kódem nebyla nalezena.'),
          ),
        );
    }
  }

  double? get _parsedAmount {
    final val = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    if (val == null || val <= 0) return null;
    return val;
  }

  void _confirmSelection() {
    final food = _selectedFood;
    final amount = _parsedAmount;
    if (food == null || amount == null) return;

    final nutrition = food.nutritionFor(amount);
    final ingredient = CustomMealIngredient(
      mealId: widget.mealId,
      foodId: food.source == FoodSource.catalog ? food.id : null,
      customFoodId: food.source == FoodSource.custom ? food.id : null,
      foodName: food.name,
      amountGrams: amount,
      kcal: nutrition['kcal']!,
      proteinG: nutrition['protein_g']!,
      carbsG: nutrition['carbs_g']!,
      fatG: nutrition['fat_g']!,
    );

    Navigator.pop(context, ingredient);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Přidat surovinu do receptu',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _queryController,
              onChanged: _onQueryChanged,
              decoration: InputDecoration(
                hintText: 'Hledat potravinu v databázi nebo vlastních...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Skenovat EAN',
                  icon: const Icon(Icons.qr_code_scanner),
                  onPressed: _scanEan,
                ),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _results.isEmpty
                      ? Center(
                          child: Text(
                            'Žádné potraviny nenalezeny.',
                            style: TextStyle(color: Colors.grey.shade600),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _results.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = _results[index];
                            final isSelected = _selectedFood?.id == item.id &&
                                _selectedFood?.source == item.source;
                            return ListTile(
                              selected: isSelected,
                              selectedTileColor: AppColors.foodSoftGreen,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              title: Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${item.kcalPer100.toStringAsFixed(0)} kcal / 100 ${item.unit}'
                                '${item.source == FoodSource.custom ? '  •  Vlastní' : ''}',
                              ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check_circle,
                                      color: AppColors.green,
                                    )
                                  : null,
                              onTap: () {
                                setState(() {
                                  _selectedFood = item;
                                });
                              },
                            );
                          },
                        ),
            ),
            if (_selectedFood != null) ...[
              const Divider(height: 16),
              ListenableBuilder(
                listenable: _amountController,
                builder: (context, _) {
                  final amount = _parsedAmount;
                  final previewKcal = amount != null
                      ? (_selectedFood!.kcalPer100 * amount / 100.0)
                          .toStringAsFixed(0)
                      : '–';
                  return Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _amountController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            TextInputFormatter.withFunction((oldValue, newValue) {
                              final text = newValue.text;
                              if (text.isEmpty ||
                                  RegExp(r'^\d*([.,]\d{0,2})?$').hasMatch(text)) {
                                return newValue;
                              }
                              return oldValue;
                            }),
                          ],
                          decoration: InputDecoration(
                            labelText:
                                'Množství (${_selectedFood!.unit}) • $previewKcal kcal',
                            suffixText: _selectedFood!.unit,
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: amount != null ? _confirmSelection : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.green,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Text('Přidat'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EditIngredientAmountSheet extends StatefulWidget {
  final String foodName;
  final double initialGrams;

  const _EditIngredientAmountSheet({
    required this.foodName,
    required this.initialGrams,
  });

  @override
  State<_EditIngredientAmountSheet> createState() =>
      _EditIngredientAmountSheetState();
}

class _EditIngredientAmountSheetState extends State<_EditIngredientAmountSheet> {
  late final TextEditingController _controller;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.initialGrams % 1 == 0
          ? widget.initialGrams.toInt().toString()
          : widget.initialGrams.toString(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (parsed == null || parsed <= 0) {
      setState(() => _errorText = 'Zadejte platnou gramáž větší než 0');
      return;
    }
    // Odstraní fokus před zavřením routy, aby nezůstala viset závislost na Overlay
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.foodName,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Množství (g)',
              errorText: _errorText,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _submit,
            child: const Text('Uložit'),
          ),
        ],
      ),
    );
  }
}