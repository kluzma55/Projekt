import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/in_memory/food_search_result.dart';
import '../models/tables/custom_food.dart';
import '../models/tables/custom_meal.dart';
import '../models/tables/diary_entry.dart';
import '../models/tables/food.dart';
import '../services/diary_entry_service.dart';
import '../services/diary_food_sync_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/diary_action_flows.dart';
import '../widgets/food_nutrition_overview_card.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_macro_pill.dart';
import '../widgets/primitives/app_search_bar.dart';
import '../widgets/primitives/app_search_states.dart';
import '../widgets/primitives/app_swipe_to_delete.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/save_entry_button.dart';
import '../widgets/saved_notification.dart';
import 'ean_scanner_screen.dart';
import 'food_detail_screen.dart';
import 'saved_custom_items_screen.dart';

class _MealIngredientDraft {
  CustomMealIngredient ingredient;
  final TextEditingController amountController;
  double kcalPerUnit;
  double proteinPerUnit;
  double carbsPerUnit;
  double sugarsPerUnit;
  double fatPerUnit;
  double saturatedFatPerUnit;
  double fibersPerUnit;
  double saltPerUnit;
  FoodSearchResult? latestSource;
  bool hasSourceChanged = false;
  bool isSourceMissing = false;

  _MealIngredientDraft({
    required this.ingredient,
    required this.amountController,
    required this.kcalPerUnit,
    required this.proteinPerUnit,
    required this.carbsPerUnit,
    required this.sugarsPerUnit,
    required this.fatPerUnit,
    required this.saturatedFatPerUnit,
    required this.fibersPerUnit,
    required this.saltPerUnit,
  });

  bool get needsWarning => hasSourceChanged || isSourceMissing;

  bool differsFromSource(FoodSearchResult source) {
    return DiaryFoodSyncService.differsPer100Snapshot(
      storedName: ingredient.foodName,
      storedUnit: ingredient.unit,
      storedKcalPer100: kcalPerUnit * 100.0,
      storedProteinPer100: proteinPerUnit * 100.0,
      storedCarbsPer100: carbsPerUnit * 100.0,
      storedSugarsPer100: sugarsPerUnit * 100.0,
      storedFatPer100: fatPerUnit * 100.0,
      storedSaturatedFatPer100: saturatedFatPerUnit * 100.0,
      storedFibersPer100: fibersPerUnit * 100.0,
      storedSaltPer100: saltPerUnit * 100.0,
      source: source,
    );
  }

  void applySource(FoodSearchResult source) {
    final sourceUnit = source.unit == 'ml' ? 'ml' : 'g';
    kcalPerUnit = source.kcalPer100 / 100.0;
    proteinPerUnit = source.proteinPer100 / 100.0;
    carbsPerUnit = source.carbsPer100 / 100.0;
    sugarsPerUnit = (source.sugarsPer100 ?? 0.0) / 100.0;
    fatPerUnit = source.fatPer100 / 100.0;
    saturatedFatPerUnit = (source.saturatedFatPer100 ?? 0.0) / 100.0;
    fibersPerUnit = (source.fibersPer100 ?? 0.0) / 100.0;
    saltPerUnit = (source.saltPer100 ?? 0.0) / 100.0;

    final amount = ingredient.amountGrams;
    ingredient = ingredient.copyWith(
      foodName: source.name,
      unit: sourceUnit,
      kcal: kcalPerUnit * amount,
      proteinG: proteinPerUnit * amount,
      carbsG: carbsPerUnit * amount,
      sugarsG: sugarsPerUnit * amount,
      fatG: fatPerUnit * amount,
      saturatedFatG: saturatedFatPerUnit * amount,
      fibersG: fibersPerUnit * amount,
      saltG: saltPerUnit * amount,
    );
    latestSource = null;
    hasSourceChanged = false;
    isSourceMissing = false;
  }

