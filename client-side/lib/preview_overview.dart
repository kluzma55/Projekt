import 'package:flutter/material.dart';

import 'database/user_database.dart';
import 'models/in_memory/energy_statistics.dart';
import 'models/tables/activity.dart';
import 'models/tables/activity_log.dart';
import 'models/tables/body_measurement.dart';
import 'models/tables/diary_entry.dart';
import 'models/tables/user_profile.dart';
import 'models/tables/water_log.dart';
import 'screens/overview_screen.dart';
import 'widgets/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final database = UserDatabase.inMemory();
  const scenario = String.fromEnvironment('OVERVIEW_ENERGY_SCENARIO');
  await seedOverviewPreview(database, scenario: scenario);
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: OverviewScreen(
        userDatabase: database,
        currentDateProvider: () => DateTime(2026, 9, 20),
      ),
    ),
  );
}

Future<void> seedOverviewPreview(
  UserDatabase database, {
  String scenario = '',
}) async {
  await database.insertUserProfile(
    UserProfile(
      name: 'Ukázkový profil',
      age: scenario == 'empty' ? 0 : 30,
      gender: 'F',
      weightKg: 78,
      targetWeightKg: 72,
      heightCm: 170,
      dailyKcalGoal: 1950,
      dailyKcalExpenditureGoal: switch (scenario) {
        'activity-no-goal' => 1000,
        'equal' => 1950,
        'close' => 1954,
        _ => UserProfile.defaultDailyKcalExpenditureGoal,
      },
      dailyProteinGoal: 120,
      dailyCarbsGoal: 225,
      dailyFatGoal: 65,
      dailyWaterGoalMl: 2000,
    ),
  );
  for (final (date, weight) in [
    ('2026-01-08', 78.1),
    ('2026-02-14', 77.3),
    ('2026-04-04', 76.9),
    ('2026-06-22', 75.8),
    ('2026-08-03', 75.3),
    ('2026-09-01', 75.1),
    ('2026-09-09', 74.8),
    ('2026-09-14', 74.9),
    ('2026-09-16', 74.55),
    ('2026-09-19', 74.4),
  ]) {
    await database.insertBodyMeasurement(
      BodyMeasurement(date: date, weightKg: weight),
    );
  }
  if (scenario != 'empty') {
    await _seedEnergy(database);
    await _seedHydration(database);
    await _seedActivityDetails(database);
  }
}

Future<void> _seedActivityDetails(UserDatabase database) async {
  final catalogId = await database.insertActivity(
    Activity(name: 'Chůze na výletě', kcalPerHourPerKg: 4),
  );
  // Keep the existing preview's daily energy totals while varying activity
  // counts, catalog IDs and durations.
  for (final (date, minutes) in [
    ('2026-01-08', 1250),
    ('2026-04-04', 1320),
    ('2026-06-22', 1260),
    ('2026-08-03', 1300),
    ('2026-09-01', 1220),
    ('2026-09-09', 1280),
    ('2026-09-14', 95),
    ('2026-09-15', 60),
    ('2026-09-16', 255),
    ('2026-09-17', 80),
  ]) {
    final log = (await database.getActivityLogsByDate(date)).single;
    final kcal = log.burnedKcal;
    await database.updateActivityLog(log.copyWith(burnedKcal: kcal / 2));
    await database.insertActivityLog(
      ActivityLog(
        activityId: catalogId,
        activityName: 'Chůze na výletě',
        durationMinutes: minutes,
        burnedKcal: kcal - kcal / 2,
        date: date,
      ),
    );
  }
  await database.insertActivityLog(
    ActivityLog(
      activityName: 'Záznam s nulovým výdejem',
      durationMinutes: 0,
      burnedKcal: 0,
      date: '2026-09-19',
    ),
  );
}

Future<void> _seedHydration(UserDatabase database) async {
  for (final (date, water, other) in <(String, double?, double?)>[
    ('2026-01-08', 1250, 400),
    ('2026-02-14', 1500, 500),
    ('2026-04-04', 1900, 700),
    ('2026-06-22', 900, null),
    ('2026-08-03', null, 1300),
    ('2026-09-01', 1200, 350),
    ('2026-09-05', 1500, 500),
    ('2026-09-09', 1400, null),
    ('2026-09-14', 750, null),
    ('2026-09-15', null, 1900),
    ('2026-09-16', 1500, 500),
    ('2026-09-18', 2500, 1000),
    ('2026-09-19', 0, null),
    ('2026-09-20', 3000, 1000),
  ]) {
    if (water != null) {
      await database.insertWaterLog(WaterLog(amountMl: water, date: date));
    }
    if (other != null) {
      await database.insertWaterLog(
        WaterLog(amountMl: other, date: date, isPureWater: false),
      );
    }
  }
}

Future<void> _seedEnergy(UserDatabase database) async {
  final basal = EnergyStatistics.basalEstimate(
    await database.getUserProfile(),
  )!;
  for (final (date, intake, activity) in <(String, double?, double?)>[
    ('2026-01-08', 2140, 620),
    ('2026-02-14', 1830, null),
    ('2026-04-04', 2850, 750),
    ('2026-06-22', 2320, 480),
    ('2026-08-03', 1900, 600),
    ('2026-09-01', 2680, 380),
    ('2026-09-05', 1740, null),
    ('2026-09-09', 2180, 550),
    ('2026-09-14', 1900, 300),
    ('2026-09-15', 1950, 2500 - basal),
    ('2026-09-16', 3100, 3100 - basal),
    ('2026-09-17', null, 380),
    ('2026-09-18', 2750, null),
    ('2026-09-19', 0, null),
    ('2026-09-20', 2600, 900),
  ]) {
    if (intake != null) {
      final (protein, carbs, fat) = switch (date) {
        '2026-09-14' => (120.0, 225.0, 65.0),
        '2026-09-15' => (85.0, 160.0, 63.0),
        '2026-09-16' => (170.0, 350.0, 90.0),
        '2026-09-18' => (160.0, 300.0, 88.0),
        '2026-09-19' => (0.0, 0.0, 0.0),
        '2026-09-20' => (205.0, 350.0, 83.0),
        _ => (intake / 22, intake / 10, intake / 43),
      };
      await database.insertDiaryEntry(
        DiaryEntry(
          foodId: 0,
          foodName: 'Ukázkový jídelní záznam',
          amount: 100,
          kcal: intake,
          proteinG: protein,
          carbsG: carbs,
          fatG: fat,
          date: date,
        ),
        markFoodUsed: false,
      );
    }
    if (activity != null) {
      await database.insertActivityLog(
        ActivityLog(
          activityName: 'Ukázková aktivita',
          durationMinutes: 45,
          burnedKcal: activity,
          date: date,
        ),
      );
    }
  }
}
