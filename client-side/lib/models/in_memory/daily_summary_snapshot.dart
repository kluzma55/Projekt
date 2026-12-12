import '../../database/food_database.dart';
import '../../database/user_database.dart';
import '../../services/diary_food_sync_service.dart';
import '../tables/activity_log.dart';
import '../tables/diary_entry.dart';
import '../tables/user_profile.dart';

/// In-memory aggregation of a single calendar day's diary entries,
/// activity logs, hydration, macronutrients, and profile goals.
class DailySummarySnapshot {
  static final Expando<
    Map<String, ({DailySummarySnapshot snapshot, bool hasActivityLogs})>
  >
  _cacheByDb = Expando();

  /// Returns the most recently loaded snapshot for ([userDb], [dateKey]), if any.
  static ({DailySummarySnapshot snapshot, bool hasActivityLogs})?
  cachedForDate({required UserDatabase userDb, required String dateKey}) =>
      _cacheByDb[userDb]?[dateKey];

  /// Clears any cached snapshots associated with [userDb].
  static void clearCacheFor(UserDatabase userDb) {
    _cacheByDb[userDb]?.clear();
  }

  final List<DiaryEntry> diaryEntries;
  final List<ActivityLog> activityLogs;

  final double eatenKcal;
  final double goalIntakeKcal;
  final double waterLiters;
  final double otherDrinksLiters;
  final double goalLiters;

  final double proteinGrams;
  final double proteinGoal;
  final double carbsGrams;
  final double carbsGoal;
  final double fatGrams;
  final double fatGoal;

  final double basalKcal;
  final double activityKcal;
  final double goalExpenditureKcal;

  const DailySummarySnapshot({
    this.diaryEntries = const [],
    this.activityLogs = const [],
    this.eatenKcal = 0,
    this.goalIntakeKcal = 1950,
    this.waterLiters = 0,
    this.otherDrinksLiters = 0,
    this.goalLiters = 2.0,
    this.proteinGrams = 0,
    this.proteinGoal = 120,
    this.carbsGrams = 0,
    this.carbsGoal = 225,
    this.fatGrams = 0,
    this.fatGoal = 65,
    this.basalKcal = 0,
    this.activityKcal = 0,
    this.goalExpenditureKcal = UserProfile.defaultDailyKcalExpenditureGoal,
  });

  /// Estimates resting daily basal metabolic rate via Mifflin-St Jeor.
  static double calculateBasalMetabolism(UserProfile profile) {
    final isFemale = profile.gender.toUpperCase() == 'F' ||
        profile.gender.toLowerCase() == 'žena';
    final bmr = (10 * profile.weightKg) +
        (6.25 * profile.heightCm) -
        (5 * profile.age) +
        (isFemale ? -161 : 5);
    return bmr.clamp(0, double.infinity).roundToDouble();
  }

