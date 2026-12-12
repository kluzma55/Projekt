import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/in_memory/food_search_result.dart';
import '../models/tables/custom_food.dart';
import '../models/tables/custom_meal.dart';
import '../models/tables/diary_entry.dart';
import '../models/tables/food.dart';

/// Describes whether a logged [DiaryEntry]'s underlying food or recipe has
/// changed or been removed since the entry was logged.
class DiaryEntrySourceChange {
  final DiaryEntry entry;
  final FoodSearchResult? latestSource;
  final bool hasSourceChanged;
  final bool isSourceMissing;

  const DiaryEntrySourceChange({
    required this.entry,
    this.latestSource,
    this.hasSourceChanged = false,
    this.isSourceMissing = false,
  });

  bool get needsWarning => hasSourceChanged || isSourceMissing;
}

class _LookupResult<T> {
  final bool available;
  final T? value;

  const _LookupResult._(this.available, this.value);

  const _LookupResult.available(T? value) : this._(true, value);

  const _LookupResult.unavailable() : this._(false, null);
}

/// Synchronizes recent diary food entries (`<= 7` days old) with changes in
/// `CustomFood`, `CustomMeal`, or catalog `Food`, and detects outdated entries
/// older than 7 days so the diary UI can show update warnings.
abstract class DiaryFoodSyncService {
  static const int autoUpdateWindowDays = 7;

  /// Stable map key for a [DiaryEntry], falling back to identity hash when
  /// [DiaryEntry.id] is null (e.g. unsaved mock entries).
  static Object entryKey(DiaryEntry entry) =>
      entry.id ?? identityHashCode(entry);

