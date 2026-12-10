import '../../models/in_memory/food_search_result.dart';

/// Saved user recipe/meal stored in `app.db` (`CustomMeal` table).
///
/// Stores aggregated per-100 nutrition (scaled from ingredients by total weight)
/// alongside [unit] (`g` or `ml`) so recipes behave identically to regular
/// foods in search results and diary logging.
class CustomMeal {
  final int? id;
  final String name;
  final int totalPortions;
  final String unit; // 'g' or 'ml'
  final double totalWeight;
  final double kcalPer100;
  final double proteinG;
  final double carbsG;
  final double sugarsG;
  final double fatG;
  final double saturatedFatG;
  final double fibersG;
  final double saltG;

  const CustomMeal({
    this.id,
    required this.name,
    this.totalPortions = 1,
    this.unit = 'g',
    this.totalWeight = 0.0,
    this.kcalPer100 = 0.0,
    this.proteinG = 0.0,
    this.carbsG = 0.0,
    this.sugarsG = 0.0,
    this.fatG = 0.0,
    this.saturatedFatG = 0.0,
    this.fibersG = 0.0,
    this.saltG = 0.0,
  });

  /// Builds a [CustomMeal] with per-100 values computed from [ingredients].
  factory CustomMeal.fromIngredients({
    int? id,
    required String name,
    int totalPortions = 1,
    String unit = 'g',
    required List<CustomMealIngredient> ingredients,
  }) {
    final normalizedUnit = unit == 'ml' ? 'ml' : 'g';
    double weight = 0.0;
    double kcal = 0.0;
    double protein = 0.0;
    double carbs = 0.0;
    double sugars = 0.0;
    double fat = 0.0;
    double satFat = 0.0;
    double fibers = 0.0;
    double salt = 0.0;

    for (final ing in ingredients) {
      weight += ing.amountGrams;
      kcal += ing.kcal;
      protein += ing.proteinG;
      carbs += ing.carbsG;
      sugars += ing.sugarsG;
      fat += ing.fatG;
      satFat += ing.saturatedFatG;
      fibers += ing.fibersG;
      salt += ing.saltG;
    }

    final factor = weight > 0 ? 100.0 / weight : 0.0;

    return CustomMeal(
      id: id,
      name: name,
      totalPortions: totalPortions,
      unit: normalizedUnit,
      totalWeight: weight,
      kcalPer100: kcal * factor,
      proteinG: protein * factor,
      carbsG: carbs * factor,
      sugarsG: sugars * factor,
      fatG: fat * factor,
      saturatedFatG: satFat * factor,
      fibersG: fibers * factor,
      saltG: salt * factor,
    );
  }

  /// Converts this recipe to a [FoodSearchResult] for search and diary logging.
  FoodSearchResult toFoodSearchResult() {
    return FoodSearchResult(
      id: id ?? 0,
      name: name,
      source: FoodSource.meal,
      kcalPer100: kcalPer100,
      proteinPer100: proteinG,
      carbsPer100: carbsG,
      fatPer100: fatG,
      sugarsPer100: sugarsG,
      saturatedFatPer100: saturatedFatG,
      fibersPer100: fibersG,
      saltPer100: saltG,
      unit: unit,
    );
  }

  CustomMeal copyWith({
    int? id,
    String? name,
    int? totalPortions,
    String? unit,
    double? totalWeight,
    double? kcalPer100,
    double? proteinG,
    double? carbsG,
    double? sugarsG,
    double? fatG,
    double? saturatedFatG,
    double? fibersG,
    double? saltG,
  }) {
    return CustomMeal(
      id: id ?? this.id,
      name: name ?? this.name,
      totalPortions: totalPortions ?? this.totalPortions,
      unit: unit ?? this.unit,
      totalWeight: totalWeight ?? this.totalWeight,
      kcalPer100: kcalPer100 ?? this.kcalPer100,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      sugarsG: sugarsG ?? this.sugarsG,
      fatG: fatG ?? this.fatG,
      saturatedFatG: saturatedFatG ?? this.saturatedFatG,
      fibersG: fibersG ?? this.fibersG,
      saltG: saltG ?? this.saltG,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'total_portions': totalPortions,
      'unit': unit,
      'total_weight': totalWeight,
      'kcal_per_100': kcalPer100,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'sugars_g': sugarsG,
      'fat_g': fatG,
      'saturated_fat_g': saturatedFatG,
      'fibers_g': fibersG,
      'salt_g': saltG,
    };
  }

