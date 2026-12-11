import 'overview_period_groups.dart';
import 'weight_history.dart' show WeightPeriod;

typedef HydrationAmounts = ({double pureWaterMl, double otherDrinksMl});

class HydrationStatistics {
  HydrationStatistics({
    required DateTime start,
    required DateTime end,
    required DateTime today,
    required Map<String, HydrationAmounts> recorded,
    required double? goalMl,
  }) : goalMl = validOverviewGoal(goalMl) {
    final days = [
      for (
        var date = start;
        !date.isAfter(end);
        date = DateTime(date.year, date.month, date.day + 1)
      )
        HydrationDay(
          date,
          date.isAfter(today),
          recorded[date.toIso8601String().split('T').first],
        ),
    ];
    summary = HydrationSummary(days);
  }

  final double? goalMl;
  late final HydrationSummary summary;

  List<HydrationSummary> buckets(WeightPeriod period) => [
    for (final days in groupOverviewDays(
      summary.days,
      (day) => day.date,
      period,
    ))
      HydrationSummary(days),
  ];
}

class HydrationDay {
  HydrationDay(this.date, this.future, HydrationAmounts? recorded)
    : amounts =
          !future &&
              recorded != null &&
              recordedOverviewValue(recorded.pureWaterMl) != null &&
              recordedOverviewValue(recorded.otherDrinksMl) != null
          ? recorded
          : null;

  final DateTime date;
  final bool future;
  final HydrationAmounts? amounts;
}

class HydrationSummary {
  HydrationSummary(this.days) {
    final amounts = days.map((day) => day.amounts).nonNulls;
    final water = OverviewAverage(amounts.map((day) => day.pureWaterMl));
    final other = OverviewAverage(amounts.map((day) => day.otherDrinksMl));
    waterMl = water.value;
    otherMl = other.value;
  }

  final List<HydrationDay> days;
  late final double? waterMl;
  late final double? otherMl;

  DateTime get start => days.first.date;
  DateTime get end => days.last.date;
  bool get future => days.every((day) => day.future);
  double? get totalMl => waterMl == null ? null : waterMl! + otherMl!;
}
