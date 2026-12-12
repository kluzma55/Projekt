import 'dart:async';

import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/activity_statistics.dart';
import 'package:calculate/models/in_memory/hydration_statistics.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/body_measurement.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/chart_goal_line.dart';
import 'package:calculate/widgets/diary_date_header.dart';
import 'package:calculate/widgets/linear_over_goal_stripe_painter.dart';
import 'package:calculate/widgets/overview_activity_section.dart';
import 'package:calculate/widgets/overview_stat_widgets.dart';
import 'package:calculate/widgets/paired_bar_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'activity_statistics_test.dart' show activityProfile;

final _section = find.byType(OverviewActivitySection);
final _chart = find.byType(PairedBarChart);
final _dialog = find.byType(Dialog);
typedef _History = ({
  Map<String, ActivityDayTotals> days,
  UserProfile? profile,
});

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'Activity charts and details fit at 320 dp and ${scale}x text',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 570));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final db = _ActivityDatabase()
          ..days.addAll({
            '2026-12-01': (count: 2, minutes: 45, timedCount: 2, kcal: 400),
            '2026-12-08': (count: 2, minutes: 90, timedCount: 2, kcal: 450.25),
            '2026-12-09': (count: 1, minutes: 0, timedCount: 1, kcal: 0),
          });
        await tester.pumpWidget(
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
        expect(_chart, findsNothing);
        await _tap(tester, find.text('Aktivity'));

        PairedBarChart chart() {
          expect(find.byType(ChartGoalSwatch), findsOneWidget);
          expect(
            find.descendant(of: _chart, matching: find.byType(Scrollable)),
            findsNothing,
          );
          final chart = tester.widget<PairedBarChart>(_chart);
          expect(chart.singleSeries, isTrue);
          expect(chart.goals.single.color, AppColors.darkGreen);
          expect(
            chart.scale.maximum,
            greaterThanOrEqualTo(chart.goals.single.value),
          );
          return chart;
        }

        var groups = chart().groups;
        final goal = chart().goals.single.value;
        expect(groups, hasLength(7));
        expect(groups.first.first, isNull);
        expect(groups[1].first, 450.25);
        expect(groups[2].first, 0);
        final axisLabels = find.descendant(
          of: find.byType(OverviewYAxisLabel),
          matching: find.byType(Text),
        );
        final rightEdge = tester.getRect(axisLabels.first).right;
        for (final label in tester.widgetList<Text>(axisLabels)) {
          expect(
            tester.getRect(find.byWidget(label)).right,
            closeTo(rightEdge, 0.01),
          );
        }
        final summary = find.byType(OverviewGoalValue);
        final label = find.descendant(
          of: summary,
          matching: find.text('Aktivní výdej'),
        );
        final info = find.descendant(
          of: summary,
          matching: find.byIcon(Icons.info_outline),
        );
        final value = find.descendant(
          of: summary,
          matching: find.text('225 / 1\u00a0048 kcal'),
        );
        expect(
          tester.getCenter(info).dy,
          closeTo(tester.getCenter(label).dy, 0.01),
        );
        expect(
          tester.getCenter(value).dy,
          closeTo(tester.getCenter(label).dy, 0.01),
        );
        await _tap(tester, find.byKey(ValueKey(groups[1].label)));
        expect(
          find.text('Aktivní výdej: 450 / 1\u00a0048 kcal'),
          findsOneWidget,
        );
        expect(find.text('1 h 30 min'), findsWidgets);
        expect(find.text('Aktivní energie'), findsOneWidget);
        await _tap(tester, find.byKey(ValueKey(groups.last.label)));
        expect(find.text('Budoucí období'), findsOneWidget);
        expect(find.text('Aktivní výdej: 450 / 1\u00a0048 kcal'), findsNothing);
        expect(chart().selected, 6);
        await _tap(tester, find.byKey(ValueKey(groups.last.label)));
        expect(find.text('Budoucí období'), findsNothing);
        expect(chart().selected, isNull);
        await _tap(tester, find.byKey(ValueKey(groups.last.label)));
        final title = find.text('Aktivity');
        await tester.ensureVisible(title);
        await tester.tap(title);
        await tester.pump(const Duration(milliseconds: 40));
        await _tap(tester, title);
        expect(chart().selected, isNull);
        await _tap(tester, find.byKey(ValueKey(groups.last.label)));

        await _tap(
          tester,
          find.byTooltip('Jak se počítá cíl aktivního výdeje'),
        );
        expect(find.text('Cíl aktivního výdeje'), findsNWidgets(2));
        expect(find.text('2\u00a0500 kcal'), findsOneWidget);
        expect(find.text('−1\u00a0452 kcal'), findsOneWidget);
        final result = tester.widget<Text>(find.text('1\u00a0048 kcal'));
        expect(result.style?.fontWeight, FontWeight.w700);
        expect(result.textAlign, TextAlign.end);
        expect(
          find.text(
            'Denní průměr zahrnuje pouze dny se zaznamenanou aktivitou.',
          ),
          findsOneWidget,
        );
        await _tap(tester, find.byTooltip('Zavřít'));
        await _tap(tester, find.text('Měsíc'));
        expect(chart().selected, isNull);
        expect(chart().goals.single.value, goal);
        groups = chart().groups;
        expect(groups, hasLength(5));
        expect(groups[1].first, 225.125);
        await _tap(tester, find.byKey(ValueKey(groups[1].label)));
        Finder inside(Finder finder) =>
            find.descendant(of: _dialog, matching: finder);
        expect(inside(find.text('8.–14. prosince 2026')), findsOneWidget);
        expect(inside(find.text('1 h 30 min')), findsNWidgets(2));
        expect(inside(find.text('450')), findsOneWidget);
        expect(inside(find.text('0')), findsWidgets);
        expect(inside(find.text('—')), findsWidgets);
        expect(inside(find.textContaining('Budoucí den')), findsWidgets);
        expect(inside(find.text('225 kcal')), findsOneWidget);
        await _tap(tester, find.byTooltip('Zavřít'));
        expect(_dialog, findsNothing);

        await _tap(tester, find.text('Rok'));
        expect(chart().goals.single.value, goal);
        groups = chart().groups;
        expect(groups, hasLength(12));
        expect(groups.last.first, closeTo(850.25 / 3, 0.0001));
        await _tap(tester, find.byKey(ValueKey(groups.last.label)));
        expect(find.text('Celkem za měsíc'), findsOneWidget);
        expect(find.text('2 h 15 min'), findsNWidgets(2));
        await _tap(tester, find.byTooltip('Předchozí období'));
        expect(chart().selected, isNull);
        expect(
          find.text('V tomto období nejsou zaznamenané žádné aktivity.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'Activity data and goals refresh through Today, Diary and Profile',
    (tester) async {
      final db = _ActivityDatabase();
      final today = DateTime.now();
      final key = DiaryDateUtils.formatDateKey(today);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: TodayScreen(userDatabase: db, selectedDate: today),
        ),
      );

      Future<PairedBarChart> readActivity(double? kcal) async {
        await _tap(tester, find.text('Přehled').last);
        expect(
          tester.widget<OverviewActivitySection>(_section).database,
          same(db),
        );
        await _tap(tester, find.text('Aktivity'));
        final chart = tester.widget<PairedBarChart>(_chart);
        expect(chart.groups[today.weekday - 1].first, kcal);
        return chart;
      }

      db.days[key] = (count: 2, minutes: 75, timedCount: 2, kcal: 1500);
      final first = await readActivity(1500);
      expect(find.textContaining('Překročeno o'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint &&
              widget.painter is LinearOverGoalStripePainter,
        ),
        findsOneWidget,
      );
      await _tap(tester, find.text('Deník').last);
      db.days[key] = (count: 1, minutes: 15, timedCount: 1, kcal: 225);
      await readActivity(225);
      await _tap(tester, find.text('Profil').last);
      db.profile = activityProfile(goal: 2600);
      expect(
        (await readActivity(225)).goals.single.value,
        first.goals.single.value + 100,
      );
      final goalInfo = find.byTooltip('Jak se počítá cíl aktivního výdeje');
      await _tap(tester, goalInfo);
      expect(find.text('2\u00a0600 kcal'), findsOneWidget);
      expect(find.text('1\u00a0148 kcal'), findsOneWidget);
      await _tap(tester, find.byTooltip('Zavřít'));
      await _tap(tester, find.text('Dnes').last);
      db.days.clear();
      db.profile = activityProfile(goal: 1000);
      expect((await readActivity(null)).goals, isEmpty);
      expect(find.byType(ChartGoalSwatch), findsNothing);
      await _tap(tester, goalInfo);
      expect(find.textContaining('V Profilu chybí údaje'), findsOneWidget);
      expect(
        find.descendant(of: _dialog, matching: find.textContaining('kcal')),
        findsNothing,
      );
    },
  );
  testWidgets(
    'Switching periods discards an older load and a failure can be retried',
    (tester) async {
      final old = Completer<_History>();
      final db = _ActivityDatabase()..pending = old.future;
      await tester.pumpWidget(
        MaterialApp(
          home: OverviewScreen(
            userDatabase: db,
            currentDateProvider: () => DateTime(2026, 12, 9),
          ),
        ),
      );
      final title = find.text('Aktivity');
      await tester.ensureVisible(title);
      await tester.tap(title);
      await tester.pump(const Duration(milliseconds: 300));
      db.pending = null;
      db.failure = true;
      await _tap(tester, find.text('Měsíc'));
      expect(find.text('Aktivity se nepodařilo načíst.'), findsOneWidget);
      db.failure = false;
      await _tap(tester, find.text('Zkusit znovu'));
      old.complete((
        days: {
          '2026-12-09': (count: 1, minutes: 0, timedCount: 1, kcal: 4000.0),
        },
        profile: db.profile,
      ));
      await tester.pumpAndSettle();
      final chart = tester.widget<PairedBarChart>(_chart);
      expect(chart.groups, hasLength(5));
      expect(chart.groups.every((group) => group.first == null), isTrue);
    },
  );
}

