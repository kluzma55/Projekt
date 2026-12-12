import '../in_memory/food_search_result.dart';

class CustomFoodValidationException implements Exception {
  final String message;
  final String? field;

  const CustomFoodValidationException(this.message, {this.field});

  @override
  String toString() => message;
}

class CustomFood {
  static const double maxKcalPer100 = 10000.0;
  static const double maxNutrientsPer100G = 100.0;

  final int? id;
  final String ean;
  final String name;
  final String unit; // 'g' or 'ml'
  final double kcalPer100;
  final double proteinG;
  final double carbsG;
  final double sugarsG;
  final double fatG;
  final double saturatedFatG;
  final double fibersG;
  final double saltG;

  const CustomFood({
    this.id,
    this.ean = '',
    required this.name,
    this.unit = 'g',
    required this.kcalPer100,
    this.proteinG = 0.0,
    this.carbsG = 0.0,
    this.sugarsG = 0.0,
    this.fatG = 0.0,
    this.saturatedFatG = 0.0,
    this.fibersG = 0.0,
    this.saltG = 0.0,
  });

  /// Parsuje číslo z uživatelského vstupu (podporuje ',' i '.').
  /// Prázdný řetězec vrací `null`.
  static double? parseNullableNumber(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  /// Validuje všechny doménové podmínky pro vlastní potravinu.
  /// Při chybě vyhodí [CustomFoodValidationException].
  void validate() {
    if (name.trim().isEmpty) {
      throw const CustomFoodValidationException(
        'Zadejte název produktu.',
        field: 'name',
      );
    }

    if (unit != 'g' && unit != 'ml') {
      throw const CustomFoodValidationException(
        'Jednotka musí být g nebo ml.',
        field: 'unit',
      );
    }

    final nutrients = <String, ({String label, double value})>{
      'kcalPer100': (label: 'Energetická hodnota', value: kcalPer100),
      'proteinG': (label: 'Bílkoviny', value: proteinG),
      'carbsG': (label: 'Sacharidy', value: carbsG),
      'sugarsG': (label: 'Cukry', value: sugarsG),
      'fatG': (label: 'Tuky', value: fatG),
      'saturatedFatG': (label: 'Nasycené mastné kyseliny', value: saturatedFatG),
      'fibersG': (label: 'Vláknina', value: fibersG),
      'saltG': (label: 'Sůl', value: saltG),
    };

    for (final entry in nutrients.entries) {
      final value = entry.value.value;
      if (value.isNaN || value.isInfinite) {
        throw CustomFoodValidationException(
          '${entry.value.label} musí být platné číslo.',
          field: entry.key,
        );
      }
      if (value < 0) {
        throw CustomFoodValidationException(
          '${entry.value.label} nesmí být záporná.',
          field: entry.key,
        );
      }
      if (entry.key != 'kcalPer100' && value > maxNutrientsPer100G) {
        throw CustomFoodValidationException(
          '${entry.value.label} nesmí být vyšší než 100 g.',
          field: entry.key,
        );
      }
    }

    if (kcalPer100 > maxKcalPer100) {
      throw const CustomFoodValidationException(
        'Energetická hodnota nesmí být vyšší než 10 000 kcal.',
        field: 'kcalPer100',
      );
    }

    if (sugarsG > carbsG) {
      throw const CustomFoodValidationException(
        'Hodnota „z toho cukry“ nesmí být vyšší než celkové sacharidy.',
        field: 'sugarsG',
      );
    }

    if (saturatedFatG > fatG) {
      throw const CustomFoodValidationException(
        'Hodnota „z toho nasycené mastné kyseliny“ nesmí být vyšší než celkové tuky.',
        field: 'saturatedFatG',
      );
    }

    // Sugars and saturated fat are subsets of carbs and fat, so only sum the
    // non-overlapping nutrient totals against the 100 g ceiling.
    final totalNutrientsG = proteinG + carbsG + fatG + fibersG + saltG;
    if (totalNutrientsG > maxNutrientsPer100G + 1e-6) {
      throw const CustomFoodValidationException(
        'Součet živin (bílkoviny, sacharidy, tuky, vláknina, sůl) nesmí být vyšší než 100 g.',
        field: 'nutrientsTotal',
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'ean': ean.trim(),
      'name': name.trim(),
      'unit': unit,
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

  factory CustomFood.fromMap(Map<String, dynamic> map) {
    return CustomFood(
      id: map['id'] as int?,
      ean: (map['ean'] as String?) ?? '',
      name: map['name'] as String,
      unit: (map['unit'] as String?) ?? 'g',
      kcalPer100: (map['kcal_per_100'] as num).toDouble(),
      proteinG: (map['protein_g'] as num? ?? 0).toDouble(),
      carbsG: (map['carbs_g'] as num? ?? 0).toDouble(),
      sugarsG: (map['sugars_g'] as num? ?? 0).toDouble(),
      fatG: (map['fat_g'] as num? ?? 0).toDouble(),
      saturatedFatG: (map['saturated_fat_g'] as num? ?? 0).toDouble(),
      fibersG: (map['fibers_g'] as num? ?? 0).toDouble(),
      saltG: (map['salt_g'] as num? ?? 0).toDouble(),
    );
  }

  CustomFood copyWith({
    int? id,
    String? ean,
    String? name,
    String? unit,
    double? kcalPer100,
    double? proteinG,
    double? carbsG,
    double? sugarsG,
    double? fatG,
    double? saturatedFatG,
    double? fibersG,
    double? saltG,
  }) {
    return CustomFood(
      id: id ?? this.id,
      ean: ean ?? this.ean,
      name: name ?? this.name,
      unit: unit ?? this.unit,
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

  /// Converts this custom food to a [FoodSearchResult].
  FoodSearchResult toFoodSearchResult() {
    return FoodSearchResult(
      id: id ?? 0,
      name: name,
      source: FoodSource.custom,
      kcalPer100: kcalPer100,
      proteinPer100: proteinG,
      carbsPer100: carbsG,
      fatPer100: fatG,
      sugarsPer100: sugarsG,
      saturatedFatPer100: saturatedFatG,
      fibersPer100: fibersG,
      saltPer100: saltG,
      unit: unit,
      ean: ean,
      isActive: true,
    );
  }
}