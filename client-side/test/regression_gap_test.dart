import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/tables/activity.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/custom_activity_screen.dart';

import 'helpers/test_database_scope.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  group('regresní výpočty', () {
    test('průměrné tempo zobrazuje celé minuty i sekundy', () {
      expect(Activity.formatAveragePace(25, 5), '5:00 min/km');
      expect(Activity.formatAveragePace(27, 5), '5:24 min/km');
    });

    test('průměrné tempo zaokrouhlí 60 sekund na další minutu', () {
      expect(Activity.formatAveragePace(30, 5.005), '6:00 min/km');
    });

    test('průměrné tempo zobrazí zástupnou hodnotu pro neplatné vstupy', () {
      expect(Activity.formatAveragePace(30, null), '--:-- min/km');
      expect(Activity.formatAveragePace(30, 0), '--:-- min/km');
      expect(Activity.formatAveragePace(30, -5), '--:-- min/km');
      expect(Activity.formatAveragePace(0, 5), '--:-- min/km');
      expect(Activity.formatAveragePace(-30, 5), '--:-- min/km');
    });

    test(
      'bazální metabolismus odpovídá nezávislému výpočtu pro muže a ženu',
      () {
        final man = UserProfile(
          name: 'Muž',
          weightKg: 80,
          heightCm: 180,
          age: 30,
          gender: 'M',
          dailyKcalGoal: 2200,
          dailyProteinGoal: 150,
          dailyCarbsGoal: 250,
          dailyFatGoal: 70,
          dailyWaterGoalMl: 2500,
        );
        final woman = UserProfile(
          name: 'Žena',
          weightKg: 60,
          heightCm: 165,
          age: 30,
          gender: 'F',
          dailyKcalGoal: 1800,
          dailyProteinGoal: 100,
          dailyCarbsGoal: 200,
          dailyFatGoal: 60,
          dailyWaterGoalMl: 2000,
        );
        expect(DailySummarySnapshot.calculateBasalMetabolism(man), 1780);
        expect(DailySummarySnapshot.calculateBasalMetabolism(woman), 1320);
      },
    );

    test('výdej aktivity zohlední profil a dobu trvání', () {
      final activity = Activity(name: 'Plavání', kcalPerHourPerKg: 7);
      // 1780 kcal/day × 7 MET × 0.75 h / 24 h = 389.375 kcal.
      expect(
        activity.calculateBurnedKcal(
          durationMinutes: 45,
          weightKg: 80,
          heightCm: 180,
          age: 30,
          gender: 'M',
        ),
        389,
      );
    });
  });

  group('izolovaná denní agregace', () {
    final scope = TestDatabaseScope('regression_summary_');
    setUp(scope.setUp);
    tearDown(scope.tearDown);

    test(
      'načte jídlo, vodu, aktivitu, makra a cíle z reálné databáze',
      () async {
        final db = UserDatabase.instance;
        const date = '2026-12-10';
        await db.insertUserProfile(
          UserProfile(
            name: 'Test',
            weightKg: 80,
            heightCm: 180,
            age: 30,
            gender: 'M',
            dailyKcalGoal: 2200,
            dailyKcalExpenditureGoal: 2600,
            dailyProteinGoal: 150,
            dailyCarbsGoal: 250,
            dailyFatGoal: 70,
            dailyWaterGoalMl: 2500,
          ),
        );
        await db.insertDiaryEntry(
          DiaryEntry(
            foodId: 0,
            foodName: 'Oběd',
            amount: 100,
            unit: 'g',
            kcal: 500,
            proteinG: 30,
            carbsG: 50,
            fatG: 20,
            date: date,
          ),
        );
        await db.insertDiaryEntry(
          DiaryEntry(
            foodId: 0,
            foodName: 'Svačina',
            amount: 125,
            kcal: 164,
            proteinG: 8.5,
            carbsG: 21.25,
            fatG: 5.5,
            date: date,
          ),
        );
        await db.insertDiaryEntry(
          DiaryEntry(
            foodId: 0,
            foodName: 'Jiný den',
            amount: 100,
            kcal: 999,
            proteinG: 90,
            carbsG: 90,
            fatG: 90,
            date: '2026-12-11',
          ),
        );
        await db.adjustPureWater(date: date, deltaMl: 600);
        await db.insertActivityLog(
          ActivityLog(
            activityName: 'Běh',
            durationMinutes: 30,
            burnedKcal: 300,
            date: date,
          ),
        );
        final summary = await DailySummarySnapshot.loadForDate(
          userDb: db,
          dateKey: date,
        );
        expect(
          summary.diaryEntries.map((entry) => entry.foodName),
          unorderedEquals(['Oběd', 'Svačina']),
        );
        expect(summary.eatenKcal, 664);
        expect(summary.proteinGrams, 38.5);
        expect(summary.carbsGrams, 71.25);
        expect(summary.fatGrams, 25.5);
        expect(summary.waterLiters, 0.6);
        expect(summary.activityKcal, 300);
        expect(summary.goalIntakeKcal, 2200);
        expect(summary.goalExpenditureKcal, 2600);
        expect(summary.basalKcal, 1780);
      },
    );
  });

  testWidgets('vlastní aktivita ignoruje druhý pokus během ukládání', (
    tester,
  ) async {
    var saves = 0;
    ActivityLog? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomActivityScreen(
          onSave: (value) async {
            saves++;
            saved = value;
            await Future<void>.delayed(const Duration(milliseconds: 100));
          },
        ),
      ),
    );
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), 'Běh');
    await tester.enterText(fields.at(1), '100');
    await tester.enterText(fields.at(2), '30');
    await tester.enterText(fields.at(3), '5');
    final button = find.byType(ElevatedButton).last;
    await tester.tap(button);
    expect(saves, 1);
    expect(tester.widget<ElevatedButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    expect(saves, 1);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
    expect(saves, 1);
    expect(saved!.activityName, 'Běh');
    expect(saved!.burnedKcal, 100);
    expect(saved!.durationMinutes, 30);
    expect(saved!.distanceKm, 5);
  });

  testWidgets(
    'vlastní aktivita odmítne prázdný název a limity energie, délky a vzdálenosti',
    (tester) async {
      var saves = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomActivityScreen(
            onSave: (_) async {
              saves++;
            },
          ),
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '10000');
      await tester.enterText(fields.at(2), '1441');
      await tester.enterText(fields.at(3), '1001');
      await tester.tap(find.byType(ElevatedButton).last);
      await tester.pump();
      expect(find.textContaining('Zadejte název'), findsOneWidget);
      expect(find.textContaining('Maximum 9999'), findsOneWidget);
      expect(find.textContaining('Maximum 1440'), findsOneWidget);
      expect(find.textContaining('Maximum 1000'), findsOneWidget);
      expect(saves, 0);
    },
  );
}
