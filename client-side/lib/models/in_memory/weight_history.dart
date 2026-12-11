import '../tables/body_measurement.dart';

enum WeightPeriod { week, month, year }

typedef WeightChartPoint = ({DateTime date, double weightKg});

class WeightHistory {
  WeightHistory({
    required Iterable<BodyMeasurement> measurements,
    required this.profileWeightKg,
    required this.targetWeightKg,
  }) : measurements = List.unmodifiable(
         measurements.toList()..sort(compareMeasurements),
       );

  final List<BodyMeasurement> measurements;
  final double? profileWeightKg;
  final double? targetWeightKg;

  static int compareMeasurements(BodyMeasurement a, BodyMeasurement b) {
    final dateOrder = a.date.compareTo(b.date);
    return dateOrder == 0 ? (a.id ?? 0).compareTo(b.id ?? 0) : dateOrder;
  }

  BodyMeasurement? get latest => measurements.lastOrNull;
  double? get currentWeightKg => latest?.weightKg ?? profileWeightKg;

  double? get differenceFromTargetKg {
    final current = currentWeightKg;
    final target = targetWeightKg;
    return current == null || target == null ? null : current - target;
  }

  WeightSeries series(WeightPeriod period, DateTime start, DateTime end) =>
      WeightSeries._(period, start, end, [
        for (final measurement in measurements)
          if (DateTime.tryParse(measurement.date) case final DateTime date)
            if (!date.isBefore(start) && !date.isAfter(end))
              (date: date, measurement: measurement),
      ]);
}

class WeightSeries {
  WeightSeries._(this.period, this.start, this.end, this.points);

  final WeightPeriod period;
  final DateTime start;
  final DateTime end;
  final List<({DateTime date, BodyMeasurement measurement})> points;

  late final List<WeightChartPoint> chartPoints = _buildChartPoints();

  List<WeightChartPoint> _buildChartPoints() {
    if (period != WeightPeriod.year) {
      return [
        for (final point in points)
          (date: point.date, weightKg: point.measurement.weightKg),
      ];
    }

    final months = <DateTime, ({double sum, int count})>{};
    for (final point in points) {
      final month = DateTime(point.date.year, point.date.month);
      final previous = months[month];
      months[month] = (
        sum: (previous?.sum ?? 0) + point.measurement.weightKg,
        count: (previous?.count ?? 0) + 1,
      );
    }
    return [
      for (final month in months.entries)
        (date: month.key, weightKg: month.value.sum / month.value.count),
    ];
  }

  double chartPositionOf(DateTime date) =>
      period == WeightPeriod.year ? (date.month - .5) / 12 : positionOf(date);

  double? get changeKg => points.length < 2
      ? null
      : points.last.measurement.weightKg - points.first.measurement.weightKg;

  // Count civil calendar days independently of clock changes.
  int _daysFromStart(DateTime date) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;

  double positionOf(DateTime date) =>
      _daysFromStart(date) / _daysFromStart(end);

  List<DateTime> get ticks => switch (period) {
    WeightPeriod.week => [
      for (var day = 0; day < 7; day++)
        DateTime(start.year, start.month, start.day + day),
    ],
    WeightPeriod.month => [
      for (final day in [1, 5, 10, 15, 20, 25])
        DateTime(start.year, start.month, day),
      end,
    ],
    WeightPeriod.year => [
      for (var month = 1; month <= 12; month++) DateTime(start.year, month),
    ],
  };
}
