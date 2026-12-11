import '../tables/user_profile.dart';
import 'overview_period_groups.dart';
import 'weight_history.dart' show WeightPeriod;

enum Macro { protein, carbs, fat }

typedef MacroGrams = ({double? protein, double? carbs, double? fat});

extension MacroGramsValue on MacroGrams {
  double? forMacro(Macro macro) => switch (macro) {
    Macro.protein => protein,
    Macro.carbs => carbs,
    Macro.fat => fat,
  };
}

class MacroStatistics {
  MacroStatistics({
    required DateTime start,
    required DateTime end,
    required DateTime today,
    required Map<String, MacroGrams> recorded,
    required UserProfile? profile,
  }) : goals = (
         protein: validOverviewGoal(profile?.dailyProteinGoal),
         carbs: validOverviewGoal(profile?.dailyCarbsGoal),
         fat: validOverviewGoal(profile?.dailyFatGoal),
       ) {
    final days = [
      for (
        var date = start;
        !date.isAfter(end);
        date = DateTime(date.year, date.month, date.day + 1)
      )
        MacroDay(
          date,
          date.isAfter(today),
          recorded[date.toIso8601String().split('T').first],
        ),
    ];
    summary = MacroSummary(days);
  }

  final MacroGrams goals;
  late final MacroSummary summary;

  List<MacroSummary> buckets(WeightPeriod period) => [
    for (final days in groupOverviewDays(
      summary.days,
      (day) => day.date,
      period,
    ))
      MacroSummary(days),
  ];
}

class MacroDay {
  const MacroDay(this.date, this.future, this.recorded);

  final DateTime date;
  final bool future;
  final MacroGrams? recorded;

  double? value(Macro macro) =>
      future ? null : recordedOverviewValue(recorded?.forMacro(macro));
}

class MacroSummary {
  MacroSummary(this.days)
    : averages = {
        for (final macro in Macro.values)
          macro: OverviewAverage(days.map((day) => day.value(macro))).value,
      };

  final List<MacroDay> days;
  final Map<Macro, double?> averages;

  DateTime get start => days.first.date;
  DateTime get end => days.last.date;
  bool get future => days.every((day) => day.future);
  bool get hasData => averages.values.any((value) => value != null);
}