  factory CustomMeal.fromMap(Map<String, dynamic> map) {
    final rawUnit = (map['unit'] as String?)?.trim().toLowerCase();
    return CustomMeal(
      id: map['id'] as int?,
      name: map['name'] as String,
      totalPortions: (map['total_portions'] as int?) ?? 1,
      unit: rawUnit == 'ml' ? 'ml' : 'g',
      totalWeight: (map['total_weight'] as num? ?? 0).toDouble(),
      kcalPer100: (map['kcal_per_100'] as num? ?? 0).toDouble(),
      proteinG: (map['protein_g'] as num? ?? 0).toDouble(),
      carbsG: (map['carbs_g'] as num? ?? 0).toDouble(),
      sugarsG: (map['sugars_g'] as num? ?? 0).toDouble(),
      fatG: (map['fat_g'] as num? ?? 0).toDouble(),
      saturatedFatG: (map['saturated_fat_g'] as num? ?? 0).toDouble(),
      fibersG: (map['fibers_g'] as num? ?? 0).toDouble(),
      saltG: (map['salt_g'] as num? ?? 0).toDouble(),
    );
  }
}

/// Single ingredient row belonging to a [CustomMeal].
///
/// Keeps references to the source food ([foodId] or [customFoodId]), its own
/// measurement [unit] (`g` or `ml`), and the scaled nutrition for [amountGrams].
class CustomMealIngredient {
  final int? id;
  final int mealId;
  final int? foodId; // Reference to food.db (catalog food)
  final int? customFoodId; // Reference to app.db -> CustomFood
  final String foodName;
  final double amountGrams; // Quantity in the ingredient's own unit (g or ml)
  final String unit; // 'g' or 'ml'
  final double kcal;
  final double proteinG;
  final double carbsG;
  final double sugarsG;
  final double fatG;
  final double saturatedFatG;
  final double fibersG;
  final double saltG;

  const CustomMealIngredient({
    this.id,
    required this.mealId,
    this.foodId,
    this.customFoodId,
    required this.foodName,
    required this.amountGrams,
    this.unit = 'g',
    required this.kcal,
    required this.proteinG,
    required this.carbsG,
    this.sugarsG = 0.0,
    required this.fatG,
    this.saturatedFatG = 0.0,
    this.fibersG = 0.0,
    this.saltG = 0.0,
  });

  /// Returns a copy scaled proportionally to [newAmount].
  CustomMealIngredient scaledTo(double newAmount) {
    final ratio = amountGrams > 0 ? newAmount / amountGrams : 0.0;
    return copyWith(
      amountGrams: newAmount,
      kcal: kcal * ratio,
      proteinG: proteinG * ratio,
      carbsG: carbsG * ratio,
      sugarsG: sugarsG * ratio,
      fatG: fatG * ratio,
      saturatedFatG: saturatedFatG * ratio,
      fibersG: fibersG * ratio,
      saltG: saltG * ratio,
    );
  }

  CustomMealIngredient copyWith({
    int? id,
    int? mealId,
    int? foodId,
    int? customFoodId,
    String? foodName,
    double? amountGrams,
    String? unit,
    double? kcal,
    double? proteinG,
    double? carbsG,
    double? sugarsG,
    double? fatG,
    double? saturatedFatG,
    double? fibersG,
    double? saltG,
  }) {
    return CustomMealIngredient(
      id: id ?? this.id,
      mealId: mealId ?? this.mealId,
      foodId: foodId ?? this.foodId,
      customFoodId: customFoodId ?? this.customFoodId,
      foodName: foodName ?? this.foodName,
      amountGrams: amountGrams ?? this.amountGrams,
      unit: unit ?? this.unit,
      kcal: kcal ?? this.kcal,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      sugarsG: sugarsG ?? this.sugarsG,
      fatG: fatG ?? this.fatG,
      saturatedFatG: saturatedFatG ?? this.saturatedFatG,
      fibersG: fibersG ?? this.fibersG,
      saltG: saltG ?? this.saltG,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'meal_id': mealId,
      'food_id': foodId,
      'custom_food_id': customFoodId,
      'food_name': foodName,
      'amount_grams': amountGrams,
      'unit': unit,
      'kcal': kcal,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'sugars_g': sugarsG,
      'fat_g': fatG,
      'saturated_fat_g': saturatedFatG,
      'fibers_g': fibersG,
      'salt_g': saltG,
    };
  }

  factory CustomMealIngredient.fromMap(Map<String, dynamic> map) {
    final rawUnit = (map['unit'] as String?)?.trim().toLowerCase();
    return CustomMealIngredient(
      id: map['id'] as int?,
      mealId: map['meal_id'] as int,
      foodId: map['food_id'] as int?,
      customFoodId: map['custom_food_id'] as int?,
      foodName: map['food_name'] as String,
      amountGrams: (map['amount_grams'] as num).toDouble(),
      unit: rawUnit == 'ml' ? 'ml' : 'g',
      kcal: (map['kcal'] as num).toDouble(),
      proteinG: (map['protein_g'] as num).toDouble(),
      carbsG: (map['carbs_g'] as num).toDouble(),
      sugarsG: (map['sugars_g'] as num? ?? 0).toDouble(),
      fatG: (map['fat_g'] as num).toDouble(),
      saturatedFatG: (map['saturated_fat_g'] as num? ?? 0).toDouble(),
      fibersG: (map['fibers_g'] as num? ?? 0).toDouble(),
      saltG: (map['salt_g'] as num? ?? 0).toDouble(),
    );
  }
}
