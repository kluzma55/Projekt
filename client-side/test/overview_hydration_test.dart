import 'dart:async';

import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/hydration_statistics.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/body_measurement.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/app_tokens.dart';
import 'package:calculate/widgets/chart_goal_line.dart';
import 'package:calculate/widgets/diary_date_header.dart';
import 'package:calculate/widgets/goal_progress_bar.dart';
import 'package:calculate/widgets/linear_over_goal_stripe_painter.dart';
import 'package:calculate/widgets/overview_hydration_section.dart';
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'macro_statistics_test.dart' show macroProfile;

typedef _History = ({Map<String, HydrationAmounts> days, double? goalMl});

final _section = find.text('Pitný režim');
final _chart = find.byType(PairedBarChart);
final _dialog = find.byType(Dialog);
final _goalLabel = find.descendant(
  of: find.byType(OverviewHydrationSection),
  matching: find.text('Cíl'),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _pump(
  WidgetTester tester,
  _HydrationDatabase db, {
  double scale = 1,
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
      currentDateProvider: () => DateTime(2026, 12, 9),
    ),
  ),
);

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('Chart and detail at 320 dp and ${scale}x text', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 570));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = _HydrationDatabase()
        ..days.addAll({
          '2026-12-01': (pureWaterMl: 1700, otherDrinksMl: 550),
          '2026-12-08': (pureWaterMl: 0, otherDrinksMl: 400),
          '2026-12-09': (pureWaterMl: 0, otherDrinksMl: 0),
        });
      await _pump(tester, db, scale: scale);
      expect(_chart, findsNothing);
      await _tap(tester, _section);

      PairedBarChart chart() {
        expect(find.byType(ChartGoalSwatch), findsOneWidget);
        expect(_goalLabel, findsOneWidget);
        expect(
          find.descendant(of: _chart, matching: find.byType(Scrollable)),
          findsNothing,
        );
        final chart = tester.widget<PairedBarChart>(_chart);
        expect(chart.stacked, isTrue);
        expect(chart.goals.single.value, 2000);
        expect(chart.goals.single.color, AppColors.waterGoalBlue);
        expect(chart.goals.single.gap, greaterThan(0));
        expect(chart.scale.maximum, greaterThanOrEqualTo(2000));
        expect(chart.scale.ticks.first, 0);
        for (final label in ['0', 'ml']) {
          expect(
            find.descendant(of: _chart, matching: find.text(label)),
            findsNothing,
          );
        }
        if (scale == 1) {
          expect(
            find.descendant(
              of: _chart,
              matching: find.text(chart.tickLabel(chart.scale.maximum)),
            ),
            findsOneWidget,
          );
        }
        return chart;
      }

      var groups = chart().groups;
      if (scale == 1) {
        for (final label in ['500', '1\u00a0000', '1\u00a0500', '2\u00a0000']) {
          expect(
            find.descendant(of: _chart, matching: find.text(label)),
            findsOneWidget,
          );
        }
      }
      expect(groups, hasLength(7));
      expect(groups.first.first, isNull);
      expect(groups[1].second, 400);
      expect(groups[2].first, 0);
      expect(groups.last.first, isNull);
      await _tap(tester, find.byKey(ValueKey(groups.first.label)));
      expect(find.text('Tekutiny: Bez záznamu'), findsOneWidget);
      await _tap(tester, find.byKey(ValueKey(groups.first.label)));
      expect(find.text('Tekutiny: Bez záznamu'), findsNothing);
      expect(chart().selected, isNull);

      await _tap(tester, find.text('Měsíc'));
      groups = chart().groups;
      expect(groups.map((group) => group.tick), [
        '1.–7.',
        '8.–14.',
        '15.–21.',
        '22.–28.',
        '29.–31.',
      ]);
      expect(chart().scale.maximum, greaterThanOrEqualTo(2250));
      await _tap(tester, find.byKey(ValueKey(groups[1].label)));
      expect(_dialog, findsOneWidget);
      expect(
        find.descendant(
          of: _dialog,
          matching: find.text('8.–14. prosince 2026'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: _dialog, matching: find.text('400')),
        findsWidgets,
      );
      expect(
        find.descendant(of: _dialog, matching: find.text('0')),
        findsWidgets,
      );
      expect(
        find.descendant(of: _dialog, matching: find.text('—')),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: _dialog,
          matching: find.textContaining('Budoucí den'),
        ),
        findsWidgets,
      );
      await _tap(tester, find.byTooltip('Zavřít'));
      expect(_dialog, findsNothing);

      await _tap(tester, find.text('Rok'));
      groups = chart().groups;
      expect(groups, hasLength(12));
      expect(groups.last.second, closeTo(950 / 3, 0.0001));
      await _tap(tester, find.byKey(ValueKey(groups.last.label)));
      expect(find.text('Prosinec 2026'), findsWidgets);
      await _tap(tester, find.byTooltip('Předchozí období'));
      expect(chart().groups.every((group) => group.first == null), isTrue);
      expect(
        find.text('V tomto období nejsou dostupné údaje o pitném režimu.'),
        findsOneWidget,
      );
      expect(find.byType(GoalProgressBar), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'Segments and stripes show the true overage and invalid goals have no line',
    (tester) async {
      final db = _HydrationDatabase()
        ..days['2026-12-09'] = (pureWaterMl: 1700, otherDrinksMl: 550);
      await _pump(tester, db);
      await _tap(tester, _section);
      final progress = tester.widget<GoalProgressBar>(
        find.byType(GoalProgressBar),
      );
      expect(progress.secondaryColor, AppColors.lightBlue);
      expect(progress.primaryShare, closeTo(1700 / 2250, 0.0001));
      expect(find.text('112,5 % cíle'), findsOneWidget);
      expect(find.text('Překročeno o 250 ml'), findsOneWidget);
      for (final value in ['1\u00a0700 ml', '550 ml']) {
        expect(
          tester.widget<Text>(find.text(value)).style,
          AppTextStyles.fieldLabel,
        );
      }
      final divider = find.descendant(
        of: find.byType(OverviewHydrationSection),
        matching: find.byType(Divider),
      );
      expect(tester.widget<Divider>(divider).color, AppColors.border);
      expect(
        tester.getBottomLeft(divider).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.text('1\u00a0700 ml')).dy),
      );
      final stripes = find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter is LinearOverGoalStripePainter,
      );
      expect(stripes, findsOneWidget);
      expect(
        tester.getRect(stripes).right,
        tester.getRect(find.byType(GoalProgressBar)).right,
      );

      await _tap(tester, _section);
      db.goal = double.nan;
      await _tap(tester, _section);
      expect(tester.widget<PairedBarChart>(_chart).goals, isEmpty);
      expect(find.byType(ChartGoalSwatch), findsNothing);
      expect(_goalLabel, findsNothing);
      expect(find.byType(GoalProgressBar), findsNothing);
    },
  );

  testWidgets('Today, Diary and Profile return to a fresh hydration history', (
    tester,
  ) async {
    final db = _HydrationDatabase();
    final today = DateTime.now();
    final date = DiaryDateUtils.formatDateKey(today);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TodayScreen(userDatabase: db, selectedDate: today),
      ),
    );

    Future<void> readHydration(
      double? water,
      double? other,
      double goal,
    ) async {
      await _tap(tester, find.text('Přehled').last);
      expect(
        tester.widget<OverviewScreen>(find.byType(OverviewScreen)).userDatabase,
        same(db),
      );
      await _tap(tester, _section);
      final chart = tester.widget<PairedBarChart>(_chart);
      final group = chart.groups[today.weekday - 1];
      expect(group.first, water);
      expect(group.second, other);
      expect(chart.goals.single.value, goal);
    }

    db.days[date] = (pureWaterMl: 400, otherDrinksMl: 0);
    await readHydration(400, 0, 2000);
    await _tap(tester, find.text('Deník').last);
    db.days[date] = (pureWaterMl: 400, otherDrinksMl: 200);
    await readHydration(400, 200, 2000);
    await _tap(tester, find.text('Profil').last);
    db.goal = 3000;
    await readHydration(400, 200, 3000);
    await _tap(tester, find.text('Dnes').last);
    db.days.clear();
    await readHydration(null, null, 3000);
  });
  testWidgets('Ignores stale history and allows retry after an error', (
    tester,
  ) async {
    final oldRequest = Completer<_History>();
    final db = _HydrationDatabase()..pending = oldRequest.future;
    await _pump(tester, db);
    await tester.ensureVisible(_section);
    await tester.tap(_section);
    await tester.pump(const Duration(milliseconds: 300));
    db.pending = null;
    db.failure = true;
    await _tap(tester, find.text('Měsíc'));
    expect(find.text('Pitný režim se nepodařilo načíst.'), findsOneWidget);
    db.failure = false;
    await _tap(tester, find.text('Zkusit znovu'));
    oldRequest.complete((
      days: {'2026-12-09': (pureWaterMl: 300.0, otherDrinksMl: 0.0)},
      goalMl: 800.0,
    ));
    await tester.pumpAndSettle();
    final chart = tester.widget<PairedBarChart>(_chart);
    expect(chart.groups, hasLength(5));
    expect(chart.groups.every((group) => group.first == null), isTrue);
    expect(chart.goals.single.value, 2000);
  });
}

class _HydrationDatabase extends UserDatabase {
  _HydrationDatabase() : super.inMemory();

  final days = <String, HydrationAmounts>{};
  double? goal = 2000;
  Future<_History>? pending;
  bool failure = false;

  @override
  Future<UserProfile?> getUserProfile() async => macroProfile();

  @override
  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async => [];

  @override
  Future<List<DiaryEntry>> getDiaryEntriesInRange(
    String startDate,
    String endDate,
  ) async => const [];

  @override
  Future<HydrationAmounts> getHydrationSummaryByDate(String date) async =>
      days[date] ?? (pureWaterMl: 0.0, otherDrinksMl: 0.0);

  @override
  Future<List<ActivityLog>> getActivityLogsByDate(String date) async => [];

  @override
  Future<double> getTotalBurnedKcalByDate(String date) async => 0;

  @override
  Future<({List<BodyMeasurement> measurements, UserProfile? profile})>
  getWeightHistory() async =>
      (measurements: <BodyMeasurement>[], profile: null);

  @override
  Future<_History> getHydrationHistory(String startDate, String endDate) async {
    if (failure) throw StateError('Test failure');
    final request = pending;
    if (request != null) return request;
    return (
      days: Map.fromEntries(
        days.entries.where(
          (entry) =>
              entry.key.compareTo(startDate) >= 0 &&
              entry.key.compareTo(endDate) <= 0,
        ),
      ),
      goalMl: goal,
    );
  }
}
