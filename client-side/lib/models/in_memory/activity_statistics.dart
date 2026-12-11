import '../tables/user_profile.dart';
import 'energy_statistics.dart';
import 'overview_period_groups.dart';
import 'weight_history.dart' show WeightPeriod;

typedef ActivityDayTotals = ({
  int count,
  int? minutes,
  int timedCount,
  double? kcal,
});
typedef ActivityDay = ({DateTime date, bool future, ActivityDayTotals? totals});

class ActivityStatistics {
  ActivityStatistics({
    required DateTime start,
    required DateTime end,
    required DateTime today,
    required Map<String, ActivityDayTotals> recorded,
    required UserProfile? profile,
  }) : basalKcal = EnergyStatistics.basalEstimate(profile),
       dailyExpenditureGoal = validOverviewGoal(
         profile?.dailyKcalExpenditureGoal,
       ) {
    final basal = basalKcal;
    final totalGoal = dailyExpenditureGoal;
    goal = basal == null || totalGoal == null
        ? null
        : validOverviewGoal(totalGoal - basal);
    summary = ActivitySummary([
      for (
        var date = start;
        !date.isAfter(end);
        date = DateTime(date.year, date.month, date.day + 1)
      )
        (
          date: date,
          future: date.isAfter(today),
          totals: date.isAfter(today)
              ? null
              : recorded[date.toIso8601String().split('T').first],
        ),
    ]);
  }

  final double? basalKcal;
  final double? dailyExpenditureGoal;
  late final double? goal;
  late final ActivitySummary summary;

  List<ActivitySummary> buckets(WeightPeriod period) => [
    for (final days in groupOverviewDays(
      summary.days,
      (day) => day.date,
      period,
    ))
      ActivitySummary(days),
  ];
}

class ActivitySummary {
  ActivitySummary(this.days) {
    var count = 0;
    var timedCount = 0;
    var minutes = 0;
    var kcal = 0.0;
    var energyDays = 0;
    for (final day in days) {
      final totals = day.totals;
      if (totals == null) continue;
      count += totals.count;
      timedCount += totals.timedCount;
      minutes += totals.minutes ?? 0;
      if (recordedOverviewValue(totals.kcal) case final double value) {
        kcal += value;
        energyDays++;
      }
    }
    activityCount = count;
    totalMinutes = timedCount == 0 ? null : minutes;
    durationIncomplete = timedCount < count;
    totalKcal = energyDays == 0 ? null : kcal;
    averageKcal = energyDays == 0 ? null : kcal / energyDays;
  }

  final List<ActivityDay> days;
  late final int activityCount;
  late final int? totalMinutes;
  late final bool durationIncomplete;
  late final double? totalKcal;
  late final double? averageKcal;

  DateTime get start => days.first.date;
  DateTime get end => days.last.date;
  bool get future => days.every((day) => day.future);
}
