import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/tables/diary_entry.dart';
import '../models/in_memory/food_search_result.dart';

/// Error states when validating a diary entry.
enum DiaryEntryError {
  /// No food was selected.
  noFoodSelected,

  /// Selected catalog food is inactive (soft-deleted) and cannot be logged.
  foodInactive,

  /// Amount is below the minimum allowed value (1).
  invalidAmount,

  /// Amount exceeds the maximum allowed value (20000).
  amountTooLarge,

  /// Amount is not a valid whole number (contains invalid characters).
  invalidAmountFormat,

  /// Date is not in YYYY-MM-DD format.
  invalidDate,

  /// Meal type is not in the allowed list.
  invalidMealType,
}

/// Validation result and optionally constructed diary entry.
class DiaryEntryValidationResult {
  final DiaryEntry? entry;
  final List<DiaryEntryError> errors;

  const DiaryEntryValidationResult({this.entry, required this.errors});

  bool get isValid => errors.isEmpty;
}

/// Service for creating and saving entries in the calorie diary.
///
/// Connects [FoodSearchResult] (selected item from the list) with the form
/// (amount, meal type, date) and performs:
/// 1. Input validation
/// 2. Recalculation of nutritional values by amount
/// 3. Saving the entry to app.db (DiaryEntry table)
class DiaryEntryService {
  static const double minAmount = 1.0;
  static const double maxAmount = 20000.0;

  final UserDatabase _userDb;
  final FoodDatabase _foodDb;

  DiaryEntryService({
    UserDatabase? userDatabase,
    FoodDatabase? foodDatabase,
  })  : _userDb = userDatabase ?? UserDatabase.instance,
        _foodDb = foodDatabase ?? FoodDatabase.instance;

  /// Exposes the configured [UserDatabase] for read-only lookups on screens.
  UserDatabase get userDatabase => _userDb;

  // ---------------------------------------------------------------------------
  // Validation
  // ---------------------------------------------------------------------------

  /// Validates inputs and builds [DiaryEntry] without saving to DB.
  DiaryEntryValidationResult validate({
    required FoodSearchResult? selectedFood,
    required String amountText,
    required String mealType,
    required String date,
    bool isFluidIntake = false,
  }) {
    final errors = <DiaryEntryError>[];

    // 1. A food must be selected and active
    if (selectedFood == null) {
      errors.add(DiaryEntryError.noFoodSelected);
    } else if (!selectedFood.isActive) {
      errors.add(DiaryEntryError.foodInactive);
    }

    // 2. Amount validation (whole integers >= 1)
    final parsedAmount = _parseAmount(amountText);
    if (parsedAmount == null) {
      errors.add(DiaryEntryError.invalidAmountFormat);
    } else if (parsedAmount < minAmount) {
      errors.add(DiaryEntryError.invalidAmount);
    } else if (parsedAmount > maxAmount) {
      errors.add(DiaryEntryError.amountTooLarge);
    }

    // 3. Date validation
    if (!_isValidDate(date)) {
      errors.add(DiaryEntryError.invalidDate);
    }

    // 4. Meal type validation
    if (!DiaryEntry.allowedMealTypes.contains(mealType)) {
      errors.add(DiaryEntryError.invalidMealType);
    }

    if (errors.isNotEmpty || selectedFood == null || parsedAmount == null) {
      return DiaryEntryValidationResult(errors: errors);
    }

    final isLiquid = selectedFood.unit.trim().toLowerCase() == 'ml';
    final entry = _buildEntry(
      food: selectedFood,
      amount: parsedAmount,
      mealType: mealType,
      date: date,
      isFluidIntake: isLiquid && isFluidIntake,
    );

    return DiaryEntryValidationResult(entry: entry, errors: const []);
  }

  // ---------------------------------------------------------------------------
  // Saving the entry
  // ---------------------------------------------------------------------------

  /// Validates inputs, recalculates nutritional values, and saves the entry to DB.
  Future<DiaryEntryValidationResult> saveEntry({
    required FoodSearchResult? selectedFood,
    required String amountText,
    required String mealType,
    required String date,
    bool isFluidIntake = false,
  }) async {
    final validation = validate(
      selectedFood: selectedFood,
      amountText: amountText,
      mealType: mealType,
      date: date,
      isFluidIntake: isFluidIntake,
    );

    if (!validation.isValid || validation.entry == null) {
      return validation;
    }

    if (selectedFood != null && selectedFood.source == FoodSource.catalog) {
      final dbFood = await _foodDb.getFoodById(selectedFood.id);
      if (dbFood != null && !dbFood.isActive) {
        return const DiaryEntryValidationResult(
          errors: [DiaryEntryError.foodInactive],
        );
      }
    }

    final id = await _userDb.insertDiaryEntry(
      validation.entry!,
      markFoodUsed: false,
    );
    if (selectedFood != null &&
        selectedFood.source == FoodSource.catalog &&
        selectedFood.id > 0) {
      // Best-effort: failure on food.db must not fail an already-saved diary entry.
      try {
        await _foodDb.markFoodAsUsed(selectedFood.id, isUsed: true);
      } catch (_) {}
    }
    final savedEntry = validation.entry!.copyWith(id: id);

    return DiaryEntryValidationResult(entry: savedEntry, errors: const []);
  }

