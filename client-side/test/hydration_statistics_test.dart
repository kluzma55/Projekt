import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/in_memory/hydration_statistics.dart';
import 'package:calculate/models/in_memory/weight_history.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/water_log.dart';
import 'package:calculate/preview_overview.dart' show seedOverviewPreview;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'Uses the same days for water, other drinks and totals across periods',
    () {
      final data = <String, HydrationAmounts>{
        '2024-01-01': (pureWaterMl: 1000.25, otherDrinksMl: 0),
        '2024-01-03': (pureWaterMl: 0, otherDrinksMl: 500.25),
        '2024-01-08': (pureWaterMl: 0, otherDrinksMl: 0),
        '2024-02-01': (pureWaterMl: 1000.5, otherDrinksMl: 1000.5),
        '2024-02-04': (pureWaterMl: 9999, otherDrinksMl: 9999),
      };
      HydrationStatistics range(DateTime start, DateTime end) =>
          HydrationStatistics(
            start: start,
            end: end,
            today: DateTime(2024, 2, 2),
            recorded: data,
            goalMl: 2000,
          );
      final january = range(DateTime(2024), DateTime(2024, 1, 31));
      final weeks = january.buckets(WeightPeriod.month);
      expect(weeks.first.waterMl, 500.125);
      expect(weeks.first.otherMl, 250.125);
      expect(weeks.first.totalMl, 750.25);
      expect(weeks[1].totalMl, 0);
      expect(weeks[2].totalMl, isNull);
      expect(january.summary.totalMl, closeTo(1500.5 / 3, .00001));
      final year = range(DateTime(2024), DateTime(2024, 12, 31));
      final months = year.buckets(WeightPeriod.year);
      expect(months, hasLength(12));
      expect(months[1].totalMl, 2001);
      expect(months[2].future, isTrue);
      expect(year.summary.totalMl, 3501.5 / 4);
      final week = range(
        DateTime(2024, 1, 29),
        DateTime(2024, 2, 4),
      ).buckets(WeightPeriod.week);
      expect(week, hasLength(7));
      expect(week[3].totalMl, 2001);
      expect(week[4].totalMl, isNull);
      expect(week[5].future, isTrue);
      expect(week.last.totalMl, isNull);
    },
  );

  test('Covers 28 to 31 days and rejects invalid goals', () {
    for (final (year, month, end, goal) in <(int, int, int, double?)>[
      (2023, 2, 28, null),
      (2024, 2, 29, 0),
      (2024, 4, 30, -1),
      (2024, 3, 31, double.nan),
    ]) {
      final stats = HydrationStatistics(
        start: DateTime(year, month),
        end: DateTime(year, month, end),
        today: DateTime(year, month, 5),
        recorded: {},
        goalMl: goal,
      );
      expect(
        stats.buckets(WeightPeriod.month).map((bucket) => bucket.days.length),
        [7, 7, 7, 7, if (end > 28) end - 28],
      );
      expect(stats.goalMl, isNull);
      expect(stats.summary.totalMl, isNull);
    }
  });

  test('SQLite reads each linked drink once, like the daily summary', () async {
    final db = UserDatabase.inMemory();
    addTearDown(db.close);
    const date = '2024-02-01';
    await db.adjustPureWater(date: date, deltaMl: 300);
    final drink = DiaryEntry(
      foodId: 0,
      foodName: 'Test',
      amount: 125.5,
      unit: 'ml',
      isFluidIntake: true,
      kcal: 0,
      proteinG: 0,
      carbsG: 0,
      fatG: 0,
      date: date,
    );
    final id = await db.insertDiaryEntry(drink);
    final data = await db.getHydrationHistory(date, '2024-02-02');
    final daily = await DailySummarySnapshot.loadForDate(
      userDb: db,
      dateKey: date,
    );
    expect(data.days, {date: (pureWaterMl: 300.0, otherDrinksMl: 125.5)});
    expect(data.days[date], await db.getHydrationSummaryByDate(date));
    expect(data.days[date]!.otherDrinksMl, daily.otherDrinksLiters * 1000);
    expect(data.goalMl, isNull);
    await db.updateDiaryEntry(drink.copyWith(id: id, amount: 250));
    expect(
      (await db.getHydrationHistory(date, date)).days[date]!.otherDrinksMl,
      250,
    );
    await db.deleteDiaryEntry(id);
    expect(
      (await db.getHydrationHistory(date, date)).days[date]!.otherDrinksMl,
      0,
    );
    await db.adjustPureWater(date: date, deltaMl: -300);
    expect((await db.getHydrationHistory(date, date)).days, isEmpty);
    await db.insertWaterLog(WaterLog(amountMl: 0, date: date));
    expect(
      (await db.getHydrationHistory(date, date)).days[date]!.pureWaterMl,
      0,
    );
  });

  test(
    'Preview has target, over-target, zero, empty and multiple calendar months',
    () async {
      final db = UserDatabase.inMemory();
      addTearDown(db.close);
      await seedOverviewPreview(db);
      final data = await db.getHydrationHistory('2026-01-01', '2026-09-20');
      expect(data.goalMl, 2000);
      expect(data.days['2026-09-16'], (
        pureWaterMl: 1500.0,
        otherDrinksMl: 500.0,
      ));
      expect(data.days['2026-09-17'], isNull);
      expect(data.days['2026-09-19']!.pureWaterMl, 0);
      expect(data.days['2026-09-18']!.pureWaterMl, greaterThan(2000));
      expect(
        data.days.keys.map((date) => date.substring(0, 7)).toSet().length,
        greaterThan(1),
      );
    },
  );
}
