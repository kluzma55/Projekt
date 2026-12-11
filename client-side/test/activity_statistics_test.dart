import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/activity_statistics.dart';
import 'package:calculate/models/in_memory/energy_statistics.dart';
import 'package:calculate/models/in_memory/weight_history.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/preview_overview.dart' show seedOverviewPreview;
import 'package:calculate/widgets/overview_activity_section.dart'
    show formatActivityMinutes;
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

UserProfile activityProfile({double goal = 2500, int age = 30}) => UserProfile(
  name: 'Test',
  age: age,
  gender: 'F',
  weightKg: 70,
  heightCm: 170,
  dailyKcalGoal: 2000,
  dailyKcalExpenditureGoal: goal,
  dailyProteinGoal: 100,
  dailyCarbsGoal: 200,
  dailyFatGoal: 60,
  dailyWaterGoalMl: 2000,
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'SQLite counts custom and catalog entries once, matching the daily sum',
    () async {
      final db = UserDatabase.inMemory();
      addTearDown(db.close);
      final catalog = (await db.getAllActivities()).first;
      await db.insertUserProfile(activityProfile());
      const date = '2024-02-01';
      await db.logCatalogActivity(
        activity: catalog,
        durationMinutes: 45,
        date: date,
      );
      final custom = ActivityLog(
        activityName: 'Custom',
        durationMinutes: 30,
        burnedKcal: 125.5,
        date: date,
      );
      final id = await db.insertActivityLog(custom);
      Future<ActivityDayTotals> totals() async =>
          (await db.getActivityHistory(date, '2024-02-29')).days[date]!;
      expect((await totals()).count, 2);
      expect((await totals()).minutes, 75);
      expect((await totals()).kcal, await db.getTotalBurnedKcalByDate(date));
      await db.updateActivityLog(
        custom.copyWith(id: id, burnedKcal: 180, durationMinutes: 60),
      );
      expect((await totals()).minutes, 105);
      await db.deleteActivityLog(id);
      expect((await totals()).count, 1);
      expect((await totals()).minutes, 45);
    },
  );

  test(
    'Period totals and means preserve genuine zero, gaps and incomplete time',
    () {
      const recorded = <String, ActivityDayTotals>{
        '2024-01-02': (count: 2, minutes: 45, timedCount: 1, kcal: 400.25),
        '2024-01-03': (count: 1, minutes: 0, timedCount: 1, kcal: 0),
        '2024-01-08': (count: 1, minutes: 210, timedCount: 1, kcal: 500.5),
        '2024-02-01': (count: 1, minutes: null, timedCount: 0, kcal: 250),
        '2024-02-03': (count: 1, minutes: 15, timedCount: 1, kcal: 100),
      };
      ActivityStatistics stats(DateTime start, DateTime end) =>
          ActivityStatistics(
            start: start,
            end: end,
            today: DateTime(2024, 2, 2),
            recorded: recorded,
            profile: null,
          );
      final week = stats(
        DateTime(2024),
        DateTime(2024, 1, 7),
      ).buckets(WeightPeriod.week);
      expect(week[0].averageKcal, isNull);
      expect(week[2].averageKcal, 0);
      expect(week[2].totalMinutes, 0);
      final month = stats(DateTime(2024), DateTime(2024, 1, 31));
      expect(month.buckets(WeightPeriod.month).first.averageKcal, 200.125);
      expect(month.summary.averageKcal, 900.75 / 3);
      expect(month.summary.totalMinutes, 255);
      expect(month.summary.durationIncomplete, isTrue);
      final year = stats(DateTime(2024), DateTime(2024, 12, 31));
      final months = year.buckets(WeightPeriod.year);
      expect(months, hasLength(12));
      expect(months[1].totalMinutes, isNull);
      expect(months[2].future, isTrue);
      expect(year.summary.activityCount, 5);
      expect(year.summary.totalKcal, 1150.75);
      expect(year.summary.averageKcal, 1150.75 / 4);
      expect([25, 60, 255, 11940].map(formatActivityMinutes), [
        '25 min',
        '1 h',
        '4 h 15 min',
        '199 h',
      ]);
    },
  );

  test(
    'Month lengths and positive goal derived from the shared basal estimate',
    () {
      const goal = 2500.0;
      final profile = activityProfile(goal: goal);
      final basal = EnergyStatistics.basalEstimate(profile)!;
      for (final (year, month, day, expected) in [
        (2023, 2, 28, 4),
        (2024, 2, 29, 5),
        (2024, 4, 30, 5),
        (2024, 5, 31, 5),
      ]) {
        final stats = ActivityStatistics(
          start: DateTime(year, month),
          end: DateTime(year, month, day),
          today: DateTime(year, month, day),
          recorded: {},
          profile: profile,
        );
        final groups = stats.buckets(WeightPeriod.month);
        expect(groups, hasLength(expected));
        expect(groups.last.end.day, day);
        expect(stats.goal, goal - basal);
        expect(stats.summary.totalKcal, isNull);
      }
      for (final invalid in [
        null,
        activityProfile(goal: basal),
        activityProfile(goal: basal - 1),
        activityProfile(age: 0),
      ]) {
        expect(
          ActivityStatistics(
            start: DateTime(2024),
            end: DateTime(2024),
            today: DateTime(2024),
            recorded: {},
            profile: invalid,
          ).goal,
          isNull,
        );
      }
    },
  );

  test('Hydration density adds evenly spaced ticks from zero', () {
    expect(BarChartScale([2000], dense: true).ticks, [
      0,
      500,
      1000,
      1500,
      2000,
    ]);
    expect(BarChartScale([2000]).ticks, [0, 1000, 2000]);
    final ticks = BarChartScale([3650], dense: true).ticks;
    expect(ticks.length, inInclusiveRange(5, 6));
    expect(ticks.last, greaterThanOrEqualTo(3650));
    expect(
      ticks.indexed.skip(1).map((tick) => tick.$2 - ticks[tick.$1 - 1]).toSet(),
      hasLength(1),
    );
  });

  test(
    'Preview supplies both activity sources and an unavailable goal scenario',
    () async {
      final db = UserDatabase.inMemory();
      addTearDown(db.close);
      await seedOverviewPreview(db, scenario: 'activity-no-goal');
      final data = await db.getActivityHistory('2026-01-01', '2026-09-20');
      final stats = ActivityStatistics(
        start: DateTime(2026),
        end: DateTime(2026, 12, 31),
        today: DateTime(2026, 9, 20),
        recorded: data.days,
        profile: data.profile,
      );
      expect(stats.goal, isNull);
      expect(stats.summary.totalMinutes, greaterThan(8000));
      expect(data.days['2026-09-19']!.kcal, 0);
      expect(
        (await db.getActivityLogsByDate('2026-09-14'))
            .map((log) => log.isCustomActivity),
        containsAll([true, false]),
      );
    },
  );
}
