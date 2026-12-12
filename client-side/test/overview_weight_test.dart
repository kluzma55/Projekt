import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/tables/body_measurement.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/edit_weight_dialog.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/weight_chart.dart';
import 'package:calculate/widgets/year_axis_labels.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _weightField = find.byKey(const ValueKey('measurement-weight'));

Future<void> _pump(
  WidgetTester tester,
  _WeightDatabase db, {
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
      currentDateProvider: () => DateTime(2024, 2, 28),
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
    'Renders only real points and shows the exact selected measurement',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final db = _WeightDatabase();
      await _pump(tester, db);
      await tester.pumpAndSettle();
      expect(find.text('Zatím nemáte žádné měření hmotnosti.'), findsOneWidget);
      expect(find.byType(WeightChart), findsNothing);

      await db.insertBodyMeasurement(
        BodyMeasurement(date: '2024-02-26', weightKg: 74.23),
      );
      await db.insertBodyMeasurement(
        BodyMeasurement(date: '2024-02-20', weightKg: 76.77),
      );
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, db);
      await tester.pumpAndSettle();
      final chart = find.byType(WeightChart);
      expect(tester.widget<WeightChart>(chart).series.points, hasLength(1));
      expect(find.text('—'), findsOneWidget);
      expect(find.text('za týden'), findsOneWidget);
      expect(find.text('74,23 kg'), findsOneWidget);
      expect(find.text('72 kg'), findsOneWidget);
      expect(find.text('Aktuální'), findsOneWidget);
      expect(find.text('Cíl'), findsOneWidget);
      expect(find.text('+2,23 kg'), findsNothing);
      final plot = find.descendant(
        of: chart,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter?.semanticsBuilder != null,
        ),
      );
      final semantics = tester
          .widget<CustomPaint>(plot)
          .painter!
          .semanticsBuilder!(tester.getSize(plot));
      expect(semantics, hasLength(1));
      await tester.ensureVisible(plot);
      final chartPoint = tester.getTopLeft(plot) + semantics.single.rect.center;
      await tester.tapAt(chartPoint);
      await tester.pumpAndSettle();
      expect(find.text('26. 2. 2024 · 74,23 kg'), findsOneWidget);
      await tester.tapAt(chartPoint);
      await tester.pumpAndSettle();
      expect(find.text('26. 2. 2024 · 74,23 kg'), findsNothing);
      await tester.tapAt(chartPoint);
      await tester.pumpAndSettle();

      await _tap(tester, find.text('Měsíc'));
      expect(find.text('26. 2. 2024 · 74,23 kg'), findsNothing);
      expect(
        tester.widget<WeightChart>(chart).series.chartPoints,
        hasLength(2),
      );
      expect(find.text('29.'), findsOneWidget);
      expect(find.text('28.'), findsNothing);
      await _tap(tester, find.text('Rok'));
      final axis = find.byType(YearAxisLabels);
      Finder monthLabel(int month) =>
          find.descendant(of: axis, matching: find.text('$month'));
      final centers = List.generate(
        12,
        (index) => tester.getCenter(monthLabel(index + 1)).dx,
      );
      final gap = centers[1] - centers.first;
      for (var index = 1; index < centers.length; index++) {
        expect(centers[index] - centers[index - 1], closeTo(gap, 0.001));
        expect(
          tester.getRect(monthLabel(index)).right,
          lessThanOrEqualTo(tester.getRect(monthLabel(index + 1)).left + 0.001),
        );
      }
      final yearPoint = tester
          .widget<CustomPaint>(plot)
          .painter!
          .semanticsBuilder!(tester.getSize(plot))
          .single
          .rect
          .center;
      final yearAxis = tester.getRect(axis).shift(-tester.getTopLeft(plot));
      expect(
        yearPoint.dx,
        closeTo(yearAxis.left + 1.5 / 12 * yearAxis.width, 0.001),
      );
      await tester.tapAt(tester.getTopLeft(plot) + yearPoint);
      await tester.pumpAndSettle();
      expect(find.text('Únor 2024 · Průměr 75,5 kg'), findsOneWidget);
      await _tap(tester, find.byTooltip('Předchozí období'));
      expect(
        find.text('V tomto období nemáte žádné měření hmotnosti.'),
        findsOneWidget,
      );
      expect(find.text('74,23 kg'), findsOneWidget);
    },
  );

  testWidgets('Weight card updates the signed delta when changing periods', (
    tester,
  ) async {
    final db = _WeightDatabase()..targetWeightKg = null;
    for (final (date, weight) in [
      ('2024-01-02', 74.5),
      ('2024-02-01', 74.0),
      ('2024-02-19', 74.5),
      ('2024-02-25', 74.5),
      ('2024-02-26', 75.0),
      ('2024-02-28', 74.5),
    ]) {
      await db.insertBodyMeasurement(
        BodyMeasurement(date: date, weightKg: weight),
      );
    }
    await _pump(tester, db);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('74,5 kg')).dy,
      tester.getTopLeft(find.text('Nenastavena')).dy,
    );
    expect(find.text('−0,5 kg'), findsOneWidget);
    expect(find.text('za týden'), findsOneWidget);
    expect(find.text('Rozdíl oproti cíli'), findsNothing);
    await _tap(tester, find.byTooltip('Předchozí období'));
    expect(find.text('0 kg'), findsOneWidget);
    await _tap(tester, find.text('Měsíc'));
    expect(find.text('+0,5 kg'), findsOneWidget);
    expect(find.text('za měsíc'), findsOneWidget);
    await _tap(tester, find.text('Rok'));
    expect(find.text('0 kg'), findsOneWidget);
    expect(find.text('za rok'), findsOneWidget);
  });

  testWidgets(
    'Validates input, prevents future dates and preserves the form on failure',
    (tester) async {
      final db = _WeightDatabase();
      await _pump(tester, db);
      await tester.pumpAndSettle();
      await _tap(tester, find.byTooltip('Přidat hmotnost'));
      expect(find.text('Zrušit'), findsNothing);
      expect(find.byTooltip('Zavřít'), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(FilledButton, 'Uložit')).width,
        tester.getSize(_weightField).width,
      );
      await _tap(tester, find.text('Uložit'));
      expect(find.text('Zadejte hmotnost.'), findsOneWidget);
      await tester.enterText(_weightField, '501');
      await _tap(tester, find.text('Uložit'));
      expect(find.text('1–500 kg'), findsOneWidget);
      await tester.enterText(_weightField, '75.125');
      expect(
        tester.widget<TextFormField>(_weightField).controller!.text,
        '501',
      );

      await tester.enterText(_weightField, '75,12');
      await _tap(tester, find.text('28. 2. 2024'));
      final futureDay = find.byKey(const ValueKey('calendar_day_29'));
      expect(tester.widget<InkWell>(futureDay).onTap, isNull);
      await _tap(tester, find.byKey(const ValueKey('calendar_day_27')));
      await _tap(tester, find.byKey(const ValueKey('calendar_confirm_button')));
      expect(find.text('27. 2. 2024'), findsOneWidget);

      db.failSave = true;
      await _tap(tester, find.text('Uložit'));
      expect(
        find.text('Hmotnost se nepodařilo uložit. Zkuste to znovu.'),
        findsOneWidget,
      );
      expect(
        tester.widget<TextFormField>(_weightField).controller!.text,
        '75,12',
      );
      expect(find.text('27. 2. 2024'), findsOneWidget);
      expect(db.measurements, isEmpty);

      db.failSave = false;
      await _tap(tester, find.text('Uložit'));
      expect(find.byType(EditWeightDialog), findsNothing);
      expect(find.text('Hmotnost byla uložena.'), findsOneWidget);
      expect(db.measurements.single.date, '2024-02-27');
      expect(db.measurements.single.weightKg, 75.12);
      expect(find.text('75,12 kg'), findsOneWidget);
    },
  );

  testWidgets('Edits a stored measurement and requires deletion confirmation', (
    tester,
  ) async {
    final db = _WeightDatabase();
    await db.insertBodyMeasurement(
      BodyMeasurement(date: '2024-02-27', weightKg: 75.12),
    );
    await _pump(tester, db);
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Spravovat měření'));
    await _tap(tester, find.byTooltip('Upravit měření'));
    await _tap(tester, find.text('Uložit'));
    expect(find.byType(EditWeightDialog), findsNothing);
    expect(find.text('Hmotnost byla uložena.'), findsNothing);
    await _tap(tester, find.byTooltip('Upravit měření'));
    await tester.enterText(_weightField, '74.5');
    await _tap(tester, find.text('Uložit'));
    final list = find.byType(Dialog);
    final weight = find.descendant(of: list, matching: find.text('74,5 kg'));
    final date = find.descendant(of: list, matching: find.text('27. 2. 2024'));
    expect(tester.getTopLeft(weight).dy, lessThan(tester.getTopLeft(date).dy));
    expect(db.measurements.single.weightKg, 74.5);

    await _tap(tester, find.byTooltip('Smazat měření'));
    expect(
      tester.getSize(find.widgetWithText(OutlinedButton, 'Zrušit')).width,
      tester.getSize(find.widgetWithText(FilledButton, 'Smazat')).width,
    );
    await _tap(tester, find.text('Zrušit'));
    expect(db.measurements, hasLength(1));
    await _tap(tester, find.byTooltip('Smazat měření'));
    await _tap(tester, find.text('Smazat'));
    expect(db.measurements, isEmpty);
    await _tap(tester, find.byTooltip('Zavřít'));
    expect(find.byType(WeightChart), findsNothing);
    expect(find.text('Zatím nemáte žádné měření hmotnosti.'), findsOneWidget);
  });

  testWidgets('Chart and form work on a small screen with large text', (
    tester,
  ) async {
    final db = _WeightDatabase();
    await db.insertBodyMeasurement(
      BodyMeasurement(date: '2024-02-27', weightKg: 75),
    );
    await tester.binding.setSurfaceSize(const Size(320, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await _pump(tester, db, scale: 2);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Rok'));
    expect(find.byType(WeightChart), findsOneWidget);
    final yearAxis = find.byType(YearAxisLabels);
    final months = find.descendant(of: yearAxis, matching: find.byType(Text));
    expect(months.evaluate().length, inInclusiveRange(2, 11));
    await _tap(tester, find.byTooltip('Přidat hmotnost'));
    await _tap(tester, find.text('Uložit'));
    expect(find.text('Zadejte hmotnost.'), findsOneWidget);
    await _tap(tester, find.byTooltip('Zavřít'));
    for (var day = 1; day <= 20; day++) {
      await db.insertBodyMeasurement(
        BodyMeasurement(
          date: '2024-02-${day.toString().padLeft(2, '0')}',
          weightKg: 76,
        ),
      );
    }
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, db, scale: 2);
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Spravovat měření'));
    final list = find.byType(ListView);
    await tester.scrollUntilVisible(
      find.text('1. 2. 2024'),
      120,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(find.text('Uložená měření').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _WeightDatabase extends UserDatabase {
  _WeightDatabase() : super.inMemory();

  final measurements = <BodyMeasurement>[];
  bool failSave = false;
  double? targetWeightKg = 72;
  int _nextId = 0;

  @override
  Future<({List<BodyMeasurement> measurements, UserProfile? profile})>
  getWeightHistory() async => (
    measurements: measurements.toList(),
    profile: UserProfile(
      name: 'Test',
      age: 30,
      gender: 'F',
      weightKg: 80,
      targetWeightKg: targetWeightKg,
      heightCm: 170,
      dailyKcalGoal: 1950,
      dailyProteinGoal: 120,
      dailyCarbsGoal: 225,
      dailyFatGoal: 65,
      dailyWaterGoalMl: 2000,
    ),
  );

  @override
  Future<int> insertBodyMeasurement(BodyMeasurement measurement) async {
    if (failSave) throw StateError('Test failure');
    final id = ++_nextId;
    measurements.add(measurement.copyWith(id: id));
    return id;
  }

  @override
  Future<int> updateBodyMeasurement(BodyMeasurement measurement) async {
    measurements[measurements.indexWhere((item) => item.id == measurement.id)] =
        measurement;
    return 1;
  }

  @override
  Future<int> deleteBodyMeasurement(int id) async {
    measurements.removeWhere((item) => item.id == id);
    return 1;
  }
}
