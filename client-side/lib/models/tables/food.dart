import '../in_memory/food_search_result.dart';

class Food {
  final int? id;
  final String ean;
  final String name;
  final String unit; // 'g' or 'ml'
  final String imagePath;
  final double kcalPer100;
  final double proteinG;
  final double carbsG;
  final double sugarsG;
  final double fatG;
  final double saturatedFatG;
  final double fibersG;
  final double saltG;
  final bool isUsed; // true if it has already been used in a diary entry
  final bool isActive; // false when soft-deleted by delta sync

  Food({
    this.id,
    this.ean = '',
    required this.name,
    this.unit = 'g',
    this.imagePath = '',
    required this.kcalPer100,
    required this.proteinG,
    required this.carbsG,
    required this.sugarsG,
    required this.fatG,
    required this.saturatedFatG,
    required this.fibersG,
    required this.saltG,
    this.isUsed = false,
    this.isActive = true,
  });

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'ean': ean,
      'name': name,
      'unit': unit,
      'image_path': imagePath,
      'kcal_per_100': kcalPer100,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'sugars_g': sugarsG,
      'fat_g': fatG,
      'saturated_fat_g': saturatedFatG,
      'fibers_g': fibersG,
      'salt_g': saltG,
      'is_used': isUsed ? 1 : 0,
      'is_active': isActive ? 1 : 0,
    };
  }

  factory Food.fromMap(Map<String, dynamic> map) {
    return Food(
      id: map['id'] as int?,
      ean: (map['ean'] as String?) ?? '',
      name: map['name'] as String,
      unit: (map['unit'] as String?) ?? 'g',
      imagePath: (map['image_path'] as String?) ?? '',
      kcalPer100: (map['kcal_per_100'] as num).toDouble(),
      proteinG: (map['protein_g'] as num).toDouble(),
      carbsG: (map['carbs_g'] as num).toDouble(),
      sugarsG: (map['sugars_g'] as num).toDouble(),
      fatG: (map['fat_g'] as num).toDouble(),
      saturatedFatG: (map['saturated_fat_g'] as num).toDouble(),
      fibersG: (map['fibers_g'] as num).toDouble(),
      saltG: (map['salt_g'] as num).toDouble(),
      isUsed: (map['is_used'] as int? ?? 0) == 1,
      isActive: (map['is_active'] as int? ?? 1) == 1,
    );
  }

  Food copyWith({
    int? id,
    String? ean,
    String? name,
    String? unit,
    String? imagePath,
    double? kcalPer100,
    double? proteinG,
    double? carbsG,
    double? sugarsG,
    double? fatG,
    double? saturatedFatG,
    double? fibersG,
    double? saltG,
    bool? isUsed,
    bool? isActive,
  }) {
    return Food(
      id: id ?? this.id,
      ean: ean ?? this.ean,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      imagePath: imagePath ?? this.imagePath,
      kcalPer100: kcalPer100 ?? this.kcalPer100,
      proteinG: proteinG ?? this.proteinG,
      carbsG: carbsG ?? this.carbsG,
      sugarsG: sugarsG ?? this.sugarsG,
      fatG: fatG ?? this.fatG,
      saturatedFatG: saturatedFatG ?? this.saturatedFatG,
      fibersG: fibersG ?? this.fibersG,
      saltG: saltG ?? this.saltG,
      isUsed: isUsed ?? this.isUsed,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Converts this catalog food to a [FoodSearchResult].
  FoodSearchResult toFoodSearchResult() {
    return FoodSearchResult(
      id: id ?? 0,
      name: name,
      source: FoodSource.catalog,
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
      isActive: isActive,
    );
  }
}
