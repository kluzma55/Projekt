import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'database/food_database.dart';
import 'database/user_database.dart';
import 'models/in_memory/food_search_result.dart';
import 'models/tables/activity.dart';
import 'models/tables/activity_log.dart';
import 'models/tables/diary_entry.dart';
import 'models/tables/user_profile.dart';
import 'screens/today_screen.dart';
import 'services/diary_entry_service.dart';
import 'widgets/app_theme.dart';
import 'widgets/diary_date_header.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const wipeUserDb = bool.fromEnvironment('WIPE_USER_DB');
  if (wipeUserDb) {
    await _resetDatabasesForTesting();
  }

  await seedManualTestData();

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const TodayScreen(),
    ),
  );
}

Future<void> _resetDatabasesForTesting() async {
  await UserDatabase.instance.close();
  await FoodDatabase.instance.close();
  final dbPath = await getDatabasesPath();
  await deleteDatabase(p.join(dbPath, 'app.db'));
  await deleteDatabase(p.join(dbPath, 'food.db'));
  await UserDatabase.instance.database;
}

/// Seeds the expanded Czech food catalog, a baseline user profile (1850 kcal
/// basal metabolism), and several weeks of realistic past history while keeping
/// [referenceDate] (today) empty of diary/activity/water entries.
Future<void> seedManualTestData({
  DateTime? referenceDate,
  FoodDatabase? foodDatabase,
  UserDatabase? userDatabase,
}) async {
  final foodDb = foodDatabase ?? FoodDatabase.instance;
  final userDb = userDatabase ?? UserDatabase.instance;
  final today = DiaryDateUtils.dateOnly(referenceDate ?? DateTime.now());

  final catalogByName = await _seedTestFoods(foodDb);
  await _seedUserProfileIfEmpty(userDb);
  await _seedHistoryIfEmpty(
    today: today,
    foodDb: foodDb,
    userDb: userDb,
    catalogByName: catalogByName,
  );
}

Future<void> _seedUserProfileIfEmpty(UserDatabase userDb) async {
  final existing = await userDb.getUserProfile();
  if (existing != null) return;

  // Mifflin-St Jeor for 82 kg, 184 cm, 25 y, male:
  // (10 * 82) + (6.25 * 184) - (5 * 25) + 5 = 1850 kcal/day basal metabolism.
  await userDb.saveUserProfile(
    (_) => UserProfile(
      name: 'Demo uživatel',
      weightKg: 82.0,
      targetWeightKg: 78.0,
      heightCm: 184.0,
      age: 25,
      gender: 'M',
      dailyKcalGoal: 1950.0,
      dailyKcalExpenditureGoal: UserProfile.defaultDailyKcalExpenditureGoal,
      dailyProteinGoal: 120.0,
      dailyCarbsGoal: 225.0,
      dailyFatGoal: 65.0,
      dailyWaterGoalMl: 2000.0,
    ),
  );
}

