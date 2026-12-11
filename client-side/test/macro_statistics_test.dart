import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/in_memory/macro_statistics.dart';
import 'package:calculate/models/in_memory/weight_history.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/preview_overview.dart' show seedOverviewPreview;
import 'package:calculate/services/diary_entry_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

UserProfile macroProfile({
  double protein = 50,
  double carbs = 150,
  double fat = 65,
}) => UserProfile(
  name: 'Test',
  age: 30,
  gender: 'M',
  weightKg: 75,
  heightCm: 160,
  dailyKcalGoal: 2000,
  dailyProteinGoal: protein,
  dailyCarbsGoal: carbs,
  dailyFatGoal: fat,
  dailyWaterGoalMl: 2000,
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'Isolated preview covers goal states, gaps, zeros and future months',
    () async {
      final database = UserDatabase.inMemory();
      addTearDown(database.close);
      await seedOverviewPreview(database);
      final data = await database.getMacroHistory('2026-01-01', '2026-09-20');
      final today = DateTime(2026, 9, 20);
      final week = MacroStatistics(
        start: DateTime(2026, 9, 14),
        end: today,
        today: today,
        recorded: data.days,
        profile: data.profile,
      );
      expect(week.summary.days.first.value(Macro.protein), week.goals.protein);
      expect(
        week.summary.days[1].value(Macro.carbs),
        lessThan(week.goals.carbs!),
      );
      expect(
        week.summary.averages[Macro.protein],
        greaterThan(week.goals.protein!),
      );
      expect(week.summary.days[3].value(Macro.protein), isNull);
      expect(week.summary.days[5].value(Macro.protein), 0);
      final year = MacroStatistics(
        start: DateTime(2026),
        end: DateTime(2026, 12, 31),
        today: today,
        recorded: data.days,
        profile: data.profile,
      ).buckets(WeightPeriod.year);
      expect(year[0].hasData, isTrue);
      expect(year[2].hasData, isFalse);
      expect(year[11].future, isTrue);
    },
  );
  test('Calendar slots cover months with 28, 29, 30 and 31 days', () {
    for (final (year, month, end) in [
      (2023, 2, 28),
      (2024, 2, 29),
      (2024, 4, 30),
      (2024, 3, 31),
    ]) {
      final stats = MacroStatistics(
        start: DateTime(year, month),
        end: DateTime(year, month, end),
        today: DateTime(year, month, 10),
        recorded: {},
        profile: null,
      );
      final groups = stats.buckets(WeightPeriod.month);
      expect(groups.map((group) => group.days.length), [
        7,
        7,
        7,
        7,
        if (end > 28) end - 28,
      ]);
      expect(groups[2].future, isTrue);
      expect(stats.summary.hasData, isFalse);
    }
  });

  test('Month and year averages use daily samples, preserving zeros and unknown values', () {
    final recorded = <String, MacroGrams>{
      '2024-01-02': (protein: 0, carbs: null, fat: 4),
      '2024-01-03': (protein: 20, carbs: 10, fat: 0),
      '2024-01-08': (protein: 40, carbs: 20, fat: 8),
      '2024-02-01': (protein: 60, carbs: 30, fat: 10),
      '2024-02-03': (protein: 100, carbs: 100, fat: 100),
    };
    MacroStatistics forRange(DateTime start, DateTime end) => MacroStatistics(
      start: start,
      end: end,
      today: DateTime(2024, 2, 2),
      recorded: recorded,
      profile: macroProfile(protein: 0, carbs: -1, fat: double.nan),
    );
    final january = forRange(DateTime(2024), DateTime(2024, 1, 31));
    final groups = january.buckets(WeightPeriod.month);
    expect(groups.first.averages[Macro.protein], 10);
    expect(groups.first.averages[Macro.carbs], 10);
    expect(groups[1].averages[Macro.protein], 40);
    expect(january.summary.averages[Macro.protein], 20);
    final year = forRange(DateTime(2024), DateTime(2024, 12, 31));
    final months = year.buckets(WeightPeriod.year);
    expect(months, hasLength(12));
    expect(months[1].averages[Macro.protein], 60);
    expect(months[2].future, isTrue);
    expect(year.summary.averages[Macro.protein], 30);
    expect(year.goals, (protein: null, carbs: null, fat: null));
    final week = forRange(
      DateTime(2024, 1, 29),
      DateTime(2024, 2, 4),
    ).buckets(WeightPeriod.week);
    expect(week, hasLength(7));
    expect(week[3].averages[Macro.fat], 10);
    expect(week[4].hasData, isFalse);
    expect(week[5].future, isTrue);
    expect(week[5].averages[Macro.protein], isNull);
  });

  test('SQLite aggregates logged quantities including drinks like the daily summary', () async {
    final database = UserDatabase.inMemory();
    addTearDown(database.close);
    final service = DiaryEntryService(userDatabase: database);
    for (final (unit, amount, fluid) in [
      ('g', '150', false),
      ('ml', '50', true),
    ]) {
      final result = await service.saveEntry(
        selectedFood: FoodSearchResult(
          id: 1,
          name: 'Test',
          source: FoodSource.custom,
          kcalPer100: 100,
          proteinPer100: 12.5,
          carbsPer100: 20,
          fatPer100: 4,
          unit: unit,
        ),
        amountText: amount,
        mealType: DiaryEntry.lunch,
        date: '2024-02-01',
        isFluidIntake: fluid,
      );
      expect(result.isValid, isTrue);
    }
    final result = await database.getMacroHistory('2024-02-01', '2024-02-02');
    final daily = await DailySummarySnapshot.loadForDate(
      userDb: database,
      dateKey: '2024-02-01',
    );
    expect(result.days, {'2024-02-01': (protein: 25.0, carbs: 40.0, fat: 8.0)});
    expect(result.days.values.single, (
      protein: daily.proteinGrams,
      carbs: daily.carbsGrams,
      fat: daily.fatGrams,
    ));
  });
}
