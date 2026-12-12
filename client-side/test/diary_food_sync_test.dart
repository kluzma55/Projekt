import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/custom_meal.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/services/diary_food_sync_service.dart';
import 'package:calculate/services/food_sync_service.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/test_database_scope.dart';

UserProfile _profile() => UserProfile(
      name: 'Tester',
      age: 28,
      gender: 'M',
      weightKg: 75,
      heightCm: 178,
      dailyKcalGoal: 2200,
      dailyKcalExpenditureGoal: 2500,
      dailyProteinGoal: 120,
      dailyCarbsGoal: 250,
      dailyFatGoal: 70,
      dailyWaterGoalMl: 2500,
    );

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('DiaryFoodSyncService unit logic', () {
    test('isWithinAutoUpdateWindow enforces inclusive 7-day UTC calendar boundary', () {
      final today = DateTime(2026, 10, 29, 23, 30);

      expect(
        DiaryFoodSyncService.isWithinAutoUpdateWindow(
          entryDateKey: '2026-10-29',
          today: today,
        ),
        isTrue,
      );
      // Day 7 boundary across European DST fall-back (Oct 25, 2026).
      expect(
        DiaryFoodSyncService.isWithinAutoUpdateWindow(
          entryDateKey: '2026-10-22',
          today: today,
        ),
        isTrue,
      );
      // Day 8 falls outside the 7-day automatic update window.
      expect(
        DiaryFoodSyncService.isWithinAutoUpdateWindow(
          entryDateKey: '2026-10-21',
          today: today,
        ),
        isFalse,
      );
      expect(
        DiaryFoodSyncService.isWithinAutoUpdateWindow(
          entryDateKey: 'invalid-date',
          today: today,
        ),
        isFalse,
      );
    });

    test('differsEntryFromSource and applySourceToEntry handle tolerance and ml->g transition', () {
      final entry = DiaryEntry(
        id: 1,
        foodId: 0,
        customFoodId: 10,
        foodName: 'Domácí shake',
        amount: 250,
        unit: 'ml',
        kcal: 200,
        proteinG: 20,
        carbsG: 15,
        sugarsG: 5,
        fatG: 5,
        saturatedFatG: 1,
        fibersG: 2,
        saltG: 0.5,
        isFluidIntake: true,
        mealType: DiaryEntry.afternoonSnack,
        date: '2026-10-29',
      );

      const matching = FoodSearchResult(
        id: 10,
        name: 'Domácí shake',
        source: FoodSource.custom,
        kcalPer100: 80.02,
        proteinPer100: 8.0,
        carbsPer100: 6.0,
        sugarsPer100: 2.0,
        fatPer100: 2.0,
        saturatedFatPer100: 0.4,
        fibersPer100: 0.8,
        saltPer100: 0.2,
        unit: 'ml',
      );
      expect(
        DiaryFoodSyncService.differsEntryFromSource(entry, matching),
        isFalse,
      );

      const updatedSolid = FoodSearchResult(
        id: 10,
        name: 'Domácí pudink',
        source: FoodSource.custom,
        kcalPer100: 120.0,
        proteinPer100: 10.0,
        carbsPer100: 14.0,
        sugarsPer100: 6.0,
        fatPer100: 2.4,
        saturatedFatPer100: 1.0,
        fibersPer100: 1.2,
        saltPer100: 0.4,
        unit: 'g',
      );
      expect(
        DiaryFoodSyncService.differsEntryFromSource(entry, updatedSolid),
        isTrue,
      );

      final applied = DiaryFoodSyncService.applySourceToEntry(
        entry,
        updatedSolid,
      );
      expect(applied.foodName, 'Domácí pudink');
      expect(applied.unit, 'g');
      expect(applied.amount, 250);
      expect(applied.kcal, closeTo(300.0, 0.001));
      expect(applied.proteinG, closeTo(25.0, 0.001));
      expect(applied.sugarsG, closeTo(15.0, 0.001));
      expect(applied.isFluidIntake, isFalse);
    });
  });

  group('Real SQLite app.db + food.db integration', () {
    final dbScope = TestDatabaseScope('diary_food_sync_sqlite_');

    setUp(dbScope.setUp);
    tearDown(dbScope.tearDown);

    test(
      'auto-updates <= 7 day entries across CustomFood, CustomMeal, and FoodSyncService delta while flagging > 7 day entries',
      () async {
        final userDb = UserDatabase.instance;
        final foodDb = FoodDatabase.instance;
        await userDb.insertUserProfile(_profile());

        final rawFoodDb = await foodDb.database;
        final foodSync = FoodSyncService(rawFoodDb);
        await foodSync.importFromSnapshot('test/fixtures/snapshot_1.db.gz');
        // Mark catalog ID 3 ("Plnotučné mléko") used so delta_1_2 soft-deletes it.
        await rawFoodDb.update('Food', {'is_used': 1}, where: 'id = 3');

        final customDrinkId = await userDb.insertCustomFood(
          const CustomFood(
            name: 'Domácí limonáda',
            unit: 'ml',
            kcalPer100: 40,
            proteinG: 0,
            carbsG: 10,
            sugarsG: 9,
            fatG: 0,
          ),
        );
        final deletedCustomId = await userDb.insertCustomFood(
          const CustomFood(
            name: 'Smazaná tyčinka',
            unit: 'g',
            kcalPer100: 400,
            proteinG: 20,
            carbsG: 40,
            fatG: 15,
          ),
        );

        final mealId = await userDb.insertCustomMeal(
          const CustomMeal(name: 'Můj recept', unit: 'g'),
          const [
            CustomMealIngredient(
              mealId: 0,
              foodId: 1,
              foodName: 'Kuřecí prsa',
              amountGrams: 100,
              kcal: 110,
              proteinG: 23,
              carbsG: 0,
              fatG: 1.5,
            ),
            CustomMealIngredient(
              mealId: 0,
              foodId: 2,
              foodName: 'Ovesné vločky',
              amountGrams: 100,
              kcal: 90,
              proteinG: 3,
              carbsG: 16,
              fatG: 1.5,
            ),
          ],
        );

        final today = DateTime(2026, 10, 29);
        const day0Key = '2026-10-29';
        const day7Key = '2026-10-22';
        const day8Key = '2026-10-21';

        Future<void> seedDay(String dateKey) async {
          await userDb.insertDiaryEntry(
            DiaryEntry(
              foodId: 0,
              customFoodId: customDrinkId,
              foodName: 'Domácí limonáda',
              amount: 200,
              unit: 'ml',
              kcal: 80,
              proteinG: 0,
              carbsG: 20,
              sugarsG: 18,
              fatG: 0,
              isFluidIntake: true,
              mealType: DiaryEntry.breakfast,
              date: dateKey,
            ),
          );
          await userDb.insertDiaryEntry(
            DiaryEntry(
              foodId: 0,
              mealId: mealId,
              foodName: 'Můj recept',
              amount: 200,
              unit: 'g',
              kcal: 200,
              proteinG: 26,
              carbsG: 16,
              fatG: 3,
              mealType: DiaryEntry.lunch,
              date: dateKey,
            ),
          );
          await userDb.insertDiaryEntry(
            DiaryEntry(
              foodId: 1,
              foodName: 'Kuřecí prsa',
              amount: 100,
              unit: 'g',
              kcal: 110,
              proteinG: 23,
              carbsG: 0,
              sugarsG: 0,
              fatG: 1.5,
              saturatedFatG: 0.4,
              fibersG: 0,
              saltG: 0.1,
              mealType: DiaryEntry.dinner,
              date: dateKey,
            ),
          );
        }

        await seedDay(day0Key);
        await seedDay(day7Key);
        await seedDay(day8Key);
        await userDb.insertDiaryEntry(
          DiaryEntry(
            foodId: 0,
            customFoodId: deletedCustomId,
            foodName: 'Smazaná tyčinka',
            amount: 50,
            unit: 'g',
            kcal: 200,
            proteinG: 10,
            carbsG: 20,
            fatG: 7.5,
            mealType: DiaryEntry.afternoonSnack,
            date: day8Key,
          ),
        );
        await userDb.insertDiaryEntry(
          DiaryEntry(
            foodId: 3,
            foodName: 'Plnotučné mléko',
            amount: 100,
            unit: 'ml',
            kcal: 64,
            proteinG: 3.3,
            carbsG: 4.8,
            fatG: 3.5,
            mealType: DiaryEntry.afternoonSnack,
            date: day8Key,
          ),
        );

        // Now mutate sources across CustomFood, CustomMeal, and catalog Food.
        await userDb.updateCustomFood(
          CustomFood(
            id: customDrinkId,
            name: 'Domácí krém',
            unit: 'g',
            kcalPer100: 150,
            proteinG: 4,
            carbsG: 25,
            sugarsG: 15,
            fatG: 3,
          ),
        );
        await userDb.deleteCustomFood(deletedCustomId);
        await userDb.updateCustomMeal(
          CustomMeal(id: mealId, name: 'Můj nový recept', unit: 'g'),
          const [
            CustomMealIngredient(
              mealId: 0,
              foodId: 1,
              foodName: 'Kuřecí prsa',
              amountGrams: 100,
              kcal: 200,
              proteinG: 30,
              carbsG: 0,
              fatG: 8,
            ),
            CustomMealIngredient(
              mealId: 0,
              foodId: 2,
              foodName: 'Ovesné vločky',
              amountGrams: 100,
              kcal: 100,
              proteinG: 4,
              carbsG: 18,
              fatG: 2,
            ),
          ],
        );
        // Apply food.db delta: ID 1 -> 115 kcal / 25 g protein; ID 3 -> soft-deleted.
        await foodSync.applyDelta('test/fixtures/delta_1_2.json');

        // Loading Day 0 and Day 7 auto-updates all 3 changed entries + drops fluid log for ml->g.
        final day0Snapshot = await DailySummarySnapshot.loadForDate(
          userDb: userDb,
          foodDb: foodDb,
          dateKey: day0Key,
          today: today,
        );
        expect(day0Snapshot.otherDrinksLiters, 0.0);
        expect(day0Snapshot.eatenKcal, closeTo(300 + 300 + 115, 0.1));
        expect(
          await DiaryFoodSyncService.detectOutdatedEntries(
            entries: day0Snapshot.diaryEntries,
            userDb: userDb,
            foodDb: foodDb,
            today: today,
          ),
          isEmpty,
        );

        final day7Snapshot = await DailySummarySnapshot.loadForDate(
          userDb: userDb,
          foodDb: foodDb,
          dateKey: day7Key,
          today: today,
        );
        expect(day7Snapshot.otherDrinksLiters, 0.0);
        expect(day7Snapshot.eatenKcal, closeTo(300 + 300 + 115, 0.1));
        expect(
          await DiaryFoodSyncService.detectOutdatedEntries(
            entries: day7Snapshot.diaryEntries,
            userDb: userDb,
            foodDb: foodDb,
            today: today,
          ),
          isEmpty,
        );

        // Day 8 does NOT auto-update, preserves fluid log, and raises warnings on all 5 outdated/deleted entries.
        final day8Snapshot = await DailySummarySnapshot.loadForDate(
          userDb: userDb,
          foodDb: foodDb,
          dateKey: day8Key,
          today: today,
        );
        expect(day8Snapshot.otherDrinksLiters, closeTo(0.2, 0.001));
        expect(day8Snapshot.eatenKcal, closeTo(80 + 200 + 110 + 200 + 64, 0.1));

        final day8Warnings = await DiaryFoodSyncService.detectOutdatedEntries(
          entries: day8Snapshot.diaryEntries,
          userDb: userDb,
          foodDb: foodDb,
          today: today,
        );
        expect(day8Warnings.length, 5);
        final byName = {
          for (final c in day8Warnings.values) c.entry.foodName: c,
        };
        expect(byName['Domácí limonáda']?.hasSourceChanged, isTrue);
        expect(byName['Můj recept']?.hasSourceChanged, isTrue);
        expect(byName['Kuřecí prsa']?.hasSourceChanged, isTrue);
        expect(byName['Smazaná tyčinka']?.isSourceMissing, isTrue);
        expect(byName['Plnotučné mléko']?.isSourceMissing, isTrue);

        // Syncing range via DiaryFoodSyncService.syncRecentDays keeps overview history accurate too.
        const day2Key = '2026-10-27';
        await seedDay(day2Key);
        await DiaryFoodSyncService.syncRecentDays(
          userDb: userDb,
          foodDb: foodDb,
          today: today,
        );
        final energy = await userDb.getEnergyHistory(day2Key, day0Key);
        final macros = await userDb.getMacroHistory(day2Key, day0Key);
        final hydration = await userDb.getHydrationHistory(day2Key, day0Key);
        expect(energy.intake[day2Key], closeTo(300 + 300 + 115, 0.1));
        expect(macros.days[day2Key]!.protein, closeTo(8 + 34 + 25, 0.1));
        expect(hydration.days[day2Key]?.otherDrinksMl ?? 0.0, 0.0);
      },
    );
  });

  Future<void> waitForCondition(
    WidgetTester tester,
    bool Function() condition,
  ) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (condition()) return;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    expect(condition(), isTrue);
  }

  testWidgets(
    'OverviewScreen auto-updates <= 7 day entries before rendering statistics',
    (tester) async {
      final userDb = UserDatabase.inMemory();
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.runAsync(userDb.close);
      });

      final today = DateTime(2026, 10, 29);
      const entryDate = '2026-10-27'; // Tuesday (index 1 in week)

      late int customFoodId;
      late int entryId;
      await tester.runAsync(() async {
        await userDb.insertUserProfile(_profile());
        customFoodId = await userDb.insertCustomFood(
          const CustomFood(
            name: 'Původní koktejl',
            unit: 'ml',
            kcalPer100: 50,
            proteinG: 2,
            carbsG: 10,
            fatG: 0,
          ),
        );
        entryId = await userDb.insertDiaryEntry(
          DiaryEntry(
            foodId: 0,
            customFoodId: customFoodId,
            foodName: 'Původní koktejl',
            amount: 200,
            unit: 'ml',
            kcal: 100,
            proteinG: 4,
            carbsG: 20,
            fatG: 0,
            isFluidIntake: true,
            mealType: DiaryEntry.breakfast,
            date: entryDate,
          ),
        );
        await userDb.updateCustomFood(
          CustomFood(
            id: customFoodId,
            name: 'Upravený koktejl',
            unit: 'g',
            kcalPer100: 180,
            proteinG: 12,
            carbsG: 20,
            fatG: 5,
          ),
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: OverviewScreen(
            userDatabase: userDb,
            currentDateProvider: () => today,
          ),
        ),
      );
      await waitForCondition(
        tester,
        () => find.byType(LinearProgressIndicator).evaluate().isEmpty,
      );

      final energyHeader = find.text('Kalorický příjem a výdej');
      await tester.ensureVisible(energyHeader);
      await tester.tap(energyHeader);
      await tester.pump(const Duration(milliseconds: 300));
      await waitForCondition(
        tester,
        () => find.byType(PairedBarChart).evaluate().isNotEmpty,
      );

      final chart = tester.widget<PairedBarChart>(find.byType(PairedBarChart));
      expect(chart.groups[1].first, closeTo(360, 0.1));

      late List<DiaryEntry> entriesAfterSync;
      await tester.runAsync(() async {
        entriesAfterSync = await userDb.getDiaryEntriesByDate(entryDate);
      });
      final updated = entriesAfterSync.firstWhere((e) => e.id == entryId);
      expect(updated.foodName, 'Upravený koktejl');
      expect(updated.unit, 'g');
      expect(updated.kcal, closeTo(360, 0.1));
      expect(updated.isFluidIntake, isFalse);
    },
  );
}