  /// Formats [date] as `YYYY-MM-DD`.
  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Parses a `YYYY-MM-DD` [dateKey] into a local midnight [DateTime].
  static DateTime? parseDateKey(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  /// Returns calendar day age (`today - entryDate`) using UTC calendar dates so
  /// daylight saving transitions do not skew the difference by an hour.
  static int? ageInDays({
    required String entryDateKey,
    required DateTime today,
  }) {
    final parsed = parseDateKey(entryDateKey);
    if (parsed == null) return null;
    final todayUtc = DateTime.utc(today.year, today.month, today.day);
    final entryUtc = DateTime.utc(parsed.year, parsed.month, parsed.day);
    return todayUtc.difference(entryUtc).inDays;
  }

  /// Returns `true` when [entryDateKey] falls within the automatic-update
  /// window (logged within the last [maxAgeDays] days, inclusive).
  static bool isWithinAutoUpdateWindow({
    required String entryDateKey,
    required DateTime today,
    int maxAgeDays = autoUpdateWindowDays,
  }) {
    final age = ageInDays(entryDateKey: entryDateKey, today: today);
    if (age == null) return false;
    return age <= maxAgeDays;
  }

  /// Compares stored per-100 g/ml values against [source], returning `true` when
  /// name, unit, or any nutrition field differs beyond floating-point tolerance.
  static bool differsPer100Snapshot({
    required String storedName,
    required String storedUnit,
    required double storedKcalPer100,
    required double storedProteinPer100,
    required double storedCarbsPer100,
    required double storedSugarsPer100,
    required double storedFatPer100,
    required double storedSaturatedFatPer100,
    required double storedFibersPer100,
    required double storedSaltPer100,
    required FoodSearchResult source,
  }) {
    final normalizedStoredUnit = storedUnit == 'ml' ? 'ml' : 'g';
    final normalizedSourceUnit = source.unit == 'ml' ? 'ml' : 'g';
    if (source.name.trim() != storedName.trim()) return true;
    if (normalizedSourceUnit != normalizedStoredUnit) return true;

    bool differs(double a, double b) => (a - b).abs() > 0.05;

    return differs(storedKcalPer100, source.kcalPer100) ||
        differs(storedProteinPer100, source.proteinPer100) ||
        differs(storedCarbsPer100, source.carbsPer100) ||
        differs(storedSugarsPer100, source.sugarsPer100 ?? 0.0) ||
        differs(storedFatPer100, source.fatPer100) ||
        differs(storedSaturatedFatPer100, source.saturatedFatPer100 ?? 0.0) ||
        differs(storedFibersPer100, source.fibersPer100 ?? 0.0) ||
        differs(storedSaltPer100, source.saltPer100 ?? 0.0);
  }

  /// Returns `true` when [entry]'s stored snapshot differs from [source].
  static bool differsEntryFromSource(
    DiaryEntry entry,
    FoodSearchResult source,
  ) {
    final scale = entry.amount > 0 ? 100.0 / entry.amount : 0.0;
    return differsPer100Snapshot(
      storedName: entry.foodName,
      storedUnit: entry.unit,
      storedKcalPer100: entry.kcal * scale,
      storedProteinPer100: entry.proteinG * scale,
      storedCarbsPer100: entry.carbsG * scale,
      storedSugarsPer100: entry.sugarsG * scale,
      storedFatPer100: entry.fatG * scale,
      storedSaturatedFatPer100: entry.saturatedFatG * scale,
      storedFibersPer100: entry.fibersG * scale,
      storedSaltPer100: entry.saltG * scale,
      source: source,
    );
  }

  /// Returns a copy of [entry] recalculated from [source] while preserving the
  /// logged amount, meal slot, and date.
  static DiaryEntry applySourceToEntry(
    DiaryEntry entry,
    FoodSearchResult source,
  ) {
    final normalizedUnit = source.unit == 'ml' ? 'ml' : 'g';
    final nutrition = source.nutritionFor(entry.amount);

    return DiaryEntry(
      id: entry.id,
      foodId: entry.foodId,
      customFoodId: entry.customFoodId,
      mealId: entry.mealId,
      foodName: source.name,
      amount: entry.amount,
      unit: normalizedUnit,
      kcal: nutrition['kcal'] ?? 0.0,
      proteinG: nutrition['protein_g'] ?? 0.0,
      carbsG: nutrition['carbs_g'] ?? 0.0,
      sugarsG: nutrition['sugars_g'] ?? 0.0,
      fatG: nutrition['fat_g'] ?? 0.0,
      saturatedFatG: nutrition['saturated_fat_g'] ?? 0.0,
      fibersG: nutrition['fibers_g'] ?? 0.0,
      saltG: nutrition['salt_g'] ?? 0.0,
      isFluidIntake: normalizedUnit == 'ml' ? entry.isFluidIntake : false,
      mealType: entry.mealType,
      date: entry.date,
    );
  }

  /// Auto-updates any entries in [entries] that fall within the 7-day window
  /// relative to [today] when their source food/recipe has changed, persisting
  /// changes to [userDb] and returning the synchronized list.
  static Future<List<DiaryEntry>> syncRecentEntriesForDate({
    required UserDatabase userDb,
    FoodDatabase? foodDb,
    required String dateKey,
    required List<DiaryEntry> entries,
    DateTime? today,
  }) async {
    if (entries.isEmpty) return entries;
    final referenceToday = today ?? DateTime.now();
    if (!isWithinAutoUpdateWindow(
      entryDateKey: dateKey,
      today: referenceToday,
    )) {
      return entries;
    }

    final changes = await _inspectEntries(
      entries: entries,
      userDb: userDb,
      foodDb: foodDb ?? FoodDatabase.instance,
    );

    final updatedList = <DiaryEntry>[];
    for (final entry in entries) {
      final change = changes[entryKey(entry)];
      if (change != null &&
          change.hasSourceChanged &&
          change.latestSource != null) {
        final updated = applySourceToEntry(entry, change.latestSource!);
        var persisted = false;
        try {
          await userDb.updateDiaryEntry(updated);
          persisted = true;
        } catch (_) {}
        updatedList.add(persisted ? updated : entry);
      } else {
        updatedList.add(entry);
      }
    }
    return updatedList;
  }

  /// Auto-updates all diary food entries within the last [autoUpdateWindowDays]
  /// days ending at [today] (inclusive).
  ///
  /// Used by overview charts so statistics reflect edited custom foods,
  /// recipes, or synced catalog foods even before reopening the diary tab.
  static Future<void> syncRecentDays({
    required UserDatabase userDb,
    FoodDatabase? foodDb,
    DateTime? today,
  }) async {
    final referenceToday = today ?? DateTime.now();
    final startDate = DateTime(
      referenceToday.year,
      referenceToday.month,
      referenceToday.day - autoUpdateWindowDays,
    );
    final startKey = formatDateKey(startDate);
    final endKey = formatDateKey(referenceToday);

    List<DiaryEntry> recentEntries;
    try {
      recentEntries = await userDb.getDiaryEntriesInRange(startKey, endKey);
    } catch (_) {
      return;
    }
    if (recentEntries.isEmpty) return;

    final changes = await _inspectEntries(
      entries: recentEntries,
      userDb: userDb,
      foodDb: foodDb ?? FoodDatabase.instance,
    );

    for (final entry in recentEntries) {
      final change = changes[entryKey(entry)];
      if (change != null &&
          change.hasSourceChanged &&
          change.latestSource != null) {
        final updated = applySourceToEntry(entry, change.latestSource!);
        try {
          await userDb.updateDiaryEntry(updated);
        } catch (_) {}
      }
    }
  }

  /// Detects changed or missing source foods/recipes for [entries] older than
  /// the 7-day automatic-update window.
  static Future<Map<Object, DiaryEntrySourceChange>> detectOutdatedEntries({
    required List<DiaryEntry> entries,
    required UserDatabase userDb,
    FoodDatabase? foodDb,
    DateTime? today,
  }) async {
    if (entries.isEmpty) return const {};
    final referenceToday = today ?? DateTime.now();

    final olderEntries = entries
        .where(
          (entry) => !isWithinAutoUpdateWindow(
            entryDateKey: entry.date,
            today: referenceToday,
          ),
        )
        .toList();
    if (olderEntries.isEmpty) return const {};

    final allChanges = await _inspectEntries(
      entries: olderEntries,
      userDb: userDb,
      foodDb: foodDb ?? FoodDatabase.instance,
    );

    final warnings = <Object, DiaryEntrySourceChange>{};
    for (final mapEntry in allChanges.entries) {
      if (mapEntry.value.needsWarning) {
        warnings[mapEntry.key] = mapEntry.value;
      }
    }
    return warnings;
  }

  static Future<Map<Object, DiaryEntrySourceChange>> _inspectEntries({
    required List<DiaryEntry> entries,
    required UserDatabase userDb,
    required FoodDatabase foodDb,
  }) async {
    final customIds = entries
        .map((e) => e.customFoodId)
        .whereType<int>()
        .where((id) => id > 0)
        .toSet();
    final mealIds = entries
        .where((e) => e.customFoodId == null)
        .map((e) => e.mealId)
        .whereType<int>()
        .where((id) => id > 0)
        .toSet();
    final catalogIds = entries
        .where((e) => e.customFoodId == null && e.mealId == null)
        .map((e) => e.foodId)
        .where((id) => id > 0)
        .toSet();

    final customResults = <int, _LookupResult<CustomFood>>{};
    final mealResults = <int, _LookupResult<CustomMeal>>{};
    final catalogResults = <int, _LookupResult<Food>>{};

    await Future.wait([
      for (final id in customIds)
        () async {
          try {
            final item = await userDb.getCustomFoodById(id);
            customResults[id] = _LookupResult.available(item);
          } catch (_) {
            customResults[id] = const _LookupResult.unavailable();
          }
        }(),
      for (final id in mealIds)
        () async {
          try {
            final item = await userDb.getCustomMealById(id);
            mealResults[id] = _LookupResult.available(item);
          } catch (_) {
            mealResults[id] = const _LookupResult.unavailable();
          }
        }(),
      for (final id in catalogIds)
        () async {
          try {
            final item = await foodDb.getFoodById(id);
            catalogResults[id] = _LookupResult.available(item);
          } catch (_) {
            catalogResults[id] = const _LookupResult.unavailable();
          }
        }(),
    ]);

    final results = <Object, DiaryEntrySourceChange>{};
    for (final entry in entries) {
      final key = entryKey(entry);
      if (entry.customFoodId != null && entry.customFoodId! > 0) {
        final lookup = customResults[entry.customFoodId!];
        if (lookup == null || !lookup.available) continue;
        final custom = lookup.value;
        if (custom == null) {
          results[key] = DiaryEntrySourceChange(
            entry: entry,
            isSourceMissing: true,
          );
        } else {
          final latest = custom.toFoodSearchResult();
          results[key] = DiaryEntrySourceChange(
            entry: entry,
            latestSource: latest,
            hasSourceChanged: differsEntryFromSource(entry, latest),
          );
        }
      } else if (entry.mealId != null && entry.mealId! > 0) {
        final lookup = mealResults[entry.mealId!];
        if (lookup == null || !lookup.available) continue;
        final meal = lookup.value;
        if (meal == null) {
          results[key] = DiaryEntrySourceChange(
            entry: entry,
            isSourceMissing: true,
          );
        } else {
          final latest = meal.toFoodSearchResult();
          results[key] = DiaryEntrySourceChange(
            entry: entry,
            latestSource: latest,
            hasSourceChanged: differsEntryFromSource(entry, latest),
          );
        }
      } else if (entry.foodId > 0) {
        final lookup = catalogResults[entry.foodId];
        if (lookup == null || !lookup.available) continue;
        final food = lookup.value;
        if (food == null) continue;
        if (!food.isActive) {
          results[key] = DiaryEntrySourceChange(
            entry: entry,
            isSourceMissing: true,
          );
        } else {
          final latest = food.toFoodSearchResult();
          results[key] = DiaryEntrySourceChange(
            entry: entry,
            latestSource: latest,
            hasSourceChanged: differsEntryFromSource(entry, latest),
          );
        }
      }
    }
    return results;
  }
}
