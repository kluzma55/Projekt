import 'dart:async';

import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/macro_statistics.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/body_measurement.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/diary_date_header.dart';
import 'package:calculate/widgets/goal_progress_bar.dart';
import 'package:calculate/widgets/linear_over_goal_stripe_painter.dart';
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:calculate/widgets/year_axis_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'macro_statistics_test.dart' show macroProfile;

typedef _History = ({Map<String, MacroGrams> days, UserProfile? profile});

final _section = find.text('Makroživiny');
final _chart = find.byType(PairedBarChart);
final _dialog = find.byType(Dialog);

Future<void> _pump(
  WidgetTester tester,
  _MacroDatabase db, {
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

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'Returning from Today, Diary and Profile reloads the supplied database',
    (tester) async {
      final db = _MacroDatabase()..settings = macroProfile();
      final today = DateTime.now();
      final date = DiaryDateUtils.formatDateKey(today);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: TodayScreen(userDatabase: db, selectedDate: today),
        ),
      );

      Future<void> readMacros(double? protein) async {
        await _tap(tester, find.text('Přehled').last);
        expect(
          tester
              .widget<OverviewScreen>(find.byType(OverviewScreen))
              .userDatabase,
          same(db),
        );
        await _tap(tester, _section);
        final chart = tester.widget<PairedBarChart>(_chart);
        expect(chart.groups[today.weekday - 1].first, protein);
      }

      db.days[date] = (protein: 20, carbs: 30, fat: 10);
      await readMacros(20);
      await _tap(tester, find.text('Deník').last);
      db.days[date] = (protein: 35, carbs: 30, fat: 10);
      await readMacros(35);
      await _tap(tester, find.text('Profil').last);
      db.settings = macroProfile(protein: 42);
      await readMacros(35);
      expect(find.text('35 / 42 g'), findsOneWidget);
      await _tap(tester, find.text('Deník').last);
      db.days.clear();
      await readMacros(null);
      expect(db.requests, hasLength(4));
    },
  );

  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Macro charts and monthly dialog work at 320 dp and ${scale}x text',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 570));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = _MacroDatabase()
          ..settings = macroProfile()
          ..days = {
            '2026-12-01': (protein: 60, carbs: 120, fat: 60),
            '2026-12-07': (protein: 85, carbs: 160, fat: 63),
            '2026-12-08': (protein: 0, carbs: null, fat: 65),
            '2026-12-09': (protein: 85, carbs: 160, fat: 63),
            '2026-12-10': (protein: 100, carbs: 100, fat: 100),
          };
        await _pump(tester, db, scale: scale);
        expect(_chart, findsNothing);
        expect(db.requests, isEmpty);
        await _tap(tester, _section);
        var chart = tester.widget<PairedBarChart>(_chart);
        expect(chart.groups.map((group) => group.tick), [
          'Po',
          'Út',
          'St',
          'Čt',
          'Pá',
          'So',
          'Ne',
        ]);
        expect(chart.groups.map((group) => group.first), [
          85,
          0,
          85,
          null,
          null,
          null,
          null,
        ]);
        expect(chart.thirdValues, [63, 65, 63, null, null, null, null]);
        expect(chart.firstColor, AppColors.macroProtein);
        expect(chart.secondColor, AppColors.macroCarbs);
        expect(chart.thirdColor, AppColors.macroFat);
        expect(chart.goals, isEmpty);
        expect(find.text('113,3 % cíle'), findsOneWidget);
        expect(find.text('106,7 % cíle'), findsOneWidget);
        final stripe = find
            .byWidgetPredicate(
              (widget) =>
                  widget is CustomPaint &&
                  widget.painter is LinearOverGoalStripePainter,
            )
            .first;
        final progress = find.byType(GoalProgressBar).first;
        expect(tester.getRect(stripe).right, tester.getRect(progress).right);
        await _tap(tester, find.byKey(const ValueKey('8. 12. 2026')));
        expect(find.text('Sacharidy: Bez záznamu'), findsOneWidget);
        expect(find.text('100 % cíle — Cíl dosažen'), findsOneWidget);
        await _tap(tester, find.byKey(const ValueKey('8. 12. 2026')));
        expect(find.text('Sacharidy: Bez záznamu'), findsNothing);

        await _tap(tester, find.text('Měsíc'));
        chart = tester.widget<PairedBarChart>(_chart);
        expect(chart.groups.map((group) => group.tick), [
          '1.–7.',
          '8.–14.',
          '15.–21.',
          '22.–28.',
          '29.–31.',
        ]);
        expect(chart.groups[0].first, 72.5);
        expect(chart.groups[1].first, 42.5);
        expect(chart.groups[2].first, isNull);
        expect(
          find.descendant(
            of: _chart,
            matching: find.byType(SingleChildScrollView),
          ),
          findsNothing,
        );
        await _tap(tester, find.byKey(const ValueKey('8.–14. prosince 2026')));
        expect(_dialog, findsOneWidget);
        final table = find.descendant(
          of: _dialog,
          matching: find.byType(Table),
        );
        Finder value(String text) =>
            find.descendant(of: table, matching: find.text(text));
        expect(value('Bílkoviny'), findsOneWidget);
        expect(
          tester.widget<Text>(value('Bílkoviny')).style?.fontWeight,
          FontWeight.w700,
        );
        expect(
          tester.widget<Text>(value('Bílkoviny')).style?.color,
          AppColors.darkGreen,
        );
        expect(value('Sacharidy'), findsOneWidget);
        expect(value('Tuky'), findsOneWidget);
        expect(value('0'), findsOneWidget);
        expect(value('160'), findsOneWidget);
        expect(value('—'), findsNWidgets(16));
        expect(value('10. 12.\nBudoucí den'), findsOneWidget);
        final scroll = find.descendant(
          of: _dialog,
          matching: find.byType(SingleChildScrollView),
        );
        expect(scroll, findsOneWidget);
        await tester.ensureVisible(value('14. 12.\nBudoucí den'));
        expect(value('14. 12.\nBudoucí den').hitTestable(), findsOneWidget);
        await _tap(tester, find.byTooltip('Zavřít'));
        expect(_dialog, findsNothing);

        await _tap(tester, find.byTooltip('Předchozí období'));
        expect(
          find.text('V tomto období nejsou dostupné údaje o makroživinách.'),
          findsOneWidget,
        );
        await _tap(tester, find.text('Rok'));
        chart = tester.widget<PairedBarChart>(_chart);
        expect(chart.groups, hasLength(12));
        expect(chart.groups.last.first, 57.5);
        expect(find.byType(YearAxisLabels), findsOneWidget);
        expect(
          find.descendant(
            of: _chart,
            matching: find.byType(SingleChildScrollView),
          ),
          findsNothing,
        );
        await _tap(tester, find.byKey(const ValueKey('Prosinec 2026')));
        expect(find.text('Bílkoviny: 58 / 50 g'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Retries a load error and omits unavailable goals', (
    tester,
  ) async {
    final db = _MacroDatabase()
      ..failure = true
      ..settings = macroProfile(protein: 0, carbs: -1, fat: double.nan)
      ..days = {'2026-12-09': (protein: 5, carbs: 15, fat: 6)};
    await _pump(tester, db);
    await _tap(tester, _section);
    expect(find.text('Makroživiny se nepodařilo načíst.'), findsOneWidget);
    db.failure = false;
    await _tap(tester, find.text('Zkusit znovu'));
    expect(find.text('5 g'), findsOneWidget);
    expect(tester.widget<PairedBarChart>(_chart).scale.maximum, 15);
    expect(find.text('Cíl není nastavený.'), findsNWidgets(3));
    expect(find.byType(GoalProgressBar), findsNothing);
  });

  testWidgets('Ignores a stale request after a period switch', (tester) async {
    final old = Completer<_History>();
    final db = _MacroDatabase()..pending = old;
    await _pump(tester, db);
    await tester.ensureVisible(_section);
    await tester.tap(_section);
    await tester.pump(const Duration(milliseconds: 300));
    db.pending = null;
    await _tap(tester, find.text('Měsíc'));
    expect(tester.widget<PairedBarChart>(_chart).groups, hasLength(5));
    old.complete((
      days: {'2026-12-09': (protein: 500.0, carbs: 500.0, fat: 500.0)},
      profile: null,
    ));
    await tester.pumpAndSettle();
    expect(tester.widget<PairedBarChart>(_chart).groups.last.first, isNull);
    expect(find.text('500 g'), findsNothing);
  });
}