class _ActivityDatabase extends UserDatabase {
  _ActivityDatabase() : super.inMemory();

  final days = <String, ActivityDayTotals>{};
  UserProfile? profile = activityProfile();
  Future<_History>? pending;
  bool failure = false;

  @override
  Future<UserProfile?> getUserProfile() async => profile;

  @override
  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async => [];

  @override
  Future<HydrationAmounts> getHydrationSummaryByDate(String date) async =>
      (pureWaterMl: 0.0, otherDrinksMl: 0.0);

  @override
  Future<List<ActivityLog>> getActivityLogsByDate(String date) async => [];

  @override
  Future<double> getTotalBurnedKcalByDate(String date) async => 0;

  @override
  Future<({List<BodyMeasurement> measurements, UserProfile? profile})>
  getWeightHistory() async =>
      (measurements: <BodyMeasurement>[], profile: null);

  @override
  Future<_History> getActivityHistory(String startDate, String endDate) async {
    if (failure) throw StateError('Test failure');
    final old = pending;
    if (old != null) return old;
    return (
      days: Map.fromEntries(
        days.entries.where(
          (entry) =>
              entry.key.compareTo(startDate) >= 0 &&
              entry.key.compareTo(endDate) <= 0,
        ),
      ),
      profile: profile,
    );
  }
}