  /// Loads and aggregates all daily totals for [dateKey] (`YYYY-MM-DD`)
  /// from [userDb].
  static Future<DailySummarySnapshot> loadForDate({
    required UserDatabase userDb,
    FoodDatabase? foodDb,
    required String dateKey,
    DateTime? today,
    bool loadActivityLogs = true,
    bool includeBasalMetabolism = true,
  }) async {
    final rawEntries = await userDb.getDiaryEntriesByDate(dateKey);
    final entries = await DiaryFoodSyncService.syncRecentEntriesForDate(
      userDb: userDb,
      foodDb: foodDb,
      dateKey: dateKey,
      entries: rawEntries,
      today: today,
    );
    final hydration = await userDb.getHydrationSummaryByDate(dateKey);

    List<ActivityLog> activities = const [];
    if (loadActivityLogs) {
      try {
        activities = await userDb.getActivityLogsByDate(dateKey);
      } catch (_) {
        activities = const [];
      }
    }

    final burned = activities.isNotEmpty
        ? activities.fold<double>(0.0, (sum, a) => sum + a.burnedKcal)
        : await userDb.getTotalBurnedKcalByDate(dateKey);

    final profile = await userDb.getUserProfile();

    double kcal = 0;
    double protein = 0;
    double carbs = 0;
    double fat = 0;
    for (final entry in entries) {
      kcal += entry.kcal;
      protein += entry.proteinG;
      carbs += entry.carbsG;
      fat += entry.fatG;
    }

    final snapshot = DailySummarySnapshot(
      diaryEntries: entries,
      activityLogs: activities,
      eatenKcal: kcal,
      goalIntakeKcal: profile?.dailyKcalGoal ?? 1950,
      waterLiters: hydration.pureWaterMl / 1000.0,
      otherDrinksLiters: hydration.otherDrinksMl / 1000.0,
      goalLiters: profile != null ? profile.dailyWaterGoalMl / 1000.0 : 2.0,
      proteinGrams: protein,
      proteinGoal: profile?.dailyProteinGoal ?? 120,
      carbsGrams: carbs,
      carbsGoal: profile?.dailyCarbsGoal ?? 225,
      fatGrams: fat,
      fatGoal: profile?.dailyFatGoal ?? 65,
      basalKcal: includeBasalMetabolism && profile != null
          ? calculateBasalMetabolism(profile)
          : 0,
      activityKcal: burned,
      goalExpenditureKcal: profile?.dailyKcalExpenditureGoal ??
          UserProfile.defaultDailyKcalExpenditureGoal,
    );
    (_cacheByDb[userDb] ??= {})[dateKey] = (
      snapshot: snapshot,
      hasActivityLogs: loadActivityLogs,
    );
    return snapshot;
  }

  /// Returns a new snapshot without [entry] and immediately recalculates
  /// intake calories, macros, and other-drinks hydration.
  DailySummarySnapshot withoutDiaryEntry(DiaryEntry entry) {
    final remaining = diaryEntries
        .where((e) => entry.id != null ? e.id != entry.id : !identical(e, entry))
        .toList();

    double kcal = 0;
    double protein = 0;
    double carbs = 0;
    double fat = 0;
    for (final item in remaining) {
      kcal += item.kcal;
      protein += item.proteinG;
      carbs += item.carbsG;
      fat += item.fatG;
    }

    final nextOtherDrinks = entry.isFluidIntake
        ? (otherDrinksLiters - entry.amount / 1000.0).clamp(0.0, double.infinity)
        : otherDrinksLiters;

    return DailySummarySnapshot(
      diaryEntries: remaining,
      activityLogs: activityLogs,
      eatenKcal: kcal,
      goalIntakeKcal: goalIntakeKcal,
      waterLiters: waterLiters,
      otherDrinksLiters: nextOtherDrinks,
      goalLiters: goalLiters,
      proteinGrams: protein,
      proteinGoal: proteinGoal,
      carbsGrams: carbs,
      carbsGoal: carbsGoal,
      fatGrams: fat,
      fatGoal: fatGoal,
      basalKcal: basalKcal,
      activityKcal: activityKcal,
      goalExpenditureKcal: goalExpenditureKcal,
    );
  }

  /// Returns a new snapshot without [log] and immediately recalculates
  /// burned activity calories.
  DailySummarySnapshot withoutActivityLog(ActivityLog log) {
    final remaining = activityLogs
        .where((a) => log.id != null ? a.id != log.id : !identical(a, log))
        .toList();
    final burned = remaining.fold<double>(0.0, (sum, a) => sum + a.burnedKcal);

    return DailySummarySnapshot(
      diaryEntries: diaryEntries,
      activityLogs: remaining,
      eatenKcal: eatenKcal,
      goalIntakeKcal: goalIntakeKcal,
      waterLiters: waterLiters,
      otherDrinksLiters: otherDrinksLiters,
      goalLiters: goalLiters,
      proteinGrams: proteinGrams,
      proteinGoal: proteinGoal,
      carbsGrams: carbsGrams,
      carbsGoal: carbsGoal,
      fatGrams: fatGrams,
      fatGoal: fatGoal,
      basalKcal: basalKcal,
      activityKcal: burned,
      goalExpenditureKcal: goalExpenditureKcal,
    );
  }
}