Future<Map<String, _SeedFood>> _seedTestFoods(FoodDatabase foodDb) async {
  final db = await foodDb.database;
  final columnsInfo = await db.rawQuery('PRAGMA table_info(Food)');
  final validColumns =
      columnsInfo.map((col) => col['name'] as String).toSet();

  for (final food in _catalogFoods) {
    final map = food.toMap();
    final filteredRow = Map<String, dynamic>.fromEntries(
      map.entries.where((e) => validColumns.contains(e.key)),
    );
    await db.insert(
      'Food',
      filteredRow,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  return {for (final food in _catalogFoods) food.name: food};
}

Future<void> _seedHistoryIfEmpty({
  required DateTime today,
  required FoodDatabase foodDb,
  required UserDatabase userDb,
  required Map<String, _SeedFood> catalogByName,
}) async {
  final db = await userDb.database;
  final hasHistory = await _hasAnyHistoricalData(db);
  if (hasHistory) return;

  final diaryService = DiaryEntryService(
    userDatabase: userDb,
    foodDatabase: foodDb,
  );
  final activities = await userDb.getAllActivities();
  final activityByName = {for (final act in activities) act.name: act};

  for (final plan in _historyPlans) {
    // Today must always remain completely empty for manual entry testing.
    if (plan.daysAgo <= 0) continue;

    final dateStr = DiaryDateUtils.formatDateKey(
      DateTime(today.year, today.month, today.day - plan.daysAgo),
    );

    for (final meal in plan.meals) {
      final selectedFood = catalogByName[meal.foodName]?.toSearchResult();
      if (selectedFood == null) continue;

      await diaryService.saveEntry(
        selectedFood: selectedFood,
        amountText: meal.amount.toString(),
        mealType: meal.mealType,
        date: dateStr,
        isFluidIntake: meal.isFluidIntake,
      );
    }

    if (plan.pureWaterMl > 0) {
      await userDb.adjustPureWater(date: dateStr, deltaMl: plan.pureWaterMl);
    }

    for (final act in plan.activities) {
      await _insertActivityPlan(
        userDb: userDb,
        activityByName: activityByName,
        act: act,
        dateStr: dateStr,
      );
    }
  }
}

Future<bool> _hasAnyHistoricalData(Database db) async {
  for (final table in const ['DiaryEntry', 'ActivityLog', 'WaterLog']) {
    final result = await db.rawQuery('SELECT COUNT(*) AS cnt FROM $table');
    final count = (result.first['cnt'] as num?)?.toInt() ?? 0;
    if (count > 0) return true;
  }
  return false;
}

Future<void> _insertActivityPlan({
  required UserDatabase userDb,
  required Map<String, Activity> activityByName,
  required _SeedActivity act,
  required String dateStr,
}) async {
  if (act.customKcal == null) {
    final catalog = activityByName[act.name];
    if (catalog == null) return;
    await userDb.logCatalogActivity(
      activity: catalog,
      durationMinutes: act.durationMinutes,
      distanceKm: act.distanceKm,
      date: dateStr,
    );
    return;
  }

  await userDb.insertActivityLog(
    ActivityLog(
      activityId: null,
      activityName: act.name,
      durationMinutes: act.durationMinutes,
      distanceKm: act.distanceKm,
      burnedKcal: act.customKcal!,
      date: dateStr,
    ),
  );
}

class _SeedFood {
  final int id;
  final String ean;
  final String name;
  final String unit;
  final double kcalPer100;
  final double proteinG;
  final double carbsG;
  final double sugarsG;
  final double fatG;
  final double saturatedFatG;
  final double fibersG;
  final double saltG;

  const _SeedFood({
    required this.id,
    this.ean = '',
    required this.name,
    this.unit = 'g',
    required this.kcalPer100,
    required this.proteinG,
    required this.carbsG,
    required this.sugarsG,
    required this.fatG,
    required this.saturatedFatG,
    required this.fibersG,
    required this.saltG,
  });

  Map<String, Object> toMap() => {
        'id': id,
        'ean': ean,
        'name': name,
        'unit': unit,
        'image_path': '',
        'kcal_per_100': kcalPer100,
        'protein_g': proteinG,
        'carbs_g': carbsG,
        'sugars_g': sugarsG,
        'fat_g': fatG,
        'saturated_fat_g': saturatedFatG,
        'fibers_g': fibersG,
        'salt_g': saltG,
        'is_used': 0,
        'is_active': 1,
      };

  FoodSearchResult toSearchResult() => FoodSearchResult(
        id: id,
        name: name,
        source: FoodSource.catalog,
        kcalPer100: kcalPer100,
        proteinPer100: proteinG,
        carbsPer100: carbsG,
        sugarsPer100: sugarsG,
        fatPer100: fatG,
        saturatedFatPer100: saturatedFatG,
        fibersPer100: fibersG,
        saltPer100: saltG,
        unit: unit,
        ean: ean,
      );
}

class _SeedMealItem {
  final String foodName;
  final int amount;
  final String mealType;
  final bool isFluidIntake;

  const _SeedMealItem(
    this.foodName,
    this.amount,
    this.mealType, {
    this.isFluidIntake = false,
  });
}

class _SeedActivity {
  final String name;
  final int durationMinutes;
  final double? distanceKm;
  final double? customKcal;

  const _SeedActivity.catalog(
    this.name,
    this.durationMinutes, {
    this.distanceKm,
  }) : customKcal = null;

  const _SeedActivity.custom(
    this.name,
    this.durationMinutes, {
    this.distanceKm,
    required double kcal,
  }) : customKcal = kcal;
}

class _SeedDayPlan {
  final int daysAgo;
  final List<_SeedMealItem> meals;
  final double pureWaterMl;
  final List<_SeedActivity> activities;

  const _SeedDayPlan({
    required this.daysAgo,
    this.meals = const [],
    this.pureWaterMl = 0,
    this.activities = const [],
  });
}

const List<_SeedFood> _catalogFoods = [
  _SeedFood(
    id: 1,
    name: 'Jablko',
    kcalPer100: 52.0,
    proteinG: 0.3,
    carbsG: 13.8,
    sugarsG: 10.4,
    fatG: 0.2,
    saturatedFatG: 0.0,
    fibersG: 2.4,
    saltG: 0.0,
  ),
  _SeedFood(
    id: 2,
    name: 'Polotučné mléko',
    unit: 'ml',
    kcalPer100: 47.0,
    proteinG: 3.3,
    carbsG: 4.8,
    sugarsG: 4.8,
    fatG: 1.5,
    saturatedFatG: 1.0,
    fibersG: 0.0,
    saltG: 0.13,
  ),
  _SeedFood(
    id: 3,
    name: 'Kuřecí miska s quinoou',
    kcalPer100: 155.0,
    proteinG: 14.5,
    carbsG: 16.0,
    sugarsG: 1.5,
    fatG: 4.2,
    saturatedFatG: 0.9,
    fibersG: 2.8,
    saltG: 0.65,
  ),
  _SeedFood(
    id: 4,
    name: 'Ovesné vločky',
    kcalPer100: 372.0,
    proteinG: 13.5,
    carbsG: 68.0,
    sugarsG: 1.0,
    fatG: 7.0,
    saturatedFatG: 1.2,
    fibersG: 10.0,
    saltG: 0.01,
  ),
  _SeedFood(
    id: 5,
    name: 'Banán',
    kcalPer100: 89.0,
    proteinG: 1.1,
    carbsG: 22.8,
    sugarsG: 12.2,
    fatG: 0.3,
    saturatedFatG: 0.1,
    fibersG: 2.6,
    saltG: 0.0,
  ),
  _SeedFood(
    id: 6,
    ean: '8594000001021',
    name: 'Řecký jogurt bílý 0%',
    kcalPer100: 57.0,
    proteinG: 10.0,
    carbsG: 3.6,
    sugarsG: 3.6,
    fatG: 0.2,
    saturatedFatG: 0.1,
    fibersG: 0.0,
    saltG: 0.1,
  ),
  _SeedFood(
    id: 7,
    name: 'Tvaroh polotučný',
    kcalPer100: 108.0,
    proteinG: 12.5,
    carbsG: 4.1,
    sugarsG: 4.1,
    fatG: 4.5,
    saturatedFatG: 2.8,
    fibersG: 0.0,
    saltG: 0.12,
  ),
  _SeedFood(
    id: 8,
    name: 'Celozrnný žitný chléb',
    kcalPer100: 215.0,
    proteinG: 6.8,
    carbsG: 41.0,
    sugarsG: 2.5,
    fatG: 1.4,
    saturatedFatG: 0.3,
    fibersG: 7.5,
    saltG: 1.15,
  ),
  _SeedFood(
    id: 9,
    name: 'Vejce slepičí',
    kcalPer100: 143.0,
    proteinG: 12.6,
    carbsG: 0.7,
    sugarsG: 0.4,
    fatG: 9.5,
    saturatedFatG: 3.1,
    fibersG: 0.0,
    saltG: 0.35,
  ),
  _SeedFood(
    id: 10,
    name: 'Eidam 30 %',
    kcalPer100: 262.0,
    proteinG: 27.0,
    carbsG: 1.2,
    sugarsG: 0.5,
    fatG: 16.5,
    saturatedFatG: 10.8,
    fibersG: 0.0,
    saltG: 1.8,
  ),
  _SeedFood(
    id: 11,
    name: 'Šunka nejvyšší jakosti',
    kcalPer100: 107.0,
    proteinG: 19.5,
    carbsG: 1.0,
    sugarsG: 0.5,
    fatG: 2.8,
    saturatedFatG: 1.0,
    fibersG: 0.0,
    saltG: 2.1,
  ),
  _SeedFood(
    id: 12,
    name: 'Kuřecí prsa syrová',
    kcalPer100: 110.0,
    proteinG: 23.0,
    carbsG: 0.0,
    sugarsG: 0.0,
    fatG: 1.6,
    saturatedFatG: 0.4,
    fibersG: 0.0,
    saltG: 0.15,
  ),
  _SeedFood(
    id: 13,
    name: 'Losos obecný',
    kcalPer100: 208.0,
    proteinG: 20.4,
    carbsG: 0.0,
    sugarsG: 0.0,
    fatG: 13.4,
    saturatedFatG: 3.1,
    fibersG: 0.0,
    saltG: 0.14,
  ),
  _SeedFood(
    id: 14,
    name: 'Hovězí zadní libové',
    kcalPer100: 132.0,
    proteinG: 21.8,
    carbsG: 0.0,
    sugarsG: 0.0,
    fatG: 4.6,
    saturatedFatG: 1.8,
    fibersG: 0.0,
    saltG: 0.16,
  ),
  _SeedFood(
    id: 15,
    name: 'Basmati rýže vařená',
    kcalPer100: 121.0,
    proteinG: 3.1,
    carbsG: 25.4,
    sugarsG: 0.1,
    fatG: 0.4,
    saturatedFatG: 0.1,
    fibersG: 0.6,
    saltG: 0.01,
  ),
  _SeedFood(
    id: 16,
    name: 'Brambory vařené',
    kcalPer100: 76.0,
    proteinG: 1.9,
    carbsG: 16.8,
    sugarsG: 0.8,
    fatG: 0.1,
    saturatedFatG: 0.0,
    fibersG: 1.8,
    saltG: 0.02,
  ),
  _SeedFood(
    id: 17,
    name: 'Celozrnné těstoviny vařené',
    kcalPer100: 131.0,
    proteinG: 5.3,
    carbsG: 26.5,
    sugarsG: 1.0,
    fatG: 0.9,
    saturatedFatG: 0.2,
    fibersG: 3.9,
    saltG: 0.02,
  ),
  _SeedFood(
    id: 18,
    name: 'Avokádo',
    kcalPer100: 160.0,
    proteinG: 2.0,
    carbsG: 8.5,
    sugarsG: 0.7,
    fatG: 14.7,
    saturatedFatG: 2.1,
    fibersG: 6.7,
    saltG: 0.02,
  ),
  _SeedFood(
    id: 19,
    name: 'Rajčata cherry',
    kcalPer100: 18.0,
    proteinG: 0.9,
    carbsG: 3.9,
    sugarsG: 2.6,
    fatG: 0.2,
    saturatedFatG: 0.0,
    fibersG: 1.2,
    saltG: 0.01,
  ),
  _SeedFood(
    id: 20,
    name: 'Brokolice',
    kcalPer100: 34.0,
    proteinG: 2.8,
    carbsG: 6.6,
    sugarsG: 1.7,
    fatG: 0.4,
    saturatedFatG: 0.1,
    fibersG: 2.6,
    saltG: 0.08,
  ),
  _SeedFood(
    id: 21,
    name: 'Olivový olej extra panenský',
    kcalPer100: 884.0,
    proteinG: 0.0,
    carbsG: 0.0,
    sugarsG: 0.0,
    fatG: 100.0,
    saturatedFatG: 14.0,
    fibersG: 0.0,
    saltG: 0.0,
  ),
  _SeedFood(
    id: 22,
    name: 'Mandle přírodní',
    kcalPer100: 579.0,
    proteinG: 21.2,
    carbsG: 21.6,
    sugarsG: 4.4,
    fatG: 49.9,
    saturatedFatG: 3.8,
    fibersG: 12.5,
    saltG: 0.0,
  ),
  _SeedFood(
    id: 23,
    name: 'Hořká čokoláda 70 %',
    kcalPer100: 566.0,
    proteinG: 8.1,
    carbsG: 34.0,
    sugarsG: 28.0,
    fatG: 42.0,
    saturatedFatG: 25.0,
    fibersG: 10.5,
    saltG: 0.03,
  ),
  _SeedFood(
    id: 24,
    ean: '8594000001014',
    name: 'Proteinová tyčinka čokoládová',
    kcalPer100: 365.0,
    proteinG: 35.0,
    carbsG: 29.0,
    sugarsG: 3.5,
    fatG: 11.0,
    saturatedFatG: 5.5,
    fibersG: 8.0,
    saltG: 0.42,
  ),
  _SeedFood(
    id: 25,
    name: 'Pomerančový džus 100 %',
    unit: 'ml',
    kcalPer100: 45.0,
    proteinG: 0.7,
    carbsG: 10.4,
    sugarsG: 8.4,
    fatG: 0.2,
    saturatedFatG: 0.0,
    fibersG: 0.2,
    saltG: 0.0,
  ),
  _SeedFood(
    id: 26,
    name: 'Kefírové mléko nízkotučné',
    unit: 'ml',
    kcalPer100: 39.0,
    proteinG: 3.4,
    carbsG: 4.4,
    sugarsG: 4.4,
    fatG: 0.8,
    saturatedFatG: 0.5,
    fibersG: 0.0,
    saltG: 0.12,
  ),
  _SeedFood(
    id: 27,
    name: 'Černá káva bez cukru',
    unit: 'ml',
    kcalPer100: 2.0,
    proteinG: 0.1,
    carbsG: 0.0,
    sugarsG: 0.0,
    fatG: 0.0,
    saturatedFatG: 0.0,
    fibersG: 0.0,
    saltG: 0.0,
  ),
  _SeedFood(
    id: 28,
    name: 'Kombucha zázvorová',
    unit: 'ml',
    kcalPer100: 18.0,
    proteinG: 0.0,
    carbsG: 4.3,
    sugarsG: 4.0,
    fatG: 0.0,
    saturatedFatG: 0.0,
    fibersG: 0.0,
    saltG: 0.02,
  ),
  _SeedFood(
    id: 29,
    ean: '4009900585408',
    name: 'Skittles Citrus',
    kcalPer100: 405.0,
    proteinG: 0.0,
    carbsG: 91.0,
    sugarsG: 76.0,
    fatG: 4.2,
    saturatedFatG: 2.4,
    fibersG: 0.0,
    saltG: 0.02,
  ),
  _SeedFood(
    id: 30,
    ean: '59008743',
    name: 'BE FRESH Drazetki o smaku owocowym',
    kcalPer100: 393.0,
    proteinG: 0.5,
    carbsG: 97.7,
    sugarsG: 95.5,
    fatG: 0.2,
    saturatedFatG: 0.2,
    fibersG: 0.0,
    saltG: 0.05,
  ),
  _SeedFood(
    id: 31,
    ean: '8595601701934',
    name: 'Cinema time příchuť šunka a sýr',
    kcalPer100: 478.0,
    proteinG: 7.3,
    carbsG: 40.0,
    sugarsG: 0.7,
    fatG: 30.0,
    saturatedFatG: 7.5,
    fibersG: 0.0,
    saltG: 3.2,
  ),
];

// Multi-week realistic past history (offset in days before today).
// Sparse gaps (e.g., 3, 6, 10, 14, 17, 20, 22, 23 days ago) remain empty.
const List<_SeedDayPlan> _historyPlans = [
  // Yesterday: full day covering all 6 meal types, fluid/non-fluid drinks,
  // plus catalog and custom activities.
  _SeedDayPlan(
    daysAgo: 1,
    pureWaterMl: 1750,
    meals: [
      _SeedMealItem('Ovesné vločky', 70, DiaryEntry.breakfast),
      _SeedMealItem(
        'Polotučné mléko',
        200,
        DiaryEntry.breakfast,
        isFluidIntake: false,
      ),
      _SeedMealItem('Jablko', 150, DiaryEntry.breakfast),
      _SeedMealItem('Řecký jogurt bílý 0%', 150, DiaryEntry.morningSnack),
      _SeedMealItem('Mandle přírodní', 25, DiaryEntry.morningSnack),
      _SeedMealItem('Kuřecí prsa syrová', 180, DiaryEntry.lunch),
      _SeedMealItem('Basmati rýže vařená', 200, DiaryEntry.lunch),
      _SeedMealItem('Brokolice', 150, DiaryEntry.lunch),
      _SeedMealItem(
        'Proteinová tyčinka čokoládová',
        60,
        DiaryEntry.afternoonSnack,
      ),
      _SeedMealItem(
        'Černá káva bez cukru',
        250,
        DiaryEntry.afternoonSnack,
        isFluidIntake: true,
      ),
      _SeedMealItem('Celozrnný žitný chléb', 100, DiaryEntry.dinner),
      _SeedMealItem('Vejce slepičí', 120, DiaryEntry.dinner),
      _SeedMealItem('Rajčata cherry', 120, DiaryEntry.dinner),
      _SeedMealItem('Hořká čokoláda 70 %', 20, DiaryEntry.other),
    ],
    activities: [
      _SeedActivity.catalog('Běh', 32, distanceKm: 5.5),
      _SeedActivity.custom('Protažení po běhu', 15, kcal: 75),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 2,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Celozrnný žitný chléb', 90, DiaryEntry.breakfast),
      _SeedMealItem('Šunka nejvyšší jakosti', 60, DiaryEntry.breakfast),
      _SeedMealItem('Eidam 30 %', 40, DiaryEntry.breakfast),
      _SeedMealItem('Kuřecí miska s quinoou', 360, DiaryEntry.lunch),
      _SeedMealItem('Banán', 120, DiaryEntry.afternoonSnack),
      _SeedMealItem('Tvaroh polotučný', 180, DiaryEntry.dinner),
      _SeedMealItem(
        'Kefírové mléko nízkotučné',
        300,
        DiaryEntry.dinner,
        isFluidIntake: true,
      ),
    ],
    activities: [
      _SeedActivity.catalog('Posilovna / silový trénink', 65),
    ],
  ),
  // Days ago = 3 intentionally left empty.
  // Over-goal intake, expenditure, and hydration day.
  _SeedDayPlan(
    daysAgo: 4,
    pureWaterMl: 1800,
    meals: [
      _SeedMealItem('Ovesné vločky', 85, DiaryEntry.breakfast),
      _SeedMealItem('Řecký jogurt bílý 0%', 200, DiaryEntry.breakfast),
      _SeedMealItem(
        'Pomerančový džus 100 %',
        400,
        DiaryEntry.breakfast,
        isFluidIntake: true,
      ),
      _SeedMealItem('Proteinová tyčinka čokoládová', 60, DiaryEntry.morningSnack),
      _SeedMealItem('Hovězí zadní libové', 220, DiaryEntry.lunch),
      _SeedMealItem('Celozrnné těstoviny vařené', 280, DiaryEntry.lunch),
      _SeedMealItem('Olivový olej extra panenský', 15, DiaryEntry.lunch),
      _SeedMealItem(
        'Kombucha zázvorová',
        500,
        DiaryEntry.afternoonSnack,
        isFluidIntake: true,
      ),
      _SeedMealItem('Mandle přírodní', 40, DiaryEntry.afternoonSnack),
      _SeedMealItem('Losos obecný', 190, DiaryEntry.dinner),
      _SeedMealItem('Brambory vařené', 260, DiaryEntry.dinner),
      _SeedMealItem('Avokádo', 110, DiaryEntry.dinner),
    ],
    activities: [
      _SeedActivity.catalog('Jízda na kole', 70, distanceKm: 26.5),
      _SeedActivity.catalog('Jóga / protažení', 20),
    ],
  ),
  // Food & drinks only (no activity).
  _SeedDayPlan(
    daysAgo: 5,
    pureWaterMl: 1250,
    meals: [
      _SeedMealItem('Vejce slepičí', 180, DiaryEntry.breakfast),
      _SeedMealItem('Celozrnný žitný chléb', 80, DiaryEntry.breakfast),
      _SeedMealItem(
        'Kombucha zázvorová',
        300,
        DiaryEntry.morningSnack,
        isFluidIntake: true,
      ),
      _SeedMealItem('Losos obecný', 160, DiaryEntry.lunch),
      _SeedMealItem('Brambory vařené', 240, DiaryEntry.lunch),
      _SeedMealItem('Brokolice', 140, DiaryEntry.lunch),
      _SeedMealItem('Avokádo', 90, DiaryEntry.dinner),
      _SeedMealItem('Rajčata cherry', 150, DiaryEntry.dinner),
    ],
  ),
  // Days ago = 6 intentionally left empty.
  _SeedDayPlan(
    daysAgo: 7,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Ovesné vločky', 75, DiaryEntry.breakfast),
      _SeedMealItem(
        'Polotučné mléko',
        200,
        DiaryEntry.breakfast,
        isFluidIntake: true,
      ),
      _SeedMealItem('Kuřecí prsa syrová', 190, DiaryEntry.lunch),
      _SeedMealItem('Basmati rýže vařená', 220, DiaryEntry.lunch),
      _SeedMealItem('Jablko', 140, DiaryEntry.afternoonSnack),
      _SeedMealItem('Tvaroh polotučný', 200, DiaryEntry.dinner),
    ],
    activities: [
      _SeedActivity.catalog('Plavání', 40, distanceKm: 1.5),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 8,
    pureWaterMl: 1000,
    meals: [
      _SeedMealItem('Ovesné vločky', 65, DiaryEntry.breakfast),
      _SeedMealItem('Banán', 110, DiaryEntry.breakfast),
      _SeedMealItem('Kuřecí miska s quinoou', 330, DiaryEntry.lunch),
      _SeedMealItem('Řecký jogurt bílý 0%', 180, DiaryEntry.dinner),
    ],
    activities: [
      _SeedActivity.catalog('Chůze', 50, distanceKm: 4.1),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 9,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Celozrnný žitný chléb', 75, DiaryEntry.breakfast),
      _SeedMealItem('Eidam 30 %', 50, DiaryEntry.breakfast),
      _SeedMealItem('Celozrnné těstoviny vařené', 210, DiaryEntry.lunch),
      _SeedMealItem('Kuřecí prsa syrová', 150, DiaryEntry.lunch),
      _SeedMealItem('Rajčata cherry', 130, DiaryEntry.dinner),
    ],
  ),
  // Days ago = 10 intentionally left empty.
  _SeedDayPlan(
    daysAgo: 11,
    pureWaterMl: 2000,
    meals: [
      _SeedMealItem('Vejce slepičí', 150, DiaryEntry.breakfast),
      _SeedMealItem('Avokádo', 80, DiaryEntry.breakfast),
      _SeedMealItem('Hovězí zadní libové', 190, DiaryEntry.lunch),
      _SeedMealItem('Brambory vařené', 250, DiaryEntry.lunch),
      _SeedMealItem('Hořká čokoláda 70 %', 25, DiaryEntry.other),
    ],
    activities: [
      _SeedActivity.custom('Inline bruslení', 45, distanceKm: 11.2, kcal: 360),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 12,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Řecký jogurt bílý 0%', 200, DiaryEntry.breakfast),
      _SeedMealItem('Jablko', 140, DiaryEntry.morningSnack),
      _SeedMealItem('Kuřecí miska s quinoou', 340, DiaryEntry.lunch),
      _SeedMealItem('Šunka nejvyšší jakosti', 80, DiaryEntry.dinner),
      _SeedMealItem('Celozrnný žitný chléb', 80, DiaryEntry.dinner),
    ],
    activities: [
      _SeedActivity.catalog('Jóga / protažení', 45),
    ],
  ),
  // Activity-only day without logged meals.
  _SeedDayPlan(
    daysAgo: 13,
    activities: [
      _SeedActivity.catalog('Chůze', 70, distanceKm: 5.6),
    ],
  ),
  // Days ago = 14 intentionally left empty.
  _SeedDayPlan(
    daysAgo: 15,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Ovesné vločky', 75, DiaryEntry.breakfast),
      _SeedMealItem(
        'Pomerančový džus 100 %',
        250,
        DiaryEntry.breakfast,
        isFluidIntake: true,
      ),
      _SeedMealItem('Hovězí zadní libové', 200, DiaryEntry.lunch),
      _SeedMealItem('Basmati rýže vařená', 220, DiaryEntry.lunch),
      _SeedMealItem('Brokolice', 160, DiaryEntry.lunch),
      _SeedMealItem('Tvaroh polotučný', 175, DiaryEntry.dinner),
    ],
    // Over-goal expenditure day.
    activities: [
      _SeedActivity.catalog('Běh v terénu', 60, distanceKm: 9.8),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 16,
    pureWaterMl: 1250,
    meals: [
      _SeedMealItem('Tvaroh polotučný', 150, DiaryEntry.breakfast),
      _SeedMealItem('Banán', 130, DiaryEntry.breakfast),
      _SeedMealItem('Šunka nejvyšší jakosti', 70, DiaryEntry.lunch),
      _SeedMealItem('Celozrnný žitný chléb', 110, DiaryEntry.lunch),
      _SeedMealItem('Mandle přírodní', 30, DiaryEntry.afternoonSnack),
    ],
  ),
  // Days ago = 17 intentionally left empty.
  _SeedDayPlan(
    daysAgo: 18,
    pureWaterMl: 1750,
    meals: [
      _SeedMealItem('Vejce slepičí', 120, DiaryEntry.breakfast),
      _SeedMealItem('Celozrnný žitný chléb', 90, DiaryEntry.breakfast),
      _SeedMealItem('Kuřecí prsa syrová', 190, DiaryEntry.lunch),
      _SeedMealItem('Celozrnné těstoviny vařené', 240, DiaryEntry.lunch),
      _SeedMealItem('Proteinová tyčinka čokoládová', 55, DiaryEntry.afternoonSnack),
      _SeedMealItem('Rajčata cherry', 140, DiaryEntry.dinner),
    ],
    // Over-goal expenditure day.
    activities: [
      _SeedActivity.custom('Squash s kamarádem', 60, kcal: 510),
      _SeedActivity.catalog('Běh na pásu', 25, distanceKm: 3.8),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 19,
    pureWaterMl: 1000,
    meals: [
      _SeedMealItem('Kuřecí miska s quinoou', 350, DiaryEntry.lunch),
      _SeedMealItem('Avokádo', 100, DiaryEntry.dinner),
      _SeedMealItem(
        'Kefírové mléko nízkotučné',
        250,
        DiaryEntry.dinner,
        isFluidIntake: true,
      ),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 21,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Ovesné vločky', 80, DiaryEntry.breakfast),
      _SeedMealItem('Jablko', 140, DiaryEntry.morningSnack),
      _SeedMealItem('Vejce slepičí', 150, DiaryEntry.dinner),
      _SeedMealItem('Celozrnný žitný chléb', 80, DiaryEntry.dinner),
    ],
    activities: [
      _SeedActivity.catalog('Posilovna / silový trénink', 55),
    ],
  ),
  _SeedDayPlan(
    daysAgo: 24,
    pureWaterMl: 1500,
    meals: [
      _SeedMealItem('Řecký jogurt bílý 0%', 180, DiaryEntry.breakfast),
      _SeedMealItem('Banán', 120, DiaryEntry.breakfast),
      _SeedMealItem('Proteinová tyčinka čokoládová', 60, DiaryEntry.morningSnack),
      _SeedMealItem('Losos obecný', 180, DiaryEntry.lunch),
      _SeedMealItem('Brambory vařené', 230, DiaryEntry.lunch),
      _SeedMealItem('Brokolice', 130, DiaryEntry.lunch),
    ],
    activities: [
      _SeedActivity.catalog('Jízda na kole', 75, distanceKm: 28.0),
    ],
  ),
];