class _MacroDatabase extends UserDatabase {
  _MacroDatabase() : super.inMemory();

  final requests = <(String, String)>[];
  Map<String, MacroGrams> days = {};
  UserProfile? settings;
  bool failure = false;

  @override
  Future<UserProfile?> getUserProfile() async => settings;

  @override
  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async => [];

  @override
  Future<List<DiaryEntry>> getDiaryEntriesInRange(
    String startDate,
    String endDate,
  ) async => const [];

  @override
  Future<({double pureWaterMl, double otherDrinksMl})>
  getHydrationSummaryByDate(String date) async =>
      (pureWaterMl: 0.0, otherDrinksMl: 0.0);

  @override
  Future<List<ActivityLog>> getActivityLogsByDate(String date) async => [];

  @override
  Future<double> getTotalBurnedKcalByDate(String date) async => 0;
  Completer<_History>? pending;

  @override
  Future<({List<BodyMeasurement> measurements, UserProfile? profile})>
  getWeightHistory() async =>
      (measurements: <BodyMeasurement>[], profile: null);

  @override
  Future<_History> getMacroHistory(String startDate, String endDate) async {
    requests.add((startDate, endDate));
    if (failure) throw StateError('Test failure');
    final load = pending;
    if (load != null) return load.future;
    return (days: days, profile: settings);
  }
}
