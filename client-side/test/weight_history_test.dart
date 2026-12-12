import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/in_memory/weight_history.dart';
import 'package:calculate/models/tables/body_measurement.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('Overview computes latest, target difference and period delta independently', () {
    final history = WeightHistory(
      measurements: [
        BodyMeasurement(date: '2024-03-02', weightKg: 73),
        BodyMeasurement(date: '2024-02-29', weightKg: 74.2),
        BodyMeasurement(date: '2024-02-05', weightKg: 75.1),
        BodyMeasurement(date: '2024-01-31', weightKg: 76),
      ],
      profileWeightKg: 80,
      targetWeightKg: 70,
    );
    expect(history.currentWeightKg, 73);
    expect(history.differenceFromTargetKg, 3);
    final february = history.series(
      WeightPeriod.month,
      DateTime(2024, 2),
      DateTime(2024, 2, 29),
    );
    expect(february.points.map((point) => point.date.day), [5, 29]);
    expect(february.changeKg, closeTo(-0.9, 0.00001));
    expect(february.positionOf(DateTime(2024, 2, 5)), 4 / 28);
    expect(february.ticks.map((date) => date.day), [1, 5, 10, 15, 20, 25, 29]);

    final week = history.series(
      WeightPeriod.week,
      DateTime(2024, 2, 26),
      DateTime(2024, 3, 3),
    );
    expect(week.ticks.map((date) => date.day), [26, 27, 28, 29, 1, 2, 3]);
    expect(week.positionOf(DateTime(2024, 3, 2)), 5 / 6);
    final year = history.series(
      WeightPeriod.year,
      DateTime(2024),
      DateTime(2024, 12, 31),
    );
    expect(
      year.ticks.map((date) => date.month),
      List.generate(12, (i) => i + 1),
    );
    expect(year.positionOf(DateTime(2024, 3, 1)), 60 / 365);
    expect(year.chartPoints.map((point) => point.date.month), [1, 2, 3]);
    expect(year.chartPoints[1].weightKg, closeTo(74.65, 0.00001));
    expect(year.chartPositionOf(year.chartPoints[1].date), 1.5 / 12);
    expect(year.changeKg, -3);
  });

  test('Zero or one measurement has no period delta', () {
    final history = WeightHistory(
      measurements: [BodyMeasurement(date: '2024-02-29', weightKg: 70)],
      profileWeightKg: null,
      targetWeightKg: null,
    );
    final february = history.series(
      WeightPeriod.month,
      DateTime(2024, 2),
      DateTime(2024, 2, 29),
    );
    final april = history.series(
      WeightPeriod.month,
      DateTime(2024, 4),
      DateTime(2024, 4, 30),
    );
    expect(february.points, hasLength(1));
    expect(february.changeKg, isNull);
    expect(april.points, isEmpty);
    expect(april.changeKg, isNull);
    expect(history.differenceFromTargetKg, isNull);
  });

  group('Weight history in SQLite', () {
    late UserDatabase db;
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() => db = UserDatabase.inMemory());
    tearDown(() => db.close());

    test(
      'Profile reads latest measurement, falling back after deletion',
      () async {
        await db.insertUserProfile(_profile);
        final older = await db.insertBodyMeasurement(
          BodyMeasurement(date: '2024-02-01', weightKg: 76),
        );
        final latest = await db.insertBodyMeasurement(
          BodyMeasurement(date: '2024-02-03', weightKg: 75),
        );
        expect((await db.getUserProfile())?.weightKg, 75);
        expect((await db.getWeightHistory()).profile?.weightKg, 80);
        final summary = await DailySummarySnapshot.loadForDate(
          userDb: db,
          dateKey: '2024-02-03',
        );
        expect(summary.basalKcal, 1502);

        final moved = (await db.getLatestBodyMeasurement())!.copyWith(
          date: '2024-01-31',
        );
        await db.updateBodyMeasurement(moved);
        expect((await db.getUserProfile())?.weightKg, 76);
        await db.deleteBodyMeasurement(older);
        expect((await db.getUserProfile())?.weightKg, 75);
        await db.deleteBodyMeasurement(latest);
        expect((await db.getUserProfile())?.weightKg, 80);
      },
    );

    test(
      'Profile saves only changed weight and reuses the same-day record',
      () async {
        await db.insertUserProfile(_profile);
        const date = '2024-02-02';
        final id = await db.insertBodyMeasurement(
          BodyMeasurement(date: date, weightKg: 78, bodyFatPercent: 19),
        );
        await db.saveUserProfile((current) => current!, weightDate: date);
        expect(await db.getAllBodyMeasurements(), hasLength(1));
        final saved = await db.saveUserProfile(
          (current) =>
              UserProfile.fromMap({...current!.toMap(), 'weight_kg': 77.25}),
          weightDate: date,
        );
        final measurement = (await db.getAllBodyMeasurements()).single;
        expect(saved.weightKg, 77.25);
        expect(measurement.weightKg, 77.25);
        expect(measurement.id, id);
        expect(measurement.bodyFatPercent, 19);
        expect((await db.getWeightHistory()).profile?.weightKg, 80);
      },
    );

    test(
      'Concurrent same-day adds and edits to occupied dates cannot duplicate',
      () async {
        final measurement = BodyMeasurement(date: '2024-02-02', weightKg: 78);
        Future<Object> insert() async {
          try {
            return await db.insertBodyMeasurement(measurement);
          } on DuplicateBodyMeasurementDate catch (error) {
            return error;
          }
        }

        final results = await Future.wait([insert(), insert()]);
        expect(results.whereType<int>(), hasLength(1));
        expect(results.whereType<DuplicateBodyMeasurementDate>(), hasLength(1));
        final id = await db.insertBodyMeasurement(
          measurement.copyWith(date: '2024-01-31'),
        );
        await expectLater(
          db.updateBodyMeasurement(measurement.copyWith(id: id)),
          throwsA(isA<DuplicateBodyMeasurementDate>()),
        );
        expect(await db.getAllBodyMeasurements(), hasLength(2));
      },
    );

    test('Profile and measurement writes roll back together', () async {
      final connection = await db.database;
      await db.insertUserProfile(_profile);
      await connection.execute('''
        CREATE TRIGGER reject_profile_update BEFORE UPDATE ON UserProfile
        BEGIN SELECT RAISE(ABORT, 'Test failure'); END
      ''');
      await expectLater(
        db.saveUserProfile(
          (profile) =>
              UserProfile.fromMap({...profile!.toMap(), 'weight_kg': 79.0}),
          weightDate: '2024-02-03',
        ),
        throwsA(isA<DatabaseException>()),
      );
      expect(await db.getAllBodyMeasurements(), isEmpty);
      expect((await db.getUserProfile())?.weightKg, 80);
    });

    test(
      'In-memory databases do not share profile or measurement data',
      () async {
        final other = UserDatabase.inMemory();
        addTearDown(other.close);
        await db.insertUserProfile(_profile);
        await db.insertBodyMeasurement(
          BodyMeasurement(date: '2024-02-03', weightKg: 75),
        );

        final isolated = await other.getWeightHistory();
        expect(isolated.profile, isNull);
        expect(isolated.measurements, isEmpty);
        expect(await db.getAllBodyMeasurements(), hasLength(1));
      },
    );
  });
}

final _profile = UserProfile(
  name: 'Test',
  age: 30,
  gender: 'F',
  weightKg: 80,
  targetWeightKg: 72,
  heightCm: 170,
  dailyKcalGoal: 1950,
  dailyProteinGoal: 120,
  dailyCarbsGoal: 225,
  dailyFatGoal: 65,
  dailyWaterGoalMl: 2000,
);