  /// Validates inputs, recalculates nutritional values, and updates an
  /// existing [existingEntry] in app.db without creating a new row.
  Future<DiaryEntryValidationResult> updateEntry({
    required DiaryEntry existingEntry,
    required FoodSearchResult selectedFood,
    required String amountText,
    required String mealType,
    bool isFluidIntake = false,
  }) async {
    final activeFood = selectedFood.isActive
        ? selectedFood
        : FoodSearchResult(
            id: selectedFood.id,
            name: selectedFood.name,
            source: selectedFood.source,
            kcalPer100: selectedFood.kcalPer100,
            proteinPer100: selectedFood.proteinPer100,
            carbsPer100: selectedFood.carbsPer100,
            fatPer100: selectedFood.fatPer100,
            sugarsPer100: selectedFood.sugarsPer100,
            saturatedFatPer100: selectedFood.saturatedFatPer100,
            fibersPer100: selectedFood.fibersPer100,
            saltPer100: selectedFood.saltPer100,
            unit: selectedFood.unit,
            ean: selectedFood.ean,
            isActive: true,
          );

    final validation = validate(
      selectedFood: activeFood,
      amountText: amountText,
      mealType: mealType,
      date: existingEntry.date,
      isFluidIntake: isFluidIntake,
    );

    if (!validation.isValid || validation.entry == null) {
      return validation;
    }

    final updatedEntry = validation.entry!.copyWith(
      id: existingEntry.id,
      foodId: existingEntry.foodId,
      customFoodId: existingEntry.customFoodId,
      mealId: existingEntry.mealId,
      foodName: existingEntry.foodName,
      unit: existingEntry.unit,
      date: existingEntry.date,
    );

    await _userDb.updateDiaryEntry(updatedEntry);
    return DiaryEntryValidationResult(entry: updatedEntry, errors: const []);
  }

  // ---------------------------------------------------------------------------
  // Recalculation of nutritional values (for UI preview)
  // ---------------------------------------------------------------------------

  /// Recalculates nutritional values for the given amount and selected food.
  ///
  /// Returns null if [selectedFood] is null or [amount] ≤ 0.
  Map<String, double>? recalculate({
    required FoodSearchResult? selectedFood,
    required double amount,
  }) {
    if (selectedFood == null || amount <= 0) return null;
    return selectedFood.nutritionFor(amount);
  }

  // ---------------------------------------------------------------------------
  // Internal helper methods
  // ---------------------------------------------------------------------------

  DiaryEntry _buildEntry({
    required FoodSearchResult food,
    required double amount,
    required String mealType,
    required String date,
    required bool isFluidIntake,
  }) {
    final nutrition = food.nutritionFor(amount);

    return DiaryEntry(
      foodId: food.source == FoodSource.catalog ? food.id : 0,
      customFoodId: food.source == FoodSource.custom ? food.id : null,
      mealId: food.source == FoodSource.meal ? food.id : null,
      foodName: food.name,
      amount: amount,
      unit: food.unit.trim().isNotEmpty ? food.unit.trim() : 'g',
      kcal: nutrition['kcal']!,
      proteinG: nutrition['protein_g']!,
      carbsG: nutrition['carbs_g']!,
      sugarsG: nutrition['sugars_g'] ?? 0.0,
      fatG: nutrition['fat_g']!,
      saturatedFatG: nutrition['saturated_fat_g'] ?? 0.0,
      fibersG: nutrition['fibers_g'] ?? 0.0,
      saltG: nutrition['salt_g'] ?? 0.0,
      isFluidIntake: isFluidIntake,
      mealType: mealType,
      date: date,
    );
  }

  /// Attempts to parse text input into a whole integer.
  /// Returns null on invalid or non-integer format.
  double? _parseAmount(String text) {
    return int.tryParse(text.trim())?.toDouble();
  }

  /// Verifies that [date] is in YYYY-MM-DD format and is a valid calendar date.
  bool _isValidDate(String date) {
    final regex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
    if (!regex.hasMatch(date)) return false;
    final parts = date.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    if (year < 1 || month < 1 || month > 12 || day < 1) return false;
    final parsed = DateTime(year, month, day);
    return parsed.year == year && parsed.month == month && parsed.day == day;
  }
}