  factory _MealIngredientDraft.fromIngredient(CustomMealIngredient ing) {
    final baseAmount = ing.amountGrams > 0 ? ing.amountGrams : 1.0;
    return _MealIngredientDraft(
      ingredient: ing,
      amountController: TextEditingController(
        text: _formatEditableNumber(ing.amountGrams),
      ),
      kcalPerUnit: ing.amountGrams > 0 ? ing.kcal / baseAmount : 0.0,
      proteinPerUnit: ing.amountGrams > 0 ? ing.proteinG / baseAmount : 0.0,
      carbsPerUnit: ing.amountGrams > 0 ? ing.carbsG / baseAmount : 0.0,
      sugarsPerUnit: ing.amountGrams > 0 ? ing.sugarsG / baseAmount : 0.0,
      fatPerUnit: ing.amountGrams > 0 ? ing.fatG / baseAmount : 0.0,
      saturatedFatPerUnit:
          ing.amountGrams > 0 ? ing.saturatedFatG / baseAmount : 0.0,
      fibersPerUnit: ing.amountGrams > 0 ? ing.fibersG / baseAmount : 0.0,
      saltPerUnit: ing.amountGrams > 0 ? ing.saltG / baseAmount : 0.0,
    );
  }

  void updateAmount(double? amount) {
    final safeAmount = (amount != null && amount > 0) ? amount : 0.0;
    ingredient = ingredient.copyWith(
      amountGrams: safeAmount,
      kcal: kcalPerUnit * safeAmount,
      proteinG: proteinPerUnit * safeAmount,
      carbsG: carbsPerUnit * safeAmount,
      sugarsG: sugarsPerUnit * safeAmount,
      fatG: fatPerUnit * safeAmount,
      saturatedFatG: saturatedFatPerUnit * safeAmount,
      fibersG: fibersPerUnit * safeAmount,
      saltG: saltPerUnit * safeAmount,
    );
  }

  void dispose() {
    amountController.dispose();
  }

  static String _formatEditableNumber(double value) =>
      FoodNutritionOverviewCard.formatNumber(value, decimals: 2);
}

/// Form screen for creating or editing a custom recipe/meal (`CustomMeal`).
class CustomMealScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final CustomMeal? editingMeal;
  final UserDatabase? userDatabase;
  final FoodDatabase? foodDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final bool embedded;
  final bool openedFromSaved;
  final bool returnEntryOnSave;

  /// Optional callback invoked after saving a recipe.
  final ValueChanged<CustomMeal>? onMealSaved;

  const CustomMealScreen({
    super.key,
    this.selectedDate,
    this.editingMeal,
    this.userDatabase,
    this.foodDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.embedded = false,
    this.openedFromSaved = false,
    this.returnEntryOnSave = false,
    this.onMealSaved,
  });

  @override
  State<CustomMealScreen> createState() => _CustomMealScreenState();
}

class _CustomMealScreenState extends State<CustomMealScreen> {
  UserDatabase get _db => widget.userDatabase ?? UserDatabase.instance;
  FoodDatabase get _foodDb => widget.foodDatabase ?? FoodDatabase.instance;
  FoodSearchService get _searchService =>
      widget.foodSearchService ?? FoodSearchService();

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();

  CustomMeal? _editingMeal;
  String _unit = 'g';
  List<_MealIngredientDraft> _drafts = [];
  List<CustomMealIngredient> _initialEditingIngredients = const [];
  bool _isLoadingIngredients = false;
  bool _isSaving = false;
  String? _nameError;
  String? _ingredientsError;
  String? _errorMessage;

