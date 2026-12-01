import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/food.dart';
import 'package:calculate/models/tables/water_log.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  const date1 = '2026-11-29';
  const date2 = '2026-11-30';

  late Directory tempDbDir;

  setUpAll(() async {
    tempDbDir = await Directory.systemTemp.createTemp('hydration_tracking_test_');
    await databaseFactory.setDatabasesPath(tempDbDir.path);
  });

  tearDownAll(() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    if (await tempDbDir.exists()) {
      await tempDbDir.delete(recursive: true);
    }
  });

  setUp(() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    final foodFile = File(p.join(tempDbDir.path, 'food.db'));
    final userFile = File(p.join(tempDbDir.path, 'app.db'));
    if (await foodFile.exists()) await foodFile.delete();
    if (await userFile.exists()) await userFile.delete();
  });

  tearDown(() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
  });

  Future<FoodSearchResult> seedCatalogFood({
    required int id,
    required String name,
    required String unit,
    double kcalPer100 = 47.0,
  }) async {
    final food = Food(
      id: id,
      name: name,
      unit: unit,
      kcalPer100: kcalPer100,
      proteinG: 3.3,
      carbsG: 4.8,
      sugarsG: 4.8,
      fatG: 1.5,
      saturatedFatG: 1.0,
      fibersG: 0.0,
      saltG: 0.1,
    );
    await FoodDatabase.instance.insertFood(food);
    return FoodSearchResult(
      id: id,
      name: name,
      unit: unit,
      source: FoodSource.catalog,
      kcalPer100: kcalPer100,
      proteinPer100: 3.3,
      carbsPer100: 4.8,
      sugarsPer100: 4.8,
      fatPer100: 1.5,
      saturatedFatPer100: 1.0,
      fibersPer100: 0.0,
      saltPer100: 0.1,
    );
  }

  group('Pure water tracking (single row per date)', () {
    test('multiple additions stay as one WaterLog row per date', () async {
      final db = UserDatabase.instance;

      expect(await db.adjustPureWater(date: date1, deltaMl: 100), 100.0);
      expect(await db.adjustPureWater(date: date1, deltaMl: 250), 350.0);
      expect(await db.adjustPureWater(date: date1, deltaMl: 500), 850.0);

      // Different date gets its own single row.
      expect(await db.adjustPureWater(date: date2, deltaMl: 300), 300.0);

      final rowsDate1 = await db.getWaterLogsByDate(date1);
      expect(rowsDate1.length, 1);
      expect(rowsDate1.first.amountMl, 850.0);
      expect(rowsDate1.first.isPureWater, true);
      expect(rowsDate1.first.diaryEntryId, isNull);

      final rowsDate2 = await db.getWaterLogsByDate(date2);
      expect(rowsDate2.length, 1);
      expect(rowsDate2.first.amountMl, 300.0);
    });

    test('subtracting pure water updates single row, clamps at 0, and deletes when <= 0',
        () async {
      final db = UserDatabase.instance;

      // Subtracting when empty creates no row and stays at 0.
      expect(await db.adjustPureWater(date: date1, deltaMl: -250), 0.0);
      expect(await db.getWaterLogsByDate(date1), isEmpty);

      // Add 500 ml, subtract 200 ml -> 300 ml in 1 row.
      await db.adjustPureWater(date: date1, deltaMl: 500);
      expect(await db.adjustPureWater(date: date1, deltaMl: -200), 300.0);
      var rows = await db.getWaterLogsByDate(date1);
      expect(rows.length, 1);
      expect(rows.first.amountMl, 300.0);

      // Subtract more than remaining -> clamps to 0 and removes row.
      expect(await db.adjustPureWater(date: date1, deltaMl: -500), 0.0);
      expect(await db.getWaterLogsByDate(date1), isEmpty);

      // Adding again after clamping starts fresh at 150 ml.
      expect(await db.adjustPureWater(date: date1, deltaMl: 150), 150.0);
      rows = await db.getWaterLogsByDate(date1);
      expect(rows.length, 1);
      expect(rows.first.amountMl, 150.0);
    });

    test('consolidates legacy multiple pure-water rows on the same date into one row',
        () async {
      final db = UserDatabase.instance;
      await db.insertWaterLog(WaterLog(amountMl: 200, date: date1));
      await db.insertWaterLog(WaterLog(amountMl: 300, date: date1));

      expect(await db.adjustPureWater(date: date1, deltaMl: 100), 600.0);

      final rows = await db.getWaterLogsByDate(date1);
      expect(rows.length, 1);
      expect(rows.first.amountMl, 600.0);
    });
  });

  group('Ostatní fluids linked to DiaryEntry', () {
    test(
        'tracks fluid DiaryEntry as ostatní when checked and preserves other DiaryEntry behavior',
        () async {
      final db = UserDatabase.instance;
      final service = DiaryEntryService();

      final milk = await seedCatalogFood(
        id: 1,
        name: 'Polotučné mléko',
        unit: 'ml',
        kcalPer100: 47,
      );
      final apple = await seedCatalogFood(
        id: 2,
        name: 'Jablko',
        unit: 'g',
        kcalPer100: 52,
      );

      // Milk 500 ml with fluid checkbox checked -> diary entry + linked ostatní WaterLog.
      final milkResult = await service.saveEntry(
        selectedFood: milk,
        amountText: '500',
        mealType: DiaryEntry.breakfast,
        date: date1,
        isFluidIntake: true,
      );
      expect(milkResult.isValid, true);
      final milkEntry = milkResult.entry!;
      expect(milkEntry.isFluidIntake, true);
      expect(milkEntry.kcal, closeTo(235.0, 0.01));
      expect(milkEntry.sugarsG, closeTo(24.0, 0.01));
      expect(milkEntry.saturatedFatG, closeTo(5.0, 0.01));
      expect(milkEntry.saltG, closeTo(0.5, 0.01));

      // Solid food even if isFluidIntake=true is passed -> DiaryEntryService forces false, no WaterLog.
      final appleResult = await service.saveEntry(
        selectedFood: apple,
        amountText: '150',
        mealType: DiaryEntry.morningSnack,
        date: date1,
        isFluidIntake: true,
      );
      expect(appleResult.isValid, true);
      expect(appleResult.entry!.isFluidIntake, false);
      expect(
        await db.getWaterLogByDiaryEntryId(appleResult.entry!.id!),
        isNull,
      );

      // Liquid food with checkbox unchecked -> no WaterLog row.
      final milkUnchecked = await service.saveEntry(
        selectedFood: milk,
        amountText: '200',
        mealType: DiaryEntry.dinner,
        date: date1,
        isFluidIntake: false,
      );
      expect(milkUnchecked.isValid, true);
      expect(milkUnchecked.entry!.isFluidIntake, false);
      expect(
        await db.getWaterLogByDiaryEntryId(milkUnchecked.entry!.id!),
        isNull,
      );

      // food.db is_used flag still set by insertDiaryEntry.
      expect((await FoodDatabase.instance.getFoodById(1))?.isUsed, true);
      expect((await FoodDatabase.instance.getFoodById(2))?.isUsed, true);

      // Verify linked WaterLog for checked milk.
      final linkedLog = await db.getWaterLogByDiaryEntryId(milkEntry.id!);
      expect(linkedLog, isNotNull);
      expect(linkedLog!.amountMl, 500.0);
      expect(linkedLog.isPureWater, false);
      expect(linkedLog.diaryEntryId, milkEntry.id);
      expect(linkedLog.date, date1);

      expect(await db.getOtherDrinksMlByDate(date1), 500.0);
      expect(await db.getPureWaterMlByDate(date1), 0.0);
    });

    test(
        'deleting one fluid DiaryEntry removes ONLY its corresponding WaterLog and leaves other entries & pure water intact',
        () async {
      final db = UserDatabase.instance;
      final service = DiaryEntryService();

      final milk = await seedCatalogFood(id: 1, name: 'Polotučné mléko', unit: 'ml');
      final juice = await seedCatalogFood(id: 2, name: 'Jablečný džus', unit: 'ml');

      // Add pure water (1 row).
      await db.adjustPureWater(date: date1, deltaMl: 500);
      await db.adjustPureWater(date: date1, deltaMl: 250);

      // Add two liquid food entries.
      final milkRes = await service.saveEntry(
        selectedFood: milk,
        amountText: '500',
        mealType: DiaryEntry.breakfast,
        date: date1,
        isFluidIntake: true,
      );
      final juiceRes = await service.saveEntry(
        selectedFood: juice,
        amountText: '250',
        mealType: DiaryEntry.lunch,
        date: date1,
        isFluidIntake: true,
      );

      final milkId = milkRes.entry!.id!;
      final juiceId = juiceRes.entry!.id!;

      var summary = await db.getHydrationSummaryByDate(date1);
      expect(summary.pureWaterMl, 750.0);
      expect(summary.otherDrinksMl, 750.0);
      expect(await db.getTotalWaterMlByDate(date1), 1500.0);

      // Delete only the milk DiaryEntry.
      await db.deleteDiaryEntry(milkId);

      // Only milk's WaterLog is gone; juice and pure water remain intact.
      expect(await db.getWaterLogByDiaryEntryId(milkId), isNull);
      final remainingJuiceLog = await db.getWaterLogByDiaryEntryId(juiceId);
      expect(remainingJuiceLog, isNotNull);
      expect(remainingJuiceLog!.amountMl, 250.0);

      summary = await db.getHydrationSummaryByDate(date1);
      expect(summary.pureWaterMl, 750.0);
      expect(summary.otherDrinksMl, 250.0);

      // Pure water still remains exactly 1 row.
      final allLogs = await db.getWaterLogsByDate(date1);
      final pureRows = allLogs.where((l) => l.isPureWater).toList();
      expect(pureRows.length, 1);
      expect(pureRows.first.amountMl, 750.0);

      // Remaining DiaryEntry list only has juice.
      final entries = await db.getDiaryEntriesByDate(date1);
      expect(entries.length, 1);
      expect(entries.first.id, juiceId);

      // Adjusting pure water down to 0 does not touch juice's WaterLog.
      await db.adjustPureWater(date: date1, deltaMl: -1000);
      summary = await db.getHydrationSummaryByDate(date1);
      expect(summary.pureWaterMl, 0.0);
      expect(summary.otherDrinksMl, 250.0);
    });

    test(
        'updating DiaryEntry amount, isFluidIntake checkbox, or date syncs its linked WaterLog without duplicates',
        () async {
      final db = UserDatabase.instance;
      final service = DiaryEntryService();

      final milk = await seedCatalogFood(id: 1, name: 'Polotučné mléko', unit: 'ml');

      // Start with fluid checkbox unchecked.
      final res = await service.saveEntry(
        selectedFood: milk,
        amountText: '300',
        mealType: DiaryEntry.breakfast,
        date: date1,
        isFluidIntake: false,
      );
      final entry = res.entry!;
      expect(await db.getOtherDrinksMlByDate(date1), 0.0);

      // 1. Toggle checkbox ON -> creates linked WaterLog.
      await db.updateDiaryEntry(entry.copyWith(isFluidIntake: true));
      expect(await db.getOtherDrinksMlByDate(date1), 300.0);
      expect(
        (await db.getWaterLogByDiaryEntryId(entry.id!))?.amountMl,
        300.0,
      );

      // 2. Update amount & date -> updates existing WaterLog (no duplicate row).
      await db.updateDiaryEntry(
        entry.copyWith(
          isFluidIntake: true,
          amount: 450,
          date: date2,
        ),
      );
      expect(await db.getOtherDrinksMlByDate(date1), 0.0);
      expect(await db.getOtherDrinksMlByDate(date2), 450.0);
      final logsDate2 = await db.getWaterLogsByDate(date2);
      expect(logsDate2.length, 1);
      expect(logsDate2.first.diaryEntryId, entry.id);

      // 3. Toggle checkbox OFF -> deletes linked WaterLog while preserving DiaryEntry.
      await db.updateDiaryEntry(
        entry.copyWith(
          isFluidIntake: false,
          amount: 450,
          date: date2,
        ),
      );
      expect(await db.getOtherDrinksMlByDate(date2), 0.0);
      expect(await db.getWaterLogByDiaryEntryId(entry.id!), isNull);
      final persisted = await db.getDiaryEntriesByDate(date2);
      expect(persisted.length, 1);
      expect(persisted.first.amount, 450.0);
      expect(persisted.first.isFluidIntake, false);
    });
  });

  group('Database migration v3 -> v4', () {
    test('upgrades existing v3 WaterLog and backfills liquid DiaryEntry rows with cascade delete',
        () async {
      final dbPath = await getDatabasesPath();
      final userPath = p.join(dbPath, 'app.db');

      // Manually create a v3 database with pre-existing WaterLog and DiaryEntry rows.
      final rawDb = await openDatabase(
        userPath,
        version: 3,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE UserProfile (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              server_user_id INTEGER,
              email TEXT,
              name TEXT NOT NULL,
              weight_kg REAL NOT NULL,
              height_cm REAL NOT NULL,
              age INTEGER NOT NULL,
              gender TEXT NOT NULL,
              daily_kcal_goal REAL NOT NULL,
              daily_protein_goal REAL NOT NULL,
              daily_carbs_goal REAL NOT NULL,
              daily_fat_goal REAL NOT NULL,
              daily_water_goal_ml REAL NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE CustomFood (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              ean TEXT NOT NULL DEFAULT '',
              name TEXT NOT NULL,
              unit TEXT NOT NULL DEFAULT 'g',
              kcal_per_100 REAL NOT NULL,
              protein_g REAL NOT NULL,
              carbs_g REAL NOT NULL,
              sugars_g REAL NOT NULL DEFAULT 0,
              fat_g REAL NOT NULL,
              saturated_fat_g REAL NOT NULL DEFAULT 0,
              fibers_g REAL NOT NULL DEFAULT 0,
              salt_g REAL NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE CustomMeal (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              total_portions INTEGER NOT NULL DEFAULT 1
            )
          ''');
          await db.execute('''
            CREATE TABLE CustomMealIngredient (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              meal_id INTEGER NOT NULL,
              food_id INTEGER,
              custom_food_id INTEGER,
              food_name TEXT NOT NULL,
              amount_grams REAL NOT NULL,
              kcal REAL NOT NULL,
              protein_g REAL NOT NULL,
              carbs_g REAL NOT NULL,
              fat_g REAL NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE DiaryEntry (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              food_id INTEGER NOT NULL,
              custom_food_id INTEGER,
              meal_id INTEGER,
              food_name TEXT NOT NULL,
              amount REAL NOT NULL,
              kcal REAL NOT NULL,
              protein_g REAL NOT NULL,
              carbs_g REAL NOT NULL,
              sugars_g REAL NOT NULL DEFAULT 0,
              fat_g REAL NOT NULL,
              saturated_fat_g REAL NOT NULL DEFAULT 0,
              fibers_g REAL NOT NULL DEFAULT 0,
              salt_g REAL NOT NULL DEFAULT 0,
              is_fluid_intake INTEGER NOT NULL DEFAULT 0,
              meal_type TEXT NOT NULL,
              date TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE Activity (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              kcal_per_hour_per_kg REAL NOT NULL,
              has_distance INTEGER NOT NULL DEFAULT 0
            )
          ''');
          await db.execute('''
            CREATE TABLE ActivityLog (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              activity_id INTEGER,
              activity_name TEXT NOT NULL,
              duration_minutes INTEGER NOT NULL,
              distance_km REAL,
              burned_kcal REAL NOT NULL,
              date TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE BodyMeasurement (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              date TEXT NOT NULL,
              weight_kg REAL NOT NULL,
              body_fat_percent REAL,
              muscle_mass_kg REAL
            )
          ''');
          await db.execute('''
            CREATE TABLE WaterLog (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              amount_ml REAL NOT NULL,
              date TEXT NOT NULL
            )
          ''');
        },
      );

      await rawDb.insert('WaterLog', {'amount_ml': 250.0, 'date': date1});
      final diaryId = await rawDb.insert('DiaryEntry', {
        'food_id': 1,
        'food_name': 'Mléko',
        'amount': 400.0,
        'kcal': 188.0,
        'protein_g': 13.2,
        'carbs_g': 19.2,
        'fat_g': 6.0,
        'is_fluid_intake': 1,
        'meal_type': DiaryEntry.breakfast,
        'date': date1,
      });
      await rawDb.close();

      // Reopen with UserDatabase (triggers v3 -> v4 migration).
      final db = UserDatabase.instance;
      final summary = await db.getHydrationSummaryByDate(date1);
      expect(summary.pureWaterMl, 250.0);
      expect(summary.otherDrinksMl, 400.0);

      // Deleting the migrated DiaryEntry cascades to its backfilled WaterLog row.
      await db.deleteDiaryEntry(diaryId);
      final afterDelete = await db.getHydrationSummaryByDate(date1);
      expect(afterDelete.pureWaterMl, 250.0);
      expect(afterDelete.otherDrinksMl, 0.0);

      // Pure water still consolidates into 1 row on next adjustment.
      expect(await db.adjustPureWater(date: date1, deltaMl: 150), 400.0);
      final logs = await db.getWaterLogsByDate(date1);
      expect(logs.length, 1);
      expect(logs.first.amountMl, 400.0);
      expect(logs.first.isPureWater, true);
    });
  });
}
