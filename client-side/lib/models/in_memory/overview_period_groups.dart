import 'weight_history.dart' show WeightPeriod;

/// Groups chronological daily samples by the calendar slots used in Overview.
List<List<T>> groupOverviewDays<T>(
  Iterable<T> days,
  DateTime Function(T) dateOf,
  WeightPeriod period,
) {
  final groups = <DateTime, List<T>>{};
  for (final day in days) {
    final date = dateOf(day);
    final key = switch (period) {
      WeightPeriod.week => date,
      WeightPeriod.month => DateTime(
        date.year,
        date.month,
        ((date.day - 1) ~/ 7) * 7 + 1,
      ),
      WeightPeriod.year => DateTime(date.year, date.month),
    };
    (groups[key] ??= []).add(day);
  }
  return groups.values.toList();
}

class OverviewAverage {
  OverviewAverage(Iterable<double?> dailyValues) {
    var sum = 0.0;
    var count = 0;
    for (final value in dailyValues.nonNulls) {
      if (!value.isFinite) continue;
      sum += value;
      count++;
    }
    days = count;
    value = count == 0 ? null : sum / count;
  }

  late final int days;
  late final double? value;
}

double? validOverviewGoal(double? value) =>
    value != null && value.isFinite && value > 0 ? value : null;

double? recordedOverviewValue(double? value) =>
    value != null && value.isFinite && value >= 0 ? value : null;