  static final List<TextInputFormatter> _amountFormatters = [
    DecimalNumberInputFormatter(
      maxIntegerDigits: 5,
      maxFractionDigits: 2,
      allowDecimalComma: true,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _editingMeal = widget.editingMeal;
    if (_editingMeal != null) {
      _nameController.text = _editingMeal!.name;
      _unit = _editingMeal!.unit == 'ml' ? 'ml' : 'g';
      _loadEditingIngredients(_editingMeal!);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _loadEditingIngredients(CustomMeal meal) async {
    if (meal.id == null) return;
    setState(() => _isLoadingIngredients = true);
    try {
      final items = await _db.getMealIngredients(meal.id!);
      final loadedDrafts =
          items.map(_MealIngredientDraft.fromIngredient).toList();
      await _detectIngredientChanges(loadedDrafts);
      if (!mounted) {
        for (final draft in loadedDrafts) {
          draft.dispose();
        }
        return;
      }
      final oldDrafts = _drafts;
      setState(() {
        _drafts = loadedDrafts;
        _initialEditingIngredients = items.toList();
        _isLoadingIngredients = false;
        _ingredientsError = null;
      });
      _disposeDraftsAfterFrame(oldDrafts);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingIngredients = false);
    }
  }

  Future<void> _detectIngredientChanges(
    List<_MealIngredientDraft> drafts,
  ) async {
    if (drafts.isEmpty) return;

    final customIds = drafts
        .map((d) => d.ingredient.customFoodId)
        .whereType<int>()
        .toSet();
    final catalogIds = drafts
        .where((d) => d.ingredient.customFoodId == null)
        .map((d) => d.ingredient.foodId)
        .whereType<int>()
        .where((id) => id > 0)
        .toSet();

    final customFoodsById = <int, CustomFood>{};
    final catalogFoodsById = <int, Food>{};

    await Future.wait([
      for (final id in customIds)
        () async {
          try {
            final item = await _db.getCustomFoodById(id);
            if (item != null) customFoodsById[id] = item;
          } catch (_) {}
        }(),
      for (final id in catalogIds)
        () async {
          try {
            final item = await _foodDb.getFoodById(id);
            if (item != null) catalogFoodsById[id] = item;
          } catch (_) {}
        }(),
    ]);

    for (final draft in drafts) {
      final ing = draft.ingredient;
      if (ing.customFoodId != null) {
        final custom = customFoodsById[ing.customFoodId!];
        if (custom == null) {
          draft.latestSource = null;
          draft.hasSourceChanged = false;
          draft.isSourceMissing = true;
        } else {
          final latest = custom.toFoodSearchResult();
          draft.latestSource = latest;
          draft.hasSourceChanged = draft.differsFromSource(latest);
          draft.isSourceMissing = false;
        }
      } else if (ing.foodId != null && ing.foodId! > 0) {
        final food = catalogFoodsById[ing.foodId!];
        if (food != null) {
          if (!food.isActive) {
            draft.latestSource = null;
            draft.hasSourceChanged = false;
            draft.isSourceMissing = true;
          } else {
            final latest = food.toFoodSearchResult();
            draft.latestSource = latest;
            draft.hasSourceChanged = draft.differsFromSource(latest);
            draft.isSourceMissing = false;
          }
        }
      } else {
        // CustomFood deleted with ON DELETE SET NULL on custom_food_id.
        draft.latestSource = null;
        draft.hasSourceChanged = false;
        draft.isSourceMissing = true;
      }
    }
  }

  void _disposeDraftsAfterFrame(List<_MealIngredientDraft> drafts) {
    if (drafts.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final draft in drafts) {
        draft.dispose();
      }
    });
  }

  void _resetForm() {
    final oldDrafts = _drafts;
    setState(() {
      _editingMeal = null;
      _unit = 'g';
      _nameError = null;
      _ingredientsError = null;
      _errorMessage = null;
      _nameController.clear();
      _drafts = [];
      _initialEditingIngredients = const [];
    });
    _disposeDraftsAfterFrame(oldDrafts);
  }

  String _formatNumber(double value) =>
      FoodNutritionOverviewCard.formatNumber(value, decimals: 1);

  double get _totalWeight =>
      _drafts.fold(0.0, (sum, d) => sum + d.ingredient.amountGrams);

  double get _totalKcal =>
      _drafts.fold(0.0, (sum, d) => sum + d.ingredient.kcal);

  double get _totalProteinG =>
      _drafts.fold(0.0, (sum, d) => sum + d.ingredient.proteinG);

  double get _totalCarbsG =>
      _drafts.fold(0.0, (sum, d) => sum + d.ingredient.carbsG);

