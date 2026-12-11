import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/in_memory/energy_statistics.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/preview_overview.dart' show seedOverviewPreview;
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test(
    'Seven-day sections keep daily samples and the weighted month summary',
    () {
      for (final (year, month, end) in [
        (2023, 2, 28),
        (2024, 2, 29),
        (2024, 4, 30),
        (2024, 3, 31),
      ]) {
        final stats = EnergyStatistics(
          start: DateTime(year, month),
          end: DateTime(year, month, end),
          today: DateTime(year, month, 9),
          intake: {
            '$year-${month.toString().padLeft(2, '0')}-01': 0,
            '$year-${month.toString().padLeft(2, '0')}-07': 1000,
            '$year-${month.toString().padLeft(2, '0')}-08': 3000,
          },
          activity: {'$year-${month.toString().padLeft(2, '0')}-09': 100},
          profile: profile(),
        );
        final sections = stats.sevenDayBuckets;
        expect(sections.map((bucket) => bucket.days.length), [
          7,
          7,
          7,
          7,
          if (end > 28) end - 28,
        ]);
        expect(
          sections.expand((bucket) => bucket.days).map((day) => day.date.day),
          List.generate(end, (index) => index + 1),
        );
        expect(sections[0].summary.intake.value, 500);
        expect(sections[0].days.first.intake, 0);
        expect(sections[0].days[1].intake, isNull);
        expect(sections[1].summary.intake.value, 3000);
        expect(sections[1].summary.expenditure.value, 1655);
        expect(sections[1].summary.balance.value, 1395);
        expect(sections[1].days[2].future, isTrue);
        expect(sections[2].future, isTrue);
        expect(sections[2].summary.hasData, isFalse);
        expect(stats.summary.intake.value, closeTo(4000 / 3, .00001));
        expect(stats.summary.balance.value, closeTo(-815 / 3, .00001));
      }
    },
  );

  test(
    'Isolated preview data exposes missing days, goals and all balance signs',
    () async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      for (final (scenario, expenditureGoal) in [
        ('', 2500),
        ('equal', 1950),
        ('close', 1954),
        ('empty', 2500),
      ]) {
        final db = UserDatabase.inMemory();
        try {
          await seedOverviewPreview(db, scenario: scenario);
          final result = await db.getEnergyHistory('2026-01-01', '2026-09-20');
          final stats = EnergyStatistics(
            start: DateTime(2026, 9, 14),
            end: DateTime(2026, 9, 20),
            today: DateTime(2026, 9, 20),
            intake: result.intake,
            activity: result.activity,
            profile: result.profile,
          );
          expect(await db.getAllBodyMeasurements(), hasLength(10));
          expect(stats.expenditureGoal, expenditureGoal);
          if (scenario == 'empty') {
            expect(stats.summary.hasData, isFalse);
          } else {
            expect(
              result.intake.keys
                  .map((date) => date.substring(0, 7))
                  .toSet()
                  .length,
              greaterThan(1),
            );
            expect(stats.days[1].intake, stats.intakeGoal);
            expect(stats.days[1].expenditure, 2500);
            expect(stats.days[3].intake, isNull);
            expect(stats.days[4].activity, isNull);
            expect(stats.days[5].intake, 0);
            expect(stats.days.first.balance, greaterThan(0));
            expect(stats.days[1].balance, lessThan(0));
            expect(stats.days[2].balance, 0);
            expect(stats.summary.intake.value, greaterThan(stats.intakeGoal!));
          }
        } finally {
          await db.close();
        }
      }
    },
  );

  test('Daily totals preserve missing and zero values and balance only paired days', () {
    final stats = EnergyStatistics(
      start: DateTime(2024, 2, 26),
      end: DateTime(2024, 3, 3),
      today: DateTime(2024, 3, 1),
      intake: {
        '2024-02-26': 1605,
        '2024-02-27': 1905,
        '2024-02-28': 0,
        '2024-03-03': 9999,
      },
      activity: {'2024-02-28': 0, '2024-02-29': 300, '2024-03-03': 100},
      profile: profile(),
    );
    expect(stats.days, hasLength(7));
    expect(stats.days.map((day) => day.balance), [
      0,
      300,
      -1605,
      null,
      null,
      null,
      null,
    ]);
    expect(stats.days[2].intake, 0);
    expect(stats.days[2].activity, 0);
    expect(stats.days[3].intake, isNull);
    expect(stats.days[3].expenditure, 1905);
    expect(stats.days[4].expenditure, isNull);
    expect(stats.days[5].future, isTrue);
    expect(stats.days.last.expenditure, isNull);
    expect(stats.summary.intake.days, 3);
    expect(stats.summary.expenditure.days, 4);
    expect(stats.summary.basalOnlyDays, 2);
    expect(stats.summary.balance.days, 3);
    expect(stats.summary.balance.value, -435);
    expect(
      stats.summary.balance.value,
      isNot(stats.summary.intake.value! - stats.summary.expenditure.value!),
    );
  });

  test(
    'Monthly buckets and the yearly average use available daily samples',
    () {
      final stats = EnergyStatistics(
        start: DateTime(2024),
        end: DateTime(2024, 12, 31),
        today: DateTime(2024, 2, 29),
        intake: {
          '2024-01-03': 1000,
          '2024-02-01': 2000,
          '2024-02-29': 3000,
          '2024-04-04': 12345,
        },
        activity: {},
        profile: null,
      );
      final months = stats.monthlyBuckets;
      expect(months, hasLength(12));
      expect(
        months.map((month) => month.date.month),
        List.generate(12, (i) => i + 1),
      );
      expect(months[0].summary.intake.value, 1000);
      expect(months[1].summary.intake.value, 2500);
      expect(months[1].summary.intake.days, 2);
      expect(months[3].future, isTrue);
      expect(months[3].summary.intake.value, isNull);
      expect(stats.summary.intake.value, 2000);
      expect(stats.summary.expenditure.value, isNull);
      expect(stats.summary.balance.value, isNull);
    },
  );

  test('Invalid goals and missing basal data never fabricate a total', () {
    final stats = EnergyStatistics(
      start: DateTime(2024, 2, 29),
      end: DateTime(2024, 2, 29),
      today: DateTime(2024, 2, 29),
      intake: {},
      activity: {'2024-02-29': 220},
      profile: profile(age: 0, intakeGoal: 0, expenditureGoal: double.nan),
    );
    expect(stats.intakeGoal, isNull);
    expect(stats.expenditureGoal, isNull);
    expect(stats.summary.activity.value, 220);
    expect(stats.summary.expenditure.value, isNull);
    expect(BarChartScale([1500, 2000]).maximum, greaterThanOrEqualTo(2000));
    expect(BarChartScale([1500, 4000]).maximum, greaterThanOrEqualTo(4000));
    expect(BarChartScale([]).maximum, greaterThan(0));
  });

  test('SQLite range totals agree with the existing daily summary', () async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = UserDatabase.inMemory();
    addTearDown(db.close);
    await db.insertUserProfile(profile());
    for (final (date, kcal) in [
      ('2024-02-26', 200.25),
      ('2024-02-26', 600.5),
      ('2024-02-28', 0.0),
      ('2024-03-01', 900.0),
    ]) {
      await db.insertDiaryEntry(
        DiaryEntry(
          foodId: 0,
          foodName: 'Test',
          amount: 100,
          kcal: kcal,
          proteinG: 0,
          carbsG: 0,
          fatG: 0,
          date: date,
        ),
      );
    }
    for (final kcal in [100.5, 25.0]) {
      await db.insertActivityLog(
        ActivityLog(activityName: 'Test', burnedKcal: kcal, date: '2024-02-26'),
      );
    }
    final result = await db.getEnergyHistory('2024-02-26', '2024-02-29');
    final stats = EnergyStatistics(
      start: DateTime(2024, 2, 26),
      end: DateTime(2024, 2, 29),
      today: DateTime(2024, 2, 29),
      intake: result.intake,
      activity: result.activity,
      profile: result.profile,
    );
    final daily = await DailySummarySnapshot.loadForDate(
      userDb: db,
      dateKey: '2024-02-26',
    );
    expect(result.intake, {'2024-02-26': 800.75, '2024-02-28': 0});
    expect(result.activity, {'2024-02-26': 125.5});
    expect(stats.days.first.intake, daily.eatenKcal);
    expect(stats.days.first.expenditure, daily.basalKcal + daily.activityKcal);
  });
}

UserProfile profile({
  int age = 30,
  double intakeGoal = 2000,
  double expenditureGoal = 2500,
}) => UserProfile(
  name: 'Test',
  age: age,
  gender: 'M',
  weightKg: 75,
  heightCm: 160,
  dailyKcalGoal: intakeGoal,
  dailyKcalExpenditureGoal: expenditureGoal,
  dailyProteinGoal: 0,
  dailyCarbsGoal: 0,
  dailyFatGoal: 0,
  dailyWaterGoalMl: 0,
);
