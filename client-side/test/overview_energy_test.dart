import 'dart:async';

import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/body_measurement.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/food_search_screen.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/screens/user_profile_screen.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/chart_goal_line.dart';
import 'package:calculate/widgets/diary_date_header.dart';
import 'package:calculate/widgets/goal_progress_bar.dart';
import 'package:calculate/widgets/linear_over_goal_stripe_painter.dart';
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:calculate/widgets/year_axis_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'energy_statistics_test.dart' show profile;

typedef _History = ({
  Map<String, double> intake,
  Map<String, double> activity,
  UserProfile? profile,
});

final _section = find.text('Kalorický příjem a výdej');
final _chart = find.byType(PairedBarChart);

Future<void> _pump(
  WidgetTester tester,
  _EnergyDatabase db, {
  double scale = 1,
  DateTime? today,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
    home: OverviewScreen(
      userDatabase: db,
      currentDateProvider: () => today ?? DateTime(2024, 2, 28),
    ),
  ),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Returning through the bottom tabs reloads the same SQLite database',
    (tester) async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final db = UserDatabase.inMemory();
      addTearDown(db.close);
      await tester.runAsync(() => db.insertUserProfile(profile()));
      final today = DateTime.now();
      final date = DiaryDateUtils.formatDateKey(today);

      Future<void> waitFor(Finder finder) async {
        for (
          var attempt = 0;
          attempt < 30 && finder.evaluate().isEmpty;
          attempt++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        expect(finder, findsOneWidget);
      }

      Future<void> tab(String label, Type screen) async {
        await tester.tap(find.text(label).last);
        await tester.pump();
        await waitFor(find.byType(screen));
      }

      Future<BarPair> currentDay() async {
        await tab('Přehled', OverviewScreen);
        await tester.ensureVisible(_section);
        await tester.tap(_section);
        await tester.pump(const Duration(milliseconds: 300));
        await waitFor(_chart);
        return tester.widget<PairedBarChart>(_chart).groups[today.weekday - 1];
      }

      Future<DiaryEntry> addMealFromScreen() async {
        await tester.tap(find.text('Zapsat jídlo'));
        await tester.pumpAndSettle();
        final search = find.byType(FoodSearchScreen);
        final service = tester
            .widget<FoodSearchScreen>(search)
            .diaryEntryService!;
        final result = await tester.runAsync(
          () => service.saveEntry(
            selectedFood: const FoodSearchResult(
              id: 1,
              name: 'Test',
              source: FoodSource.custom,
              kcalPer100: 500,
              proteinPer100: 0,
              carbsPer100: 0,
              fatPer100: 0,
            ),
            amountText: '100',
            mealType: DiaryEntry.lunch,
            date: date,
          ),
        );
        final saved = result!.entry!;
        Navigator.of(tester.element(search)).pop(saved);
        await tester.pumpAndSettle();
        return saved;
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: TodayScreen(userDatabase: db),
        ),
      );
      final meal = await addMealFromScreen();
      expect(await currentDay(), (
        first: 500.0,
        second: 1605.0,
        tick: DiaryDateUtils.shortWeekdays[today.weekday - 1],
        label: '${today.day}. ${today.month}. ${today.year}',
      ));

      await tab('Deník', DiaryMainScreen);
      expect(
        tester
            .widget<DiaryMainScreen>(find.byType(DiaryMainScreen))
            .userDatabase,
        same(db),
      );
      final secondMeal = await addMealFromScreen();
      final activityId = await tester.runAsync(() async {
        await db.updateDiaryEntry(meal.copyWith(kcal: 700));
        return db.insertActivityLog(
          ActivityLog(date: date, activityName: 'Test', burnedKcal: 200),
        );
      });
      final withActivity = await currentDay();
      expect(withActivity.first, 1200);
      expect(withActivity.second, 1805);

      await tab('Deník', DiaryMainScreen);
      await tester.runAsync(() async {
        await db.updateActivityLog(
          ActivityLog(
            id: activityId,
            date: date,
            activityName: 'Test',
            burnedKcal: 250,
          ),
        );
        await db.deleteDiaryEntry(meal.id!);
      });
      final edited = await currentDay();
      expect(edited.first, 500);
      expect(edited.second, 1855);

      await tab('Profil', UserProfileScreen);
      expect(
        tester
            .widget<UserProfileScreen>(find.byType(UserProfileScreen))
            .userDatabase,
        same(db),
      );
      await tester.runAsync(() async {
        final saved = (await db.getUserProfile())!;
        await db.updateUserProfile(
          UserProfile.fromMap({...saved.toMap(), 'daily_kcal_goal': 1234}),
        );
      });
      await currentDay();
      expect(find.text('500 / 1\u00a0234 kcal'), findsOneWidget);

      await tab('Deník', DiaryMainScreen);
      await tester.runAsync(() async {
        await db.deleteDiaryEntry(secondMeal.id!);
        await db.deleteActivityLog(activityId!);
      });
      final empty = await currentDay();
      expect(empty.first, isNull);
      expect(empty.second, isNull);
    },
  );

  testWidgets('Goals, over-goal progress and details use real weekly data', (
    tester,
  ) async {
    final db = _EnergyDatabase()
      ..intake = {'2024-02-26': 2400.5, '2024-02-28': 0, '2024-03-01': 9000}
      ..activity = {'2024-02-26': 300, '2024-02-27': 900}
      ..settings = profile(intakeGoal: 1000, expenditureGoal: 2500);
    await _pump(tester, db);
    expect(_chart, findsNothing);
    expect(db.requests, isEmpty);
    await _tap(tester, _section);
    expect(db.requests.single, ('2024-02-26', '2024-02-28'));
    var chart = tester.widget<PairedBarChart>(_chart);
    expect(chart.groups.map((group) => group.first), [
      2400.5,
      null,
      0,
      null,
      null,
      null,
      null,
    ]);
    expect(chart.groups.take(3).map((group) => group.second), [
      1905,
      2505,
      1605,
    ]);
    expect(chart.goals, isEmpty);
    expect(chart.scale.maximum, greaterThanOrEqualTo(2505));
    expect(find.byType(ChartGoalSwatch), findsNothing);
    expect(find.text('Denní průměry'), findsOneWidget);
    expect(find.text('Příjem'), findsNWidgets(2));
    expect(find.text('Výdej'), findsNWidgets(2));
    final intake = find.text('1\u00a0200 / 1\u00a0000 kcal');
    final percent = find.text('120 % cíle');
    final delta = find.text('Překročeno o 200 kcal');
    expect(tester.widget<Text>(intake).textAlign, TextAlign.end);
    expect(
      tester.getTopLeft(intake).dx,
      greaterThan(tester.getTopLeft(find.text('Příjem').last).dx),
    );
    expect(
      tester.getTopLeft(delta).dx,
      greaterThan(tester.getTopLeft(percent).dx),
    );
    expect(tester.widget<Text>(delta).textAlign, TextAlign.end);
    expect(find.text('Zbývá 495 kcal'), findsOneWidget);
    expect(
      find.text('Dny s údaji: příjem 2 • výdej 3 • bilance 2'),
      findsNothing,
    );
    expect(find.text('Odhad bilance'), findsOneWidget);
    await _tap(tester, find.byTooltip('Jak se počítá bilance'));
    expect(
      find.text('Dny s údaji: příjem 2 • výdej 3 • bilance 2'),
      findsOneWidget,
    );
    expect(find.text('Energetická bilance'), findsOneWidget);
    expect(find.textContaining('průměrný rozdíl'), findsOneWidget);
    expect(find.textContaining('bazálního metabolismu'), findsOneWidget);
    expect(find.textContaining('+ kcal:'), findsOneWidget);
    expect(
      find.textContaining('aktuálními denními cíli z profilu'),
      findsOneWidget,
    );
    await _tap(tester, find.byTooltip('Zavřít'));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter is LinearOverGoalStripePainter,
      ),
      findsOneWidget,
    );

    await _tap(tester, find.byKey(const ValueKey('26. 2. 2024')));
    expect(
      find.textContaining('2\u00a0400,5 / 1\u00a0000 kcal'),
      findsOneWidget,
    );
    expect(find.text('Zaznamenaný aktivní výdej: 300 kcal'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('27. 2. 2024')));
    expect(find.text('Příjem: Bez záznamu'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('27. 2. 2024')));
    expect(find.text('Příjem: Bez záznamu'), findsNothing);
    expect(tester.widget<PairedBarChart>(_chart).selected, isNull);
    await _tap(tester, find.byKey(const ValueKey('28. 2. 2024')));
    expect(find.text('Příjem: 0 / 1\u00a0000 kcal'), findsOneWidget);
    expect(find.textContaining('Odhad bazálního výdeje'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('29. 2. 2024')));
    expect(find.text('Budoucí období'), findsOneWidget);

    await _tap(tester, find.text('Měsíc'));
    chart = tester.widget<PairedBarChart>(_chart);
    expect(chart.groups, hasLength(5));
    expect(chart.groups.map((group) => group.tick).nonNulls, [
      '1.–7.',
      '8.–14.',
      '15.–21.',
      '22.–28.',
      '29.',
    ]);
    await _tap(tester, find.byTooltip('Předchozí období'));
    expect(tester.widget<PairedBarChart>(_chart).groups.last.tick, '29.–31.');
    await _tap(tester, find.text('Rok'));
    chart = tester.widget<PairedBarChart>(_chart);
    expect(chart.groups, hasLength(12));
    expect(chart.groups[1].first, 1200.25);
    expect(chart.goals, isEmpty);
    expect(find.byType(YearAxisLabels), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('Únor 2024')));
    expect(find.text('Průměry za dostupné dny měsíce'), findsOneWidget);
  });

  testWidgets('Goal values remain in the summary and stay off the chart', (
    tester,
  ) async {
    final db = _EnergyDatabase()
      ..settings = profile(intakeGoal: 1605, expenditureGoal: 1605)
      ..intake = {'2024-02-26': 1605};
    await _pump(tester, db);
    await _tap(tester, _section);
    expect(tester.widget<PairedBarChart>(_chart).goals, isEmpty);
    expect(find.text('100 % cíle'), findsNWidgets(2));
    expect(find.text('Cíl dosažen'), findsNWidgets(2));
    expect(find.text('0 kcal / den'), findsOneWidget);

    await _tap(tester, _section);
    db.settings = profile(intakeGoal: 2000, expenditureGoal: 2001);
    await _tap(tester, _section);
    expect(tester.widget<PairedBarChart>(_chart).goals, isEmpty);
    expect(find.text('Zbývá 395 kcal'), findsOneWidget);
    expect(find.text('Zbývá 396 kcal'), findsOneWidget);

    await _tap(tester, _section);
    db.settings = profile(age: 0, intakeGoal: 0, expenditureGoal: double.nan);
    db.intake = {};
    await _tap(tester, _section);
    expect(find.byType(ChartGoalSwatch), findsNothing);
    expect(find.text('Cíl není nastavený.'), findsNWidgets(2));
    expect(
      find.text('V tomto období nejsou dostupné kalorické údaje.'),
      findsOneWidget,
    );
    expect(find.textContaining('% cíle'), findsNothing);
  });

  testWidgets(
    'A small overflow is visible after the solid bar on a narrow screen',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(
            child: SizedBox(
              width: 100,
              child: GoalProgressBar(
                fraction: 1.01,
                color: Colors.green,
                stripeColor: Colors.black,
              ),
            ),
          ),
        ),
      );
      final bar = tester.getRect(find.byType(GoalProgressBar));
      final stripes = tester.getRect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              widget.painter is LinearOverGoalStripePainter,
        ),
      );
      expect(stripes.width, greaterThanOrEqualTo(10));
      expect(stripes.right, bar.right);
      expect(stripes.left, greaterThan(bar.center.dx));
    },
  );

  testWidgets('A pending older result cannot replace the selected period', (
    tester,
  ) async {
    final old = Completer<_History>();
    final db = _EnergyDatabase()..pending = old;
    await _pump(tester, db);
    await tester.ensureVisible(_section);
    await tester.tap(_section);
    await tester.pump(const Duration(milliseconds: 300));
    db.pending = null;
    await _tap(tester, find.text('Měsíc'));
    expect(tester.widget<PairedBarChart>(_chart).groups, hasLength(5));
    old.complete((
      intake: {'2024-02-26': 9876.0},
      activity: <String, double>{},
      profile: null,
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<PairedBarChart>(_chart).groups, hasLength(5));
    expect(find.textContaining('9\u00a0876'), findsNothing);
  });

  testWidgets(
    'Retries a load error and fits the monthly chart on a small screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 480));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = _EnergyDatabase()
        ..failure = true
        ..settings = profile();
      await _pump(tester, db, scale: 2);
      await _tap(tester, find.text('Měsíc'));
      await _tap(tester, _section);
      expect(
        find.text('Kalorické údaje se nepodařilo načíst.'),
        findsOneWidget,
      );
      db.failure = false;
      await _tap(tester, find.text('Zkusit znovu'));
      expect(_chart, findsOneWidget);
      final monthScroll = find.descendant(
        of: _chart,
        matching: find.byType(SingleChildScrollView),
      );
      expect(monthScroll, findsNothing);
      await _tap(tester, find.byTooltip('Jak se počítá bilance'));
      expect(find.byType(Dialog), findsOneWidget);
      await _tap(tester, find.byTooltip('Zavřít'));
      expect(tester.takeException(), isNull);
    },
  );

  for (final (date, days) in [
    (DateTime(2023, 2, 28), 28),
    (DateTime(2024, 2, 29), 29),
    (DateTime(2024, 4, 30), 30),
    (DateTime(2024, 3, 31), 31),
  ]) {
    testWidgets('All sections for a $days-day month fit at 320 dp', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 650));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await _pump(tester, _EnergyDatabase(), today: date, scale: 2);
      await _tap(tester, find.text('Měsíc'));
      await _tap(tester, _section);
      final chart = tester.widget<PairedBarChart>(_chart);
      expect(chart.groups, hasLength(days == 28 ? 4 : 5));
      expect(chart.groups.map((group) => group.tick).nonNulls, [
        '1.–7.',
        '8.–14.',
        '15.–21.',
        '22.–28.',
        if (days == 29) '29.' else if (days > 29) '29.–$days.',
      ]);
      final last = find.byKey(ValueKey(chart.groups.last.label));
      final first = find.byKey(ValueKey(chart.groups.first.label));
      final plotBounds = tester.getRect(_chart);
      expect(tester.getRect(first).left, greaterThanOrEqualTo(plotBounds.left));
      expect(tester.getRect(last).right, closeTo(plotBounds.right, .01));
      expect(
        tester.getSize(first).width,
        closeTo(tester.getSize(last).width, .01),
      );
      await _tap(tester, last);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.text(chart.groups.last.label), findsOneWidget);
      await _tap(tester, find.byTooltip('Zavřít'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'A monthly section opens daily details with zeros, gaps and future days',
    (tester) async {
      final db = _EnergyDatabase()
        ..settings = profile()
        ..intake = {'2026-12-01': 2000, '2026-12-08': 0, '2026-12-09': 1000}
        ..activity = {'2026-12-08': 100.25};
      await _pump(tester, db, today: DateTime(2026, 12, 9));
      await _tap(tester, find.text('Měsíc'));
      await _tap(tester, _section);
      final groups = tester.widget<PairedBarChart>(_chart).groups;
      expect(groups[1].first, 500);
      expect(groups[1].second, 1655.125);
      expect(groups[2].first, isNull);
      expect(groups[2].second, isNull);
      expect(find.text('1\u00a0000 / 2\u00a0000 kcal'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('8.–14. prosince 2026')));
      final dialog = find.byType(Dialog);
      Finder inDialog(String text) =>
          find.descendant(of: dialog, matching: find.text(text));
      expect(inDialog('8.–14. prosince 2026'), findsOneWidget);
      expect(
        inDialog('Hodnoty jsou v kcal. Pomlčka značí nedostupný údaj.'),
        findsNothing,
      );
      final table = find.descendant(of: dialog, matching: find.byType(Table));
      for (final heading in ['Den', 'Příjem', 'Výdej']) {
        expect(
          find.descendant(of: table, matching: find.text(heading)),
          findsOneWidget,
        );
      }
      expect(inDialog('500 kcal'), findsOneWidget);
      expect(inDialog('1\u00a0655 kcal'), findsOneWidget);
      expect(
        tester.getTopLeft(inDialog('Odhad bilance')).dy,
        closeTo(tester.getBottomLeft(table).dy, .01),
      );
      expect(inDialog('0'), findsOneWidget);
      expect(inDialog('1\u00a0705'), findsOneWidget);
      expect(inDialog('10. 12.\nBudoucí den'), findsOneWidget);
      expect(inDialog('—'), findsNWidgets(10));
      expect(inDialog('−1\u00a0155 kcal / den'), findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.byType(GoalProgressBar)),
        findsNothing,
      );
      await _tap(tester, find.byTooltip('Zavřít'));
      expect(dialog, findsNothing);
    },
  );
}

class _EnergyDatabase extends UserDatabase {
  _EnergyDatabase() : super.inMemory();

  final requests = <(String, String)>[];
  Map<String, double> intake = {};
  Map<String, double> activity = {};
  UserProfile? settings;
  Completer<_History>? pending;
  bool failure = false;

  @override
  Future<List<DiaryEntry>> getDiaryEntriesInRange(
    String startDate,
    String endDate,
  ) async => const [];

  @override
  Future<({List<BodyMeasurement> measurements, UserProfile? profile})>
  getWeightHistory() async =>
      (measurements: <BodyMeasurement>[], profile: null);

  @override
  Future<_History> getEnergyHistory(String startDate, String endDate) async {
    requests.add((startDate, endDate));
    if (failure) throw StateError('Test failure');
    final load = pending;
    if (load != null) return load.future;
    return (intake: intake, activity: activity, profile: settings);
  }
}
