import '../tables/user_profile.dart';
import 'daily_summary_snapshot.dart';
import 'overview_period_groups.dart';
import 'weight_history.dart' show WeightPeriod;

class EnergyStatistics {
  EnergyStatistics({
    required DateTime start,
    required DateTime end,
    required DateTime today,
    required Map<String, double> intake,
    required Map<String, double> activity,
    required UserProfile? profile,
  }) : intakeGoal = validOverviewGoal(profile?.dailyKcalGoal),
       expenditureGoal = validOverviewGoal(profile?.dailyKcalExpenditureGoal) {
    final basal = basalEstimate(profile);
    days = [
      for (
        var date = start;
        !date.isAfter(end);
        date = DateTime(date.year, date.month, date.day + 1)
      )
        _readDay(date, today, basal, intake, activity),
    ];
    summary = EnergySummary(days);
  }

  final double? intakeGoal;
  final double? expenditureGoal;
  late final List<EnergyDay> days;
  late final EnergySummary summary;

  static double? basalEstimate(UserProfile? profile) {
    if (profile == null ||
        !profile.weightKg.isFinite ||
        profile.weightKg <= 0 ||
        !profile.heightCm.isFinite ||
        profile.heightCm <= 0 ||
        profile.age <= 0 ||
        !const [
          'm',
          'f',
          'muž',
          'žena',
        ].contains(profile.gender.trim().toLowerCase())) {
      return null;
    }
    return validOverviewGoal(
      DailySummarySnapshot.calculateBasalMetabolism(profile),
    );
  }

  static EnergyDay _readDay(
    DateTime date,
    DateTime today,
    double? basal,
    Map<String, double> intake,
    Map<String, double> activity,
  ) {
    final key = date.toIso8601String().split('T').first;
    final future = date.isAfter(today);
    return EnergyDay(
      date: date,
      future: future,
      intake: future ? null : recordedOverviewValue(intake[key]),
      activity: future ? null : recordedOverviewValue(activity[key]),
      basal: future ? null : basal,
    );
  }

  List<EnergyBucket> get dailyBuckets => [
    for (final day in days) EnergyBucket(day.date, [day]),
  ];

  List<EnergyBucket> get sevenDayBuckets => _group(WeightPeriod.month);
  List<EnergyBucket> get monthlyBuckets => _group(WeightPeriod.year);

  List<EnergyBucket> _group(WeightPeriod period) => [
    for (final days in groupOverviewDays(this.days, (day) => day.date, period))
      EnergyBucket(
        period == WeightPeriod.year
            ? DateTime(days.first.date.year, days.first.date.month)
            : days.first.date,
        days,
      ),
  ];
}

class EnergyDay {
  const EnergyDay({
    required this.date,
    required this.future,
    required this.intake,
    required this.activity,
    required this.basal,
  });

  final DateTime date;
  final bool future;
  final double? intake;
  final double? activity;
  final double? basal;

  double? get expenditure =>
      basal == null || (intake == null && activity == null)
      ? null
      : basal! + (activity ?? 0);

  double? get balance {
    final total = expenditure;
    return intake == null || total == null ? null : intake! - total;
  }
}

class EnergyBucket {
  EnergyBucket(this.date, List<EnergyDay> days)
    : days = List.unmodifiable(days),
      future = days.every((day) => day.future),
      summary = EnergySummary(days);

  final DateTime date;
  final List<EnergyDay> days;
  final bool future;
  final EnergySummary summary;
}

class EnergySummary {
  EnergySummary(List<EnergyDay> days)
    : intake = OverviewAverage(days.map((day) => day.intake)),
      expenditure = OverviewAverage(days.map((day) => day.expenditure)),
      activity = OverviewAverage(days.map((day) => day.activity)),
      balance = OverviewAverage(days.map((day) => day.balance)),
      basalOnlyDays = days
          .where((day) => day.expenditure != null && day.activity == null)
          .length;

  final OverviewAverage intake;
  final OverviewAverage expenditure;
  final OverviewAverage activity;
  final OverviewAverage balance;
  final int basalOnlyDays;

  bool get hasData =>
      intake.days > 0 || expenditure.days > 0 || activity.days > 0;
}