  double get _totalFatG =>
      _drafts.fold(0.0, (sum, d) => sum + d.ingredient.fatG);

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
    if (!mounted || _drafts.isEmpty) return;
    await _detectIngredientChanges(_drafts);
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _openAddIngredientSheet() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final newIngredient = await showModalBottomSheet<CustomMealIngredient>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.pill)),
      ),
      builder: (_) => _IngredientPickerSheet(
        searchService: _searchService,
        mealId: _editingMeal?.id ?? 0,
      ),
    );

    if (newIngredient != null && mounted) {
      setState(() {
        _ingredientsError = null;
        _errorMessage = null;
        _drafts = [
          ..._drafts,
          _MealIngredientDraft.fromIngredient(newIngredient),
        ];
      });
    }
  }

  void _onIngredientAmountChanged(int index, String raw) {
    final parsed = CustomFood.parseNullableNumber(raw);
    setState(() {
      _errorMessage = null;
      _drafts[index].updateAmount(parsed);
    });
  }

  void _removeDraft(_MealIngredientDraft draft) {
    final idx = _drafts.indexOf(draft);
    if (idx == -1) return;
    setState(() {
      _errorMessage = null;
      final copy = [..._drafts];
      copy.removeAt(idx);
      _drafts = copy;
    });
    _disposeDraftsAfterFrame([draft]);
  }

  bool _hasMealChanges(
    CustomMeal nextMeal,
    List<CustomMealIngredient> nextIngredients,
    CustomMeal previousMeal,
  ) {
    if (nextMeal.name != previousMeal.name ||
        nextMeal.unit != previousMeal.unit ||
        nextIngredients.length != _initialEditingIngredients.length) {
      return true;
    }
    for (int i = 0; i < nextIngredients.length; i++) {
      final a = nextIngredients[i];
      final b = _initialEditingIngredients[i];
      if (a.foodId != b.foodId ||
          a.customFoodId != b.customFoodId ||
          a.foodName != b.foodName ||
          a.unit != b.unit ||
          (a.amountGrams - b.amountGrams).abs() > 1e-6 ||
          (a.kcal - b.kcal).abs() > 1e-6) {
        return true;
      }
    }
    return false;
  }

  Future<void> _saveMeal({bool logToDiaryAfterSave = false}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final mealName = _nameController.text.trim();
    final nameErr = mealName.isEmpty ? 'Vyplňte název receptu' : null;
    final ingErr = _drafts.length < 2
        ? 'Recept musí obsahovat alespoň 2 potraviny'
        : null;

    bool hasInvalidAmounts = false;
    for (final draft in _drafts) {
      final parsed = CustomFood.parseNullableNumber(draft.amountController.text);
      if (parsed == null || parsed <= 0 || !parsed.isFinite) {
        hasInvalidAmounts = true;
        break;
      }
    }

    setState(() {
      _nameError = nameErr;
      _ingredientsError = ingErr;
      _errorMessage = hasInvalidAmounts
          ? 'Zadejte množství větší než 0 u všech surovin.'
          : null;
    });
    if (nameErr != null || ingErr != null || hasInvalidAmounts) return;

    setState(() => _isSaving = true);
    try {
      final mealName = _nameController.text.trim();
      final existing = _editingMeal;
      final wasEditing = existing != null;
      final ingredients = _drafts.map((d) => d.ingredient).toList();

      final draftMeal = CustomMeal.fromIngredients(
        id: existing?.id,
        name: mealName,
        totalPortions: existing?.totalPortions ?? 1,
        unit: _unit,
        ingredients: ingredients,
      );

      if (wasEditing && !_hasMealChanges(draftMeal, ingredients, existing)) {
        if (logToDiaryAfterSave && existing.id != null) {
          await _openMealDetailForDiary(existing);
          return;
        }
        if (widget.openedFromSaved && Navigator.canPop(context)) {
          Navigator.pop(context);
        }
        return;
      }

      late final CustomMeal savedMeal;
      if (!wasEditing) {
        final newId = await _db.insertCustomMeal(draftMeal, ingredients);
        savedMeal = draftMeal.copyWith(id: newId);
      } else {
        await _db.updateCustomMeal(draftMeal, ingredients);
        savedMeal = draftMeal;
      }

      widget.onMealSaved?.call(savedMeal);
      if (!mounted) return;

      final message = wasEditing
          ? 'Recept „${savedMeal.name}“ byl upraven.'
          : 'Recept „${savedMeal.name}“ byl uložen.';

      if (wasEditing && widget.openedFromSaved && Navigator.canPop(context)) {
        Navigator.pop(context, message);
        return;
      }

      if (!wasEditing) {
        _resetForm();
      } else {
        setState(() {
          _editingMeal = savedMeal;
          _initialEditingIngredients = ingredients.toList();
        });
      }

      if (logToDiaryAfterSave && savedMeal.id != null) {
        await _openMealDetailForDiary(savedMeal);
        return;
      }

      showSavedNotification(context, message);
    } catch (_) {
      if (!mounted) return;
      showErrorNotification(context, 'Recept se nepodařilo uložit.');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _openMealDetailForDiary(CustomMeal meal) async {
    if (meal.id == null) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final savedEntry = await Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodDetailScreen(
          food: meal.toFoodSearchResult(),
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
            style: TextButton.styleFrom(foregroundColor: AppColors.deleteRed),
            child: const Text('Smazat'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _db.deleteCustomMeal(meal.id!);
    if (!mounted) return;

    final message = 'Recept „${meal.name}“ byl smazán.';
    if (widget.openedFromSaved && Navigator.canPop(context)) {
      Navigator.pop(context, message);
      return;
    }

    _resetForm();
    showSavedNotification(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _editingMeal != null;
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
        title: isEditing ? 'Upravit recept' : 'Vlastní recept',
        showDates: false,
        onBack: () {
          if (!_isSaving) Navigator.maybePop(context);
        },
        trailing: AppHeaderActionPill(
          key: const Key('custom_meal_saved_button'),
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
    final errorColor = Theme.of(context).colorScheme.error;
    final hasIngredientsError = _ingredientsError != null;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Název', style: AppTextStyles.fieldLabel),
          const SizedBox(height: 4),
          AppTextField(
            fieldKey: const Key('custom_meal_name_field'),
            controller: _nameController,
            enabled: !_isSaving,
            textCapitalization: TextCapitalization.sentences,
            hintText: 'Např. Kuřecí rizoto se zeleninou',
            errorText: _nameError,
            constraints: const BoxConstraints(minHeight: 46),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            onChanged: (_) {
              if (_nameError != null) {
                setState(() => _nameError = null);
              }
            },
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                const Expanded(
                  child: Text(
                    'Výsledná jednotka',
                    style: AppTextStyles.fieldLabel,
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
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Potraviny (${_drafts.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.darkGreen,
                  ),
                ),
              ),
              Material(
                color: AppColors.lightGreen,
                borderRadius: BorderRadius.circular(AppRadii.pill),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('custom_meal_add_ingredient_button'),
                  onTap: _isSaving ? null : _openAddIngredientSheet,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 17, color: AppColors.green),
                        SizedBox(width: 4),
                        Text(
                          'Přidat',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.green,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.smallGap),
          if (_isLoadingIngredients)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.green),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_drafts.isEmpty)
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    borderColor:
                        hasIngredientsError ? errorColor : AppColors.border,
                    child: Text(
                      'Zatím jste nepřidali žádné potraviny.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMuted,
                    ),
                  )
                else if (hasIngredientsError)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: errorColor, width: 1.0),
                    ),
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _drafts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 5),
                      itemBuilder: (context, index) => _buildIngredientRow(index),
                    ),
                  )
                else
                  ListView.separated(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _drafts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 5),
                    itemBuilder: (context, index) => _buildIngredientRow(index),
                  ),
                if (hasIngredientsError) ...[
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.only(left: 14),
                    child: Text(
                      _ingredientsError!,
                      style: TextStyle(color: errorColor, fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _showIngredientChangedDialog(int index) async {
    final draft = _drafts[index];
    final ing = draft.ingredient;
    final latest = draft.latestSource;
    final isMissing = draft.isSourceMissing || latest == null;

    final shouldUpdate = await showFoodSourceChangedDialog(
      context,
      storedName: ing.foodName,
      storedUnit: ing.unit,
      storedKcalPer100: draft.kcalPerUnit * 100.0,
      currentName: latest?.name,
      currentUnit: latest?.unit,
      currentKcalPer100: latest?.kcalPer100,
      isMissing: isMissing,
      addedInLabel: 'do receptu',
      storedInLabel: 'V receptu',
    );

    if (shouldUpdate == true && mounted && index < _drafts.length && latest != null) {
      setState(() {
        _errorMessage = null;
        _drafts[index].applySource(latest);
      });
    }
  }

  Future<void> _showDraftNutritionDialog(_MealIngredientDraft draft) {
    FocusManager.instance.primaryFocus?.unfocus();
    final ing = draft.ingredient;
    return showFoodPer100NutritionDialog(
      context,
      name: ing.foodName,
      unit: ing.unit,
      kcalPer100: draft.kcalPerUnit * 100.0,
      proteinPer100: draft.proteinPerUnit * 100.0,
      carbsPer100: draft.carbsPerUnit * 100.0,
      sugarsPer100: draft.sugarsPerUnit * 100.0,
      fatPer100: draft.fatPerUnit * 100.0,
      saturatedFatPer100: draft.saturatedFatPerUnit * 100.0,
      fibersPer100: draft.fibersPerUnit * 100.0,
      saltPer100: draft.saltPerUnit * 100.0,
    );
  }

  Widget _buildIngredientRow(int index) {
    final draft = _drafts[index];
    final ing = draft.ingredient;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AppSwipeToDelete(
        dismissKey: ObjectKey(draft),
        backgroundColor: AppColors.cardBg,
        onDismissed: () => _removeDraft(draft),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    key: Key('ingredient_detail_tap_$index'),
                    borderRadius: BorderRadius.circular(8),
                    onTap: _isSaving
                        ? null
                        : () => _showDraftNutritionDialog(draft),
                    child: LayoutBuilder(
                      builder: (context, constraints) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              ing.foodName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.darkGreen,
                              ),
                            ),
                          ),
                          if (draft.needsWarning) ...[
                            const SizedBox(width: 2),
                            InkWell(
                              key: Key('ingredient_changed_warning_$index'),
                              onTap: _isSaving
                                  ? null
                                  : () => _showIngredientChangedDialog(index),
                              customBorder: const CircleBorder(),
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: 2),
                                child: Icon(
                                  Icons.error_outline,
                                  size: 15,
                                  color: Theme.of(context).colorScheme.error,
                                  semanticLabel: 'Potravina byla upravena',
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 4,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                '${_formatNumber(ing.kcal)} kcal',
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.green,
                                ),
                              ),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: AppMacroPill.protein(
                                value: '${_formatNumber(ing.proteinG)} g',
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 1.5,
                                ),
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: AppMacroPill.carbs(
                                value: '${_formatNumber(ing.carbsG)} g',
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 1.5,
                                ),
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: AppMacroPill.fat(
                                value: '${_formatNumber(ing.fatG)} g',
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5.5,
                                  vertical: 1.5,
                                ),
                                fontSize: 10.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.smallGap),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 78, maxWidth: 94),
                child: AppTextField(
                  fieldKey: Key('ingredient_amount_$index'),
                  controller: draft.amountController,
                  enabled: !_isSaving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: false,
                  ),
                  inputFormatters: _amountFormatters,
                  textAlign: TextAlign.right,
                  hintText: '0',
                  suffixText: ing.unit,
                  unitMinWidth: 20,
                  numericUnitStyle: true,
                  borderRadius: AppRadii.pill,
                  constraints: const BoxConstraints(minHeight: 30),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  onChanged: (value) =>
                      _onIngredientAmountChanged(index, value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryBanner() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            12,
            AppSpacing.pageHorizontal,
            12,
          ),
          decoration: const BoxDecoration(
            color: AppColors.lightGreen,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadii.card),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      'Celkem na recept (${_formatNumber(_totalWeight)} $_unit)',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  Flexible(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          '${_formatNumber(_totalKcal)} kcal',
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppMacroPill.protein(
                        label: 'Bílkoviny',
                        value: '${_formatNumber(_totalProteinG)} g',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppMacroPill.carbs(
                        label: 'Sacharidy',
                        value: '${_formatNumber(_totalCarbsG)} g',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppMacroPill.fat(
                        label: 'Tuky',
                        value: '${_formatNumber(_totalFatG)} g',
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.border),
      ],
    );
  }

  Widget _buildFooter(bool isEditing) {
    final summary = _buildSummaryBanner();

    if (isEditing && _editingMeal != null) {
      return AppActionFooter(
        topSummary: summary,
        secondaryButtonKey: const Key('custom_meal_delete_editing_button'),
        secondaryLabel: 'Smazat recept',
        secondaryDestructive: true,
        onSecondaryPressed: () => _confirmAndDeleteMeal(_editingMeal!),
        primaryButtonKey: const Key('custom_meal_save_button'),
        primaryLabel: 'Uložit změny',
        onPrimaryPressed: () => _saveMeal(),
        loading: _isSaving,
        errorMessage: _errorMessage,
      );
    }

    return AppActionFooter(
      topSummary: summary,
      secondaryButtonKey: const Key('custom_meal_save_and_log_button'),
      secondaryLabel: 'Uložit a zapsat do deníku',
      onSecondaryPressed: () => _saveMeal(logToDiaryAfterSave: true),
      primaryButtonKey: const Key('custom_meal_save_button'),
      primaryLabel: 'Uložit recept',
      onPrimaryPressed: () => _saveMeal(),
      loading: _isSaving,
      errorMessage: _errorMessage,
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
    if (_selectedFood != null) {
      setState(() => _selectedFood = null);
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 150), () {
      _search(value);
    });
  }

  void _deselectFood() {
    FocusScope.of(context).unfocus();
    if (_selectedFood == null) return;
    setState(() {
      _selectedFood = null;
    });
  }

  String _formatPickerKcal(double kcal) =>
      FoodNutritionOverviewCard.formatNumber(kcal, decimals: 1);

  Widget _buildPickerFoodRow(
    FoodSearchResult food, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          key: selected ? const Key('picker_selected_food_card') : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            color: selected ? AppColors.lightGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.green : Colors.transparent,
              width: 1.2,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      food.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${_formatPickerKcal(food.kcalPer100)} kcal',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.green,
                          ),
                        ),
                        Text(
                          ' / 100 ${food.unit}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppColors.muted,
                          ),
                        ),
                        if (food.source == FoodSource.custom)
                          const Text(
                            '  •  Vlastní',
                            style: TextStyle(
                              fontSize: 14,
                              color: AppColors.muted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (selected)
                const SizedBox(
                  width: 36,
                  height: 36,
                  child: Icon(
                    Icons.check_circle,
                    color: AppColors.green,
                    size: 24,
                  ),
                )
              else
                const AppSearchResultChevron(),
            ],
          ),
        ),
      ),
    );
  }

  void _showSelectedFoodNutritionDialog() {
    final food = _selectedFood;
    if (food == null) return;
    FocusScope.of(context).unfocus();
    showFoodPer100NutritionDialog(
      context,
      name: food.name,
      unit: food.unit,
      kcalPer100: food.kcalPer100,
      proteinPer100: food.proteinPer100,
      carbsPer100: food.carbsPer100,
      sugarsPer100: food.sugarsPer100,
      fatPer100: food.fatPer100,
      saturatedFatPer100: food.saturatedFatPer100,
      fibersPer100: food.fibersPer100,
      saltPer100: food.saltPer100,
    );
  }

  Widget _buildSelectedFoodArea(double viewInsetsBottom) {
    final card = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pageHorizontal - 12,
      ),
      child: _buildPickerFoodRow(
        _selectedFood!,
        selected: true,
        onTap: _showSelectedFoodNutritionDialog,
      ),
    );

    if (viewInsetsBottom > 0) {
      return Flexible(
        fit: FlexFit.loose,
        child: ClipRect(
          child: GestureDetector(
            key: const Key('picker_empty_tap_area'),
            behavior: HitTestBehavior.opaque,
            onTap: _deselectFood,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  card,
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Expanded(
      child: ClipRect(
        child: GestureDetector(
          key: const Key('picker_empty_tap_area'),
          behavior: HitTestBehavior.opaque,
          onTap: _deselectFood,
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              child: card,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _search(String query) async {
    setState(() => _loading = true);
    try {
      final items = await widget.searchService.searchIngredients(
        query.trim(),
        limit: 40,
      );
      if (!mounted) return;
      setState(() {
        _results =
            items.where((item) => item.source != FoodSource.meal).toList();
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
      MaterialPageRoute(
        builder: (_) => const EanScannerScreen(returnEanOnly: true),
      ),
    );
    if (scanned == null || scanned.trim().isEmpty || !mounted) return;

    final matches = await widget.searchService.searchByEan(scanned.trim());
    final foodMatches =
        matches.where((item) => item.source != FoodSource.meal).toList();
    if (!mounted) return;
    if (foodMatches.isNotEmpty) {
      setState(() {
        _selectedFood = foodMatches.first;
      });
    } else {
      showErrorNotification(
        context,
        'Potravina s tímto EAN kódem nebyla nalezena.',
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
      unit: food.unit == 'ml' ? 'ml' : 'g',
      kcal: nutrition['kcal']!,
      proteinG: nutrition['protein_g']!,
      carbsG: nutrition['carbs_g']!,
      sugarsG: nutrition['sugars_g'] ?? 0.0,
      fatG: nutrition['fat_g']!,
      saturatedFatG: nutrition['saturated_fat_g'] ?? 0.0,
      fibersG: nutrition['fibers_g'] ?? 0.0,
      saltG: nutrition['salt_g'] ?? 0.0,
    );

    Navigator.pop(context, ingredient);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final viewInsetsBottom = media.viewInsets.bottom;
    final availableHeight = media.size.height - viewInsetsBottom;
    final maxSheetHeight = viewInsetsBottom > 0
        ? (availableHeight * 0.90).clamp(220.0, 480.0)
        : (availableHeight * 0.68).clamp(220.0, 480.0);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _selectedFood != null
                  ? _deselectFood
                  : () => FocusScope.of(context).unfocus(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.pageHorizontal,
                  10,
                  AppSpacing.pageHorizontal,
                  10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Přidat potravinu do receptu',
                      style: AppTextStyles.sectionTitle,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pageHorizontal,
              ),
              child: AppSearchBar(
                controller: _queryController,
                hintText: 'Vyhledat jídlo...',
                onTap: () {
                  if (_selectedFood != null) {
                    setState(() => _selectedFood = null);
                  }
                },
                onChanged: _onQueryChanged,
                onClear: () {
                  _queryController.clear();
                  if (_selectedFood != null) {
                    setState(() => _selectedFood = null);
                  }
                  _search('');
                },
                trailing: AppEanScanButton(
                  onTap: _scanEan,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.smallGap),
            if (!_loading && _selectedFood != null)
              _buildSelectedFoodArea(viewInsetsBottom)
            else
              Expanded(
                child: ClipRect(
                  child: _loading
                      ? const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.green,
                          ),
                        )
                      : _results.isEmpty
                          ? GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => FocusScope.of(context).unfocus(),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: AppSpacing.pageHorizontal,
                                ),
                                child: AppSearchStatusView(
                                  icon: Icons.search_off,
                                  title: 'Žádné potraviny nenalezeny.',
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: EdgeInsets.fromLTRB(
                                AppSpacing.pageHorizontal - 12,
                                0,
                                AppSpacing.pageHorizontal - 12,
                                media.padding.bottom + 14,
                              ),
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: _results.length,
                              separatorBuilder: (_, _) => const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 12),
                                child: Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: AppColors.border,
                                ),
                              ),
                              itemBuilder: (context, index) {
                                final item = _results[index];
                                return _buildPickerFoodRow(
                                  item,
                                  selected: false,
                                  onTap: () {
                                    FocusScope.of(context).unfocus();
                                    setState(() {
                                      _selectedFood = item;
                                    });
                                  },
                                );
                              },
                            ),
                ),
              ),
            if (_selectedFood != null)
              Container(
                key: const Key('picker_amount_panel'),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  border: const Border(
                    top: BorderSide(color: AppColors.border, width: 1.5),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.darkGreen.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, -3),
                    ),
                  ],
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.pageHorizontal,
                      12,
                      AppSpacing.pageHorizontal,
                      14,
                    ),
                    child: ListenableBuilder(
                      listenable: _amountController,
                      builder: (context, _) {
                        final amount = _parsedAmount;
                        final previewKcal = amount != null
                            ? (_selectedFood!.kcalPer100 * amount / 100.0)
                                .toStringAsFixed(0)
                            : '–';
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'Množství (${_selectedFood!.unit}) • ',
                                        style: AppTextStyles.caption,
                                      ),
                                      Flexible(
                                        child: Text(
                                          '$previewKcal kcal',
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTextStyles.caption.copyWith(
                                            color: AppColors.green,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  AppTextField(
                                    controller: _amountController,
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                    inputFormatters: [
                                      DecimalNumberInputFormatter(
                                        maxIntegerDigits: 5,
                                        maxFractionDigits: 2,
                                        allowDecimalComma: true,
                                      ),
                                    ],
                                    hintText: '100',
                                    suffixText: _selectedFood!.unit,
                                    numericUnitStyle: true,
                                    constraints:
                                        const BoxConstraints(minHeight: 42),
                                    contentPadding: const EdgeInsets.fromLTRB(
                                      14,
                                      8,
                                      4,
                                      8,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.itemGap),
                            SizedBox(
                              height: 42,
                              child: ElevatedButton(
                                onPressed:
                                    amount != null ? _confirmSelection : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.green,
                                  foregroundColor: AppColors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius:
                                        BorderRadius.circular(AppRadii.button),
                                  ),
                                ),
                                child: const Text('Přidat'),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
