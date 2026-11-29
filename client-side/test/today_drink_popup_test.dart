import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/daily_progress_rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserDatabase implements UserDatabase {
  final Map<String, double> pureWaterByDate = {};
  final List<DiaryEntry> diaryEntries = [];

  @override
  Future<double> adjustPureWater({
    required String date,
    required double deltaMl,
  }) async {
    final current = pureWaterByDate[date] ?? 0.0;
    final next = (current + deltaMl).clamp(0.0, double.infinity);
    if (next <= 0) {
      pureWaterByDate.remove(date);
      return 0.0;
    }
    pureWaterByDate[date] = next;
    return next;
  }

  @override
  Future<({double pureWaterMl, double otherDrinksMl})>
      getHydrationSummaryByDate(String date) async {
    final pure = pureWaterByDate[date] ?? 0.0;
    final other = diaryEntries
        .where((e) => e.date == date && e.isFluidIntake)
        .fold<double>(0.0, (sum, e) => sum + e.amount);
    return (pureWaterMl: pure, otherDrinksMl: other);
  }

  @override
  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async {
    return diaryEntries.where((e) => e.date == date).toList();
  }

  @override
  Future<double> getTotalBurnedKcalByDate(String date) async => 0.0;

  @override
  Future<UserProfile?> getUserProfile() async => null;

  @override
  Future<int> insertActivityLog(ActivityLog log) async => 1;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  final testDate = DateTime(2026, 11, 29);
  const testDateKey = '2026-11-29';

  late _FakeUserDatabase fakeDb;

  setUp(() {
    fakeDb = _FakeUserDatabase();
  });

  Widget createTestApp() {
    return MaterialApp(
      home: TodayScreen(
        userDatabase: fakeDb,
        selectedDate: testDate,
      ),
    );
  }

  void setPhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Future<void> openDrinkPopup(WidgetTester tester) async {
    await tester.tap(find.text('Pitný režim'));
    await tester.pumpAndSettle();
  }

  testWidgets(
      'Pitný režim popup shows pure-water-only layout without old labels or Ostatní redirect',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    await openDrinkPopup(tester);

    expect(find.text('Přidat tekutiny'), findsOneWidget);
    expect(find.text('Rychlý výběr'), findsNothing);
    expect(find.text('Vlastní množství'), findsNothing);
    expect(find.text('Čistá voda'), findsNothing);
    expect(find.text('Ostatní'), findsNothing);

    expect(find.text('100 ml'), findsOneWidget);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('500 ml'), findsOneWidget);

    final textField = tester.widget<TextField>(
      find.byKey(const ValueKey('water_custom_amount_field')),
    );
    expect(textField.decoration?.hintText, 'vlastní množství | 350 ml');

    expect(find.byKey(const ValueKey('water_add_button')), findsOneWidget);
    expect(find.byKey(const ValueKey('water_remove_button')), findsOneWidget);
  });

  testWidgets(
      'Preset button stays pressed in with softBlue fill and waterBlue border and does not add until + is pressed',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    await openDrinkPopup(tester);

    final preset250Finder = find.byKey(const ValueKey('water_preset_250'));
    final preset500Finder = find.byKey(const ValueKey('water_preset_500'));

    await tester.tap(preset250Finder);
    await tester.pumpAndSettle();

    // Popup remains open; fluid not added yet.
    expect(find.text('Přidat tekutiny'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    final btn250 = tester.widget<OutlinedButton>(preset250Finder);
    expect(btn250.style?.backgroundColor?.resolve({}), AppColors.softBlue);
    expect(btn250.style?.side?.resolve({})?.color, AppColors.waterBlue);

    // Switching to 500 ml unpresses 250 ml and highlights 500 ml.
    await tester.tap(preset500Finder);
    await tester.pumpAndSettle();

    final btn250After = tester.widget<OutlinedButton>(preset250Finder);
    final btn500After = tester.widget<OutlinedButton>(preset500Finder);
    expect(btn250After.style?.backgroundColor?.resolve({}), AppColors.white);
    expect(btn250After.style?.side?.resolve({})?.color, AppColors.border);
    expect(btn500After.style?.backgroundColor?.resolve({}), AppColors.softBlue);
    expect(btn500After.style?.side?.resolve({})?.color, AppColors.waterBlue);

    // Confirm with + button.
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('Přidat tekutiny'), findsNothing);
    expect(fakeDb.pureWaterByDate[testDateKey], 500.0);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('500 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 500 ml'), findsOneWidget);
    expect(find.text('ostatní 0 ml'), findsOneWidget);
  });

  testWidgets('Remove button subtracts pure water and clamps at zero',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    // First add 500 ml.
    await openDrinkPopup(tester);
    await tester.tap(find.byKey(const ValueKey('water_preset_500')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    // Subtract 250 ml (500 -> 250 ml).
    await openDrinkPopup(tester);
    await tester.tap(find.byKey(const ValueKey('water_preset_250')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_remove_button')));
    await tester.pumpAndSettle();

    expect(fakeDb.pureWaterByDate[testDateKey], 250.0);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('250 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 250 ml'), findsOneWidget);

    // Subtracting 500 ml clamps at 0 ml.
    await openDrinkPopup(tester);
    await tester.tap(find.byKey(const ValueKey('water_preset_500')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_remove_button')));
    await tester.pumpAndSettle();

    expect(fakeDb.pureWaterByDate[testDateKey], isNull);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('0 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 0 ml'), findsOneWidget);
  });

  testWidgets(
      'Custom amount field unselects preset, allows digits 0-9 only, rejects empty/0, and adds on +',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    await openDrinkPopup(tester);

    // Select a preset first.
    await tester.tap(find.byKey(const ValueKey('water_preset_250')));
    await tester.pumpAndSettle();

    // Tap custom field -> preset deselects and custom field focuses with waterBlue border.
    final customFieldFinder =
        find.byKey(const ValueKey('water_custom_amount_field'));
    await tester.tap(customFieldFinder);
    await tester.pumpAndSettle();

    final btn250 = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('water_preset_250')),
    );
    expect(btn250.style?.backgroundColor?.resolve({}), AppColors.white);
    expect(btn250.style?.side?.resolve({})?.color, AppColors.border);

    final focusedField = tester.widget<TextField>(customFieldFinder);
    expect(
      focusedField.decoration?.focusedBorder?.borderSide.color,
      AppColors.waterBlue,
    );
    expect(focusedField.decoration?.fillColor, AppColors.softBlue);

    // Empty field cannot be added or removed.
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Vyberte nebo zadejte množství v ml'), findsOneWidget);
    expect(find.text('Přidat tekutiny'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    // Non-digit characters are stripped by digitsOnly formatter.
    await tester.enterText(customFieldFinder, '-12a.5');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(customFieldFinder).controller?.text, '125');

    // Leading zeros are stripped/blocked as the user types (0 -> '', 05455 -> '5455', 50 -> '50').
    await tester.enterText(customFieldFinder, '0');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(customFieldFinder).controller?.text, '');
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Vyberte nebo zadejte množství v ml'), findsOneWidget);
    expect(find.text('Přidat tekutiny'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    await tester.enterText(customFieldFinder, '05455');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(customFieldFinder).controller?.text,
      '5455',
    );

    await tester.enterText(customFieldFinder, '50');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(customFieldFinder).controller?.text, '50');

    // Enter 350 and tap +.
    await tester.enterText(customFieldFinder, '350');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('Přidat tekutiny'), findsNothing);
    expect(fakeDb.pureWaterByDate[testDateKey], 350.0);
  });

  testWidgets(
      'TodayScreen loads pure water and fluid DiaryEntry from database and updates when entry is deleted',
      (WidgetTester tester) async {
    setPhoneSurface(tester);

    fakeDb.pureWaterByDate[testDateKey] = 500.0;
    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 1,
        foodId: 1,
        foodName: 'Polotučné mléko',
        amount: 500,
        kcal: 235,
        proteinG: 16.5,
        carbsG: 24.0,
        fatG: 7.5,
        isFluidIntake: true,
        mealType: DiaryEntry.breakfast,
        date: testDateKey,
      ),
    );

    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('1000 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 500 ml'), findsOneWidget);
    expect(find.text('ostatní 500 ml'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('235 / 1950 kcal'),
      ),
      findsOneWidget,
    );

    // Simulate deleting milk entry from DB and rebuilding TodayScreen.
    fakeDb.diaryEntries.clear();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('500 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 500 ml'), findsOneWidget);
    expect(find.text('ostatní 0 ml'), findsOneWidget);
  });

  testWidgets(
      'Custom amount caps input at 5 digits, rejects > 20000 ml on add, accepts 20000 ml, and displays 5-digit totals cleanly',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    await openDrinkPopup(tester);

    final customFieldFinder =
        find.byKey(const ValueKey('water_custom_amount_field'));

    // Input is limited to 5 digits.
    await tester.enterText(customFieldFinder, '9999999999');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(customFieldFinder).controller?.text,
      '99999',
    );

    // > 20000 ml cannot be added in one entry.
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Maximální množství je 20000 ml'), findsOneWidget);
    expect(find.text('Přidat tekutiny'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    await tester.enterText(customFieldFinder, '20001');
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Maximální množství je 20000 ml'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    // 20000 ml succeeds.
    await tester.enterText(customFieldFinder, '20000');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('Přidat tekutiny'), findsNothing);
    expect(fakeDb.pureWaterByDate[testDateKey], 20000.0);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('20000 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 20000 ml'), findsOneWidget);

    // Verify 5-digit pure water + 5-digit ostatní render without overflow.
    fakeDb.pureWaterByDate[testDateKey] = 50000.0;
    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 2,
        foodId: 1,
        foodName: 'Polotučné mléko',
        amount: 49999,
        kcal: 2000,
        proteinG: 10,
        carbsG: 10,
        fatG: 10,
        isFluidIntake: true,
        mealType: DiaryEntry.lunch,
        date: testDateKey,
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('99999 / 2000 ml'),
      ),
      findsOneWidget,
    );
    expect(find.text('voda 50000 ml'), findsOneWidget);
    expect(find.text('ostatní 49999 ml'), findsOneWidget);
  });

  test('IntakeRingsWidget.computeDrinkSegments handles under-goal and over-goal ratios',
      () {
    // 1000 ml / 2000 ml fills half the ring.
    final half = IntakeRingsWidget.computeDrinkSegments(
      waterLiters: 1.0,
      otherDrinksLiters: 0.0,
      goalLiters: 2.0,
    );
    expect(half.waterProgress, closeTo(0.5, 1e-6));
    expect(half.otherProgress, closeTo(0.0, 1e-6));

    // 600 ml water + 400 ml ostatní out of 2000 ml fills 50% total (30% + 20%).
    final mixedHalf = IntakeRingsWidget.computeDrinkSegments(
      waterLiters: 0.6,
      otherDrinksLiters: 0.4,
      goalLiters: 2.0,
    );
    expect(mixedHalf.waterProgress, closeTo(0.3, 1e-6));
    expect(mixedHalf.otherProgress, closeTo(0.2, 1e-6));

    // Over goal: 2000 ml water + 500 ml ostatní -> 80% dark blue, 20% light blue.
    final overGoal = IntakeRingsWidget.computeDrinkSegments(
      waterLiters: 2.0,
      otherDrinksLiters: 0.5,
      goalLiters: 2.0,
    );
    expect(overGoal.waterProgress, closeTo(0.8, 1e-6));
    expect(overGoal.otherProgress, closeTo(0.2, 1e-6));

    // Over goal reversed: 500 ml water + 2000 ml ostatní -> 20% dark blue, 80% light blue.
    final overGoalReversed = IntakeRingsWidget.computeDrinkSegments(
      waterLiters: 0.5,
      otherDrinksLiters: 2.0,
      goalLiters: 2.0,
    );
    expect(overGoalReversed.waterProgress, closeTo(0.2, 1e-6));
    expect(overGoalReversed.otherProgress, closeTo(0.8, 1e-6));

    // Zero goal with zero intake -> 0.0 / 0.0 without NaN.
    final zeroAll = IntakeRingsWidget.computeDrinkSegments(
      waterLiters: 0.0,
      otherDrinksLiters: 0.0,
      goalLiters: 0.0,
    );
    expect(zeroAll.waterProgress, 0.0);
    expect(zeroAll.otherProgress, 0.0);
  });
}
