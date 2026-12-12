import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/activity.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/custom_items_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/action_row_button.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/daily_progress_rings.dart';
import 'package:calculate/widgets/daily_summary_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserDatabase implements UserDatabase {
  final Map<String, double> pureWaterByDate = {};
  final List<DiaryEntry> diaryEntries = [];
  final List<Activity> activities = [
    Activity(id: 1, name: 'Běh', kcalPerHourPerKg: 10.0, hasDistance: true),
  ];
  final List<ActivityLog> activityLogs = [];
  final List<CustomFood> customFoods = [];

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
  Future<double> getTotalBurnedKcalByDate(String date) async =>
      activityLogs
          .where((a) => a.date == date)
          .fold<double>(0.0, (sum, a) => sum + a.burnedKcal);

  @override
  Future<List<Activity>> getAllActivities() async => activities;

  @override
  Future<UserProfile?> getUserProfile() async => null;

  @override
  Future<int> insertActivityLog(ActivityLog log) async {
    activityLogs.add(log);
    return activityLogs.length;
  }

  @override
  Future<int> insertCustomFood(CustomFood food) async {
    food.validate();
    final id = customFoods.length + 1;
    customFoods.add(food.copyWith(id: id));
    return id;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFoodSearchService extends FoodSearchService {
  final List<FoodSearchResult> items;
  _FakeFoodSearchService(this.items);

  @override
  Future<List<FoodSearchResult>> searchByName(
    String query, {
    int? limit,
  }) async {
    final trimmed = query.trim().toLowerCase();
    return items
        .where((item) => item.name.toLowerCase().contains(trimmed))
        .toList();
  }
}

class _FakeDiaryEntryService extends DiaryEntryService {
  final _FakeUserDatabase fakeDb;
  _FakeDiaryEntryService(this.fakeDb);

  @override
  UserDatabase get userDatabase => fakeDb;

  @override
  Future<DiaryEntryValidationResult> saveEntry({
    required FoodSearchResult? selectedFood,
    required String amountText,
    required String mealType,
    required String date,
    bool isFluidIntake = false,
  }) async {
    final validation = validate(
      selectedFood: selectedFood,
      amountText: amountText,
      mealType: mealType,
      date: date,
      isFluidIntake: isFluidIntake,
    );
    if (!validation.isValid) return validation;
    final entry = validation.entry!.copyWith(id: fakeDb.diaryEntries.length + 1);
    fakeDb.diaryEntries.add(entry);
    return DiaryEntryValidationResult(entry: entry, errors: const []);
  }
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

  Finder presetButtonFinder(int ml) => find.descendant(
        of: find.byKey(ValueKey('water_preset_$ml')),
        matching: find.byType(OutlinedButton),
      );

  Finder customTextFieldFinder() => find.descendant(
        of: find.byKey(const ValueKey('water_custom_amount_field')),
        matching: find.byType(TextField),
      );

  testWidgets(
      'Pitný režim popup shows pure-water-only layout without old labels or Ostatní redirect',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    await openDrinkPopup(tester);

    expect(find.text('Přidat nebo ubrat vodu'), findsOneWidget);
    expect(find.text('Rychlý výběr'), findsNothing);
    expect(find.text('Vlastní množství'), findsNothing);
    expect(find.text('Čistá voda'), findsNothing);
    expect(find.text('Ostatní'), findsNothing);

    expect(find.text('100 ml'), findsOneWidget);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('500 ml'), findsOneWidget);

    final size100 = tester.getSize(presetButtonFinder(100));
    final size250 = tester.getSize(presetButtonFinder(250));
    final size500 = tester.getSize(presetButtonFinder(500));
    expect(size250, size100);
    expect(size500, size100);

    final textField = tester.widget<TextField>(customTextFieldFinder());
    expect(textField.textAlign, TextAlign.left);
    expect(textField.decoration?.hintText, '350');
    expect(textField.decoration?.hintStyle?.fontSize, 16);
    expect(textField.decoration?.hintStyle?.color, AppColors.hint);
    expect(textField.decoration?.hintStyle?.fontStyle, FontStyle.italic);
    expect(textField.style?.fontSize, 16);
    final mlSuffix = tester.widget<Text>(
      find.descendant(
        of: customTextFieldFinder(),
        matching: find.text('ml'),
      ),
    );
    expect(mlSuffix.style?.color, AppColors.darkGreen);
    expect(mlSuffix.style?.fontSize, 14.0);
    expect(mlSuffix.style?.fontWeight, FontWeight.w500);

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
    expect(find.text('Přidat nebo ubrat vodu'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    final btn250 = tester.widget<OutlinedButton>(presetButtonFinder(250));
    expect(btn250.style?.backgroundColor?.resolve({}), AppColors.softBlue);
    expect(btn250.style?.side?.resolve({})?.color, AppColors.waterBlue);

    // Switching to 500 ml unpresses 250 ml and highlights 500 ml.
    await tester.tap(preset500Finder);
    await tester.pumpAndSettle();

    final btn250After = tester.widget<OutlinedButton>(presetButtonFinder(250));
    final btn500After = tester.widget<OutlinedButton>(presetButtonFinder(500));
    expect(btn250After.style?.backgroundColor?.resolve({}), AppColors.white);
    expect(btn250After.style?.side?.resolve({})?.color, AppColors.border);
    expect(btn500After.style?.backgroundColor?.resolve({}), AppColors.softBlue);
    expect(btn500After.style?.side?.resolve({})?.color, AppColors.waterBlue);

    // Confirm with + button.
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('Přidat nebo ubrat vodu'), findsNothing);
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

    final btn250 = tester.widget<OutlinedButton>(presetButtonFinder(250));
    expect(btn250.style?.backgroundColor?.resolve({}), AppColors.white);
    expect(btn250.style?.side?.resolve({})?.color, AppColors.border);

    final focusedField = tester.widget<TextField>(customTextFieldFinder());
    expect(
      focusedField.decoration?.focusedBorder?.borderSide.color,
      AppColors.waterBlue,
    );
    expect(focusedField.decoration?.fillColor, AppColors.softBlue);

    // Empty field cannot be added or removed.
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Vyberte nebo zadejte množství v ml'), findsOneWidget);
    expect(find.text('Přidat nebo ubrat vodu'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    // Non-digit characters are stripped by digitsOnly formatter.
    await tester.enterText(customFieldFinder, '-12a.5');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(customTextFieldFinder()).controller?.text,
      '125',
    );

    // Leading zeros are stripped/blocked as the user types (0 -> '', 05455 -> '5455', 50 -> '50').
    await tester.enterText(customFieldFinder, '0');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(customTextFieldFinder()).controller?.text,
      '',
    );
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Vyberte nebo zadejte množství v ml'), findsOneWidget);
    expect(find.text('Přidat nebo ubrat vodu'), findsOneWidget);
    expect(fakeDb.pureWaterByDate[testDateKey], isNull);

    await tester.enterText(customFieldFinder, '05455');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(customTextFieldFinder()).controller?.text,
      '5455',
    );

    await tester.enterText(customFieldFinder, '50');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(customTextFieldFinder()).controller?.text,
      '50',
    );

    // Enter 350 and tap +.
    await tester.enterText(customFieldFinder, '350');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    expect(find.text('Přidat nebo ubrat vodu'), findsNothing);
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
      tester.widget<TextField>(customTextFieldFinder()).controller?.text,
      '99999',
    );

    // > 20000 ml cannot be added in one entry.
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();
    expect(find.text('Maximální množství je 20000 ml'), findsOneWidget);
    expect(find.text('Přidat nebo ubrat vodu'), findsOneWidget);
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

    expect(find.text('Přidat nebo ubrat vodu'), findsNothing);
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

  test('IntakeRingsWidget.computeCalorieProgress handles below, exact, and over-goal kcal',
      () {
    final under = IntakeRingsWidget.computeCalorieProgress(
      eatenKcal: 972,
      goalKcal: 1950,
    );
    expect(under.isOverGoal, isFalse);
    expect(under.deltaKcal, 978);
    expect(under.baseProgress, closeTo(972 / 1950, 1e-6));
    expect(under.overProgress, 0.0);

    final exact = IntakeRingsWidget.computeCalorieProgress(
      eatenKcal: 1950.4,
      goalKcal: 1950,
    );
    expect(exact.isOverGoal, isFalse);
    expect(exact.deltaKcal, 0);
    expect(exact.baseProgress, 1.0);
    expect(exact.overProgress, 0.0);

    final over = IntakeRingsWidget.computeCalorieProgress(
      eatenKcal: 2340,
      goalKcal: 1950,
    );
    expect(over.isOverGoal, isTrue);
    expect(over.deltaKcal, 390);
    expect(over.baseProgress, 1.0);
    expect(over.overProgress, closeTo(390 / 1950, 1e-6));

    final overDouble = IntakeRingsWidget.computeCalorieProgress(
      eatenKcal: 4500,
      goalKcal: 1950,
    );
    expect(overDouble.isOverGoal, isTrue);
    expect(overDouble.deltaKcal, 2550);
    expect(overDouble.baseProgress, 1.0);
    expect(overDouble.overProgress, 1.0);
  });

  testWidgets(
      'IntakeRingsWidget and ExpenditureRingWidget display +over přes cíl when over caloric goal, while water over goal keeps kcal zbývá',
      (WidgetTester tester) async {
    setPhoneSurface(tester);

    // 1. Water over goal (3.0 / 2.0 L), calories under goal (1000 / 1950 kcal) -> still kcal zbývá.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: IntakeRingsWidget(
            eatenKcal: 1000,
            goalKcal: 1950,
            waterLiters: 2.5,
            otherDrinksLiters: 0.5,
            goalLiters: 2.0,
          ),
        ),
      ),
    );
    expect(find.text('950'), findsOneWidget);
    expect(find.text('kcal zbývá'), findsOneWidget);
    expect(find.text('přes cíl'), findsNothing);

    // 2. Exact caloric goal (1950 / 1950 kcal) -> 0 kcal zbývá.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: IntakeRingsWidget(
            eatenKcal: 1950,
            goalKcal: 1950,
            waterLiters: 1.0,
            otherDrinksLiters: 0.0,
            goalLiters: 2.0,
          ),
        ),
      ),
    );
    expect(find.text('0'), findsOneWidget);
    expect(find.text('kcal zbývá'), findsOneWidget);
    expect(find.text('přes cíl'), findsNothing);

    // 3. Over caloric goal (2300 / 1950 kcal) -> +350 přes cíl.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: IntakeRingsWidget(
            eatenKcal: 2300,
            goalKcal: 1950,
            waterLiters: 1.5,
            otherDrinksLiters: 0.5,
            goalLiters: 2.0,
          ),
        ),
      ),
    );
    expect(find.text('+350'), findsOneWidget);
    expect(find.text('přes cíl'), findsOneWidget);
    expect(find.text('kcal zbývá'), findsNothing);

    // 4. Expenditure over goal (1700 + 1050 = 2750 / 2500 kcal) -> +250 přes cíl.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ExpenditureRingWidget(
            basalKcal: 1700,
            activityKcal: 1050,
            goalKcal: 2500,
          ),
        ),
      ),
    );
    expect(find.text('+250'), findsOneWidget);
    expect(find.text('přes cíl'), findsOneWidget);
    expect(find.text('kcal zbývá'), findsNothing);
  });

  testWidgets(
      'Summary card aligns card edges with screen inset, peeks adjacent card, and centers expenditure columns',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    final intakeCardFinder = find.ancestor(
      of: find.text('Můj denní příjem'),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == AppColors.lightGreen,
      ),
    );
    final expenditureCardFinder = find.ancestor(
      of: find.text('Můj denní výdej'),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == AppColors.lightGreen,
      ),
    );
    final cardRect = tester.getRect(intakeCardFinder.first);
    final peekRect = tester.getRect(expenditureCardFinder.first);
    final ringRect = tester.getRect(find.byType(IntakeRingsWidget));

    expect(cardRect.left, closeTo(20.0, 1.0));
    expect(cardRect.right, closeTo(412.0 - 20.0, 1.0));
    // Adjacent Expenditure card peeks out at the right edge of the 412px screen.
    expect(peekRect.left, greaterThan(cardRect.right));
    expect(peekRect.left, lessThan(412.0));

    final kcalTextFinder = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('/ 1950 kcal'),
    );
    final kcalColumnRect = tester.getRect(
      find
          .ancestor(of: kcalTextFinder, matching: find.byType(Column))
          .first,
    );

    final leftGap = ringRect.left - cardRect.left;
    final middleGap = kcalColumnRect.left - ringRect.right;
    final rightGap = cardRect.right - kcalColumnRect.right;
    expect(leftGap, closeTo(16.0, 1.0));
    expect(middleGap, closeTo(16.0, 1.0));
    expect(rightGap, closeTo(16.0, 1.0));

    final macroBarFinder = find
        .descendant(
          of: intakeCardFinder.first,
          matching: find.byType(LinearProgressIndicator),
        )
        .first;
    final macroBarRect = tester.getRect(macroBarFinder);
    final macroColumnRect = tester.getRect(
      find
          .ancestor(
            of: macroBarFinder,
            matching: find.byType(Column),
          )
          .first,
    );
    final dotRect = tester.getRect(
      find
          .descendant(
            of: intakeCardFinder.first,
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final gapAboveDots = dotRect.top - macroBarRect.bottom;
    final gapBelowDots = cardRect.bottom - dotRect.bottom;
    final ringsRowBottom = math.max(ringRect.bottom, kcalColumnRect.bottom);
    expect(macroColumnRect.top - ringsRowBottom, closeTo(10.0, 1.5));
    expect(gapAboveDots, closeTo(8.0, 0.5));
    expect(gapBelowDots, closeTo(gapAboveDots, 0.5));

    // Swipe to Expenditure card and ensure clean layout + balanced column split.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    final expCardRect = tester.getRect(expenditureCardFinder.first);
    final intakePeekRect = tester.getRect(intakeCardFinder.first);
    final expRingRect = tester.getRect(find.byType(ExpenditureRingWidget));
    final expColumnRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Celkový výdej'),
            matching: find.byType(Column),
          )
          .first,
    );

    expect(expCardRect.left, closeTo(20.0, 1.0));
    expect(expCardRect.right, closeTo(412.0 - 20.0, 1.0));
    expect(intakePeekRect.right, greaterThan(0.0));
    expect(intakePeekRect.right, lessThan(expCardRect.left));
    expect(expRingRect.left - expCardRect.left, closeTo(16.0, 1.0));
    expect(expColumnRect.left - expRingRect.right, closeTo(16.0, 1.0));
    expect(expCardRect.right - expColumnRect.right, closeTo(16.0, 1.0));

    // Bottom expenditure columns center their labels and calorie totals.
    final basalDotRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Bazální metabolismus'),
            matching: find.byType(Row),
          )
          .first,
    );
    final basalValueRect = tester.getRect(find.text('0 kcal').at(0));
    expect(basalValueRect.center.dx, closeTo(basalDotRect.center.dx, 1.0));

    // Info icon sits right next to the "Bazální metabolismus" label, not pushed
    // to the far right edge of the column.
    final basalTextRect = tester.getRect(find.text('Bazální metabolismus'));
    final basalInfoRect = tester.getRect(
      find.byKey(const ValueKey('basal_metabolism_info_button')),
    );
    expect(basalInfoRect.left - basalTextRect.right, inInclusiveRange(0.0, 6.0));

    final actDotRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Aktivity'),
            matching: find.byType(Row),
          )
          .first,
    );
    final actValueRect = tester.getRect(find.text('0 kcal').at(1));
    expect(actValueRect.center.dx, closeTo(actDotRect.center.dx, 1.0));

    final expDotsRect = tester.getRect(
      find
          .descendant(
            of: expenditureCardFinder.first,
            matching: find.byType(AnimatedContainer),
          )
          .first,
    );
    final gapAboveExpLegend = basalDotRect.top - expRingRect.bottom;
    final gapBelowExpLegend = expDotsRect.top - basalValueRect.bottom;
    expect(gapAboveExpLegend, greaterThan(4.0));
    expect(gapBelowExpLegend, closeTo(gapAboveExpLegend, 1.0));
  });

  testWidgets('Pitný režim bottom sheet opens number keyboard on tap and unfocuses when tapped outside',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();
    await openDrinkPopup(tester);

    final field = tester.widget<TextField>(customTextFieldFinder());
    expect(field.keyboardType, TextInputType.number);

    await tester.tap(customTextFieldFinder());
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(customTextFieldFinder()).focusNode?.hasFocus, isTrue);

    await tester.tap(find.text('Přidat nebo ubrat vodu'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(customTextFieldFinder()).focusNode?.hasFocus, isFalse);
  });

  testWidgets(
      'Saving food, catalog activity, and custom activity from TodayScreen shows saved notification',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    final fakeSearch = _FakeFoodSearchService([
      const FoodSearchResult(
        id: 1,
        name: 'Jablko',
        source: FoodSource.catalog,
        kcalPer100: 52,
        proteinPer100: 0.3,
        carbsPer100: 13.8,
        fatPer100: 0.2,
        unit: 'g',
      ),
    ]);
    final fakeDiary = _FakeDiaryEntryService(fakeDb);

    await tester.pumpWidget(
      MaterialApp(
        home: TodayScreen(
          userDatabase: fakeDb,
          selectedDate: testDate,
          foodSearchService: fakeSearch,
          diaryEntryService: fakeDiary,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Food entry flow
    await tester.tap(find.text('Zapsat jídlo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Jablko');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jablko').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.text('Jídlo bylo zapsáno do deníku.'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).duration,
      const Duration(milliseconds: 2500),
    );

    // 2. Catalog activity flow
    await tester.tap(find.text('Zapsat aktivitu'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Běh');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Běh').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.text('Aktivita byla zapsána do deníku.'), findsOneWidget);

    // 3. Custom activity flow
    await tester.tap(find.text('Zapsat aktivitu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vlastní aktivita'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Cvičení');
    await tester.enterText(find.byType(TextField).at(1), '200');
    await tester.enterText(find.byType(TextField).at(2), '40');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.text('Aktivita byla zapsána do deníku.'), findsOneWidget);
  });

  testWidgets(
      'Fluid and expenditure rings draw rounded ends with first segment overlapping second',
      (WidgetTester tester) async {
    Future<Color> samplePainterPixel(
      CustomPainter painter, {
      required Size size,
      required double radius,
      required double angle,
    }) async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, size);
      final picture = recorder.endRecording();
      final image = await picture.toImage(size.width.toInt(), size.height.toInt());
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final x = (size.width / 2 + radius * math.cos(angle)).floor();
      final y = (size.height / 2 + radius * math.sin(angle)).floor();
      final offset = (y * size.width.toInt() + x) * 4;
      return Color.fromARGB(
        bytes.getUint8(offset + 3),
        bytes.getUint8(offset),
        bytes.getUint8(offset + 1),
        bytes.getUint8(offset + 2),
      );
    }

    Future<CustomPainter> pumpAndExtractPainter(Widget widget) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: widget)));
      final customPaint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byWidget(widget),
          matching: find.byType(CustomPaint),
        ),
      );
      return customPaint.painter!;
    }

    const size = Size(132, 132);
    const startAngle = -math.pi / 2;

    // 1. Intake inner fluid ring (water 50% + other 25%):
    //    - Just past 6 o'clock (pi/2), water's rounded end overlaps other.
    //    - Just past 9 o'clock (pi), other's far end has a rounded cap.
    const innerRadius = (132 - 8.5) / 2 - 14;
    final fluidPainter = await pumpAndExtractPainter(
      const IntakeRingsWidget(
        eatenKcal: 0,
        goalKcal: 1950,
        waterLiters: 1.0,
        otherDrinksLiters: 0.5,
        goalLiters: 2.0,
      ),
    );
    await tester.runAsync(() async {
      final atWaterOverOther = await samplePainterPixel(
        fluidPainter,
        size: size,
        radius: innerRadius,
        angle: math.pi / 2 + 0.04,
      );
      final atOtherEndCap = await samplePainterPixel(
        fluidPainter,
        size: size,
        radius: innerRadius,
        angle: math.pi + 0.04,
      );
      expect(atWaterOverOther, AppColors.waterBlue);
      expect(atOtherEndCap, AppColors.lightBlue);
    });

    // 2. Expenditure ring single segment (only activity 25%): both ends rounded.
    const expRadius = (132 - 9.5) / 2;
    final activityOnlyPainter = await pumpAndExtractPainter(
      const ExpenditureRingWidget(
        basalKcal: 0,
        activityKcal: 625,
        goalKcal: 2500,
      ),
    );
    await tester.runAsync(() async {
      final atStartCap = await samplePainterPixel(
        activityOnlyPainter,
        size: size,
        radius: expRadius,
        angle: startAngle - 0.03,
      );
      final atEndCap = await samplePainterPixel(
        activityOnlyPainter,
        size: size,
        radius: expRadius,
        angle: 0.0 + 0.03,
      );
      expect(atStartCap, AppColors.activityRed);
      expect(atEndCap, AppColors.activityRed);
    });

    // 3. Expenditure ring at 100% (basal 74% + activity 26%):
    //    - Basal rounds over activity at the 74% seam.
    //    - Activity rounds over basal's start back at 12 o'clock.
    final fullExpPainter = await pumpAndExtractPainter(
      const ExpenditureRingWidget(
        basalKcal: 1850,
        activityKcal: 650,
        goalKcal: 2500,
      ),
    );
    await tester.runAsync(() async {
      final seamAngle = startAngle + 0.74 * 2 * math.pi;
      final atBasalOverActivity = await samplePainterPixel(
        fullExpPainter,
        size: size,
        radius: expRadius,
        angle: seamAngle + 0.03,
      );
      final atActivityWrapCap = await samplePainterPixel(
        fullExpPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 0.03,
      );
      expect(atBasalOverActivity, AppColors.activityAmber);
      expect(atActivityWrapCap, AppColors.activityRed);
    });

    // 4. Over-goal expenditure ring:
    //    - Small overflow (+88): 12:00 activity cap stays solid activityRed (no
    //      dark stripe on activity), while amber shows activityRed stripes.
    //    - Wraps into red without reaching 12:00: overflowed red shows
    //      activityOverRed stripes while 12:00 end cap remains solid activityRed.
    //    - Wraps to the end of red (+11651): 12:00 wrap cap shows activityOverRed.
    const stepAngle = (2 * math.pi) / 44;
    final earlyOverPainter = await pumpAndExtractPainter(
      const ExpenditureRingWidget(
        basalKcal: 1850,
        activityKcal: 738,
        goalKcal: 2500,
      ),
    );
    await tester.runAsync(() async {
      final atTopWrapCap = await samplePainterPixel(
        earlyOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle,
      );
      final firstAmberStripe = await samplePainterPixel(
        earlyOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + stepAngle,
      );
      expect(atTopWrapCap, AppColors.activityRed);
      expect(firstAmberStripe, AppColors.activityRed);
    });

    final midRedOverPainter = await pumpAndExtractPainter(
      const ExpenditureRingWidget(
        basalKcal: 1850,
        activityKcal: 2775,
        goalKcal: 2500,
      ),
    );
    await tester.runAsync(() async {
      final atTopWrapCapBeforeEnd = await samplePainterPixel(
        midRedOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle,
      );
      final stripeInOverflowedRed = await samplePainterPixel(
        midRedOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 35 * stepAngle,
      );
      final pastOverflowInRed = await samplePainterPixel(
        midRedOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 40 * stepAngle,
      );
      expect(atTopWrapCapBeforeEnd, AppColors.activityRed);
      expect(stripeInOverflowedRed, AppColors.activityOverRed);
      expect(pastOverflowInRed, AppColors.activityRed);
    });

    final moderateOverPainter = await pumpAndExtractPainter(
      const ExpenditureRingWidget(
        basalKcal: 1850,
        activityKcal: 1150,
        goalKcal: 2500,
      ),
    );
    await tester.runAsync(() async {
      final onStripe = await samplePainterPixel(
        moderateOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 4 * stepAngle,
      );
      final betweenStripes = await samplePainterPixel(
        moderateOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 4.5 * stepAngle,
      );
      final pastOver = await samplePainterPixel(
        moderateOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 0.50 * 2 * math.pi,
      );
      final outsideInner = await samplePainterPixel(
        moderateOverPainter,
        size: size,
        radius: expRadius - 9.5 / 2 - 1.5,
        angle: startAngle + 4 * stepAngle,
      );
      final outsideOuter = await samplePainterPixel(
        moderateOverPainter,
        size: size,
        radius: expRadius + 9.5 / 2 + 1.5,
        angle: startAngle + 4 * stepAngle,
      );
      expect(onStripe, AppColors.activityRed);
      expect(betweenStripes, AppColors.activityAmber);
      expect(pastOver, AppColors.activityAmber);
      expect(outsideInner.a, 0.0);
      expect(outsideOuter.a, 0.0);
    });

    final extremeOverPainter = await pumpAndExtractPainter(
      const ExpenditureRingWidget(
        basalKcal: 1850,
        activityKcal: 12301,
        goalKcal: 2500,
      ),
    );
    await tester.runAsync(() async {
      final stripeAtTopWrapCap = await samplePainterPixel(
        extremeOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle,
      );
      final stripeInAmber = await samplePainterPixel(
        extremeOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 5 * stepAngle,
      );
      final outsideInnerInAmber = await samplePainterPixel(
        extremeOverPainter,
        size: size,
        radius: expRadius - 9.5 / 2 - 1.5,
        angle: startAngle + 5 * stepAngle,
      );
      final stripeInRed = await samplePainterPixel(
        extremeOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 38 * stepAngle,
      );
      final gapInRed = await samplePainterPixel(
        extremeOverPainter,
        size: size,
        radius: expRadius,
        angle: startAngle + 38.5 * stepAngle,
      );
      expect(stripeAtTopWrapCap, AppColors.activityOverRed);
      expect(stripeInAmber, AppColors.activityRed);
      expect(outsideInnerInAmber.a, 0.0);
      expect(stripeInRed, AppColors.activityOverRed);
      expect(gapInRed, AppColors.activityRed);
    });
  });

  testWidgets(
      'Macro progress bars stay unstriped at or below goal and render clipped darker stripes when over goal',
      (WidgetTester tester) async {
    setPhoneSurface(tester);

    // 1. At or below goal: none of the macro bars render an overlay CustomPaint.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DailySummaryCard(
            currentPage: 0,
            eatenKcal: 1200,
            goalIntakeKcal: 1950,
            waterLiters: 1.0,
            otherDrinksLiters: 0.0,
            goalLiters: 2.0,
            proteinGrams: 120,
            proteinGoal: 120,
            carbsGrams: 100,
            carbsGoal: 225,
            fatGrams: 30,
            fatGoal: 65,
            basalKcal: 1850,
            activityKcal: 0,
            goalExpenditureKcal: 2500,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final barClipFinder = find.descendant(
      of: find.byType(PageView),
      matching: find.byType(ClipRRect),
    );
    expect(barClipFinder, findsNWidgets(3));
    expect(
      find.descendant(of: barClipFinder, matching: find.byType(Positioned)),
      findsNothing,
    );

    // 2. Protein 180/120g (+50%), carbs 450/225g (+100%), fat 65/65g (exact):
    //    only protein and carbs bars render clipped stripe overlays.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DailySummaryCard(
            currentPage: 0,
            eatenKcal: 2700,
            goalIntakeKcal: 1950,
            waterLiters: 1.0,
            otherDrinksLiters: 0.0,
            goalLiters: 2.0,
            proteinGrams: 180,
            proteinGoal: 120,
            carbsGrams: 450,
            carbsGoal: 225,
            fatGrams: 65,
            fatGoal: 65,
            basalKcal: 1850,
            activityKcal: 0,
            goalExpenditureKcal: 2500,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final stripeOverlaySlots = find.descendant(
      of: barClipFinder,
      matching: find.byType(Positioned),
    );
    expect(stripeOverlaySlots, findsNWidgets(2));
    expect(
      find.descendant(
        of: barClipFinder.at(2),
        matching: find.byType(Positioned),
      ),
      findsNothing,
    );
    final overlayPainters = tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: stripeOverlaySlots,
            matching: find.byType(CustomPaint),
          ),
        )
        .toList();
    expect(overlayPainters, hasLength(2));

    // Verify pixels rendered by the protein stripe painter stay inside [0..0.5w]
    // and [0..h] bounds.
    const barSize = Size(100, 4);
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      overlayPainters[0].painter!.paint(canvas, barSize);
      final image = await recorder
          .endRecording()
          .toImage(barSize.width.toInt(), barSize.height.toInt() + 4);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;

      Color readPixel(int x, int y) {
        final offset = (y * barSize.width.toInt() + x) * 4;
        return Color.fromARGB(
          bytes.getUint8(offset + 3),
          bytes.getUint8(offset),
          bytes.getUint8(offset + 1),
          bytes.getUint8(offset + 2),
        );
      }

      // Stripe at x=1.5 passes through (4.31, 1.5) inside pixel (4, 1); gap at (7, 1);
      // past 50% at (75, 1); outside bar height at (4, 5).
      expect(readPixel(4, 1), AppColors.macroProteinOver);
      expect(readPixel(7, 1).a, 0.0);
      expect(readPixel(75, 1).a, 0.0);
      expect(readPixel(4, 5).a, 0.0);
    });
  });

  testWidgets(
      'Summary card dividers on Intake and Expenditure share identical dimensions and pixel-snapped rendering',
      (WidgetTester tester) async {
    setPhoneSurface(tester);

    Future<(CustomPaint, Size)> extractDivider(int page) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DailySummaryCard(
              currentPage: page,
              eatenKcal: 500,
              goalIntakeKcal: 1950,
              waterLiters: 0.5,
              otherDrinksLiters: 0.2,
              goalLiters: 2.0,
              proteinGrams: 30,
              proteinGoal: 120,
              carbsGrams: 50,
              carbsGoal: 225,
              fatGrams: 15,
              fatGoal: 65,
              basalKcal: 1850,
              activityKcal: 200,
              goalExpenditureKcal: 2500,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dividerBox = find
          .descendant(
            of: find.byType(PageView),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is SizedBox &&
                  w.height == 14 &&
                  w.child is CustomPaint,
            ),
          )
          .first;
      final size = tester.getSize(dividerBox);
      final customPaint = tester.widget<CustomPaint>(
        find.descendant(of: dividerBox, matching: find.byType(CustomPaint)),
      );
      return (customPaint, size);
    }

    final (intakeDivider, intakeSize) = await extractDivider(0);
    final (expDivider, expSize) = await extractDivider(1);

    expect(expSize, intakeSize);
    expect(expDivider.painter.runtimeType, intakeDivider.painter.runtimeType);

    // At fractional DPR (2.625x) and fractional y offsets (0.0 vs 10.9),
    // both dividers snap to identical physical pixel rows and opacity.
    await tester.runAsync(() async {
      Future<List<int>> sampleColumnAlphas(
        CustomPainter painter,
        Size size,
        double yOffset,
      ) async {
        const dpr = 2.625;
        const imgHeight = 90;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        canvas.scale(dpr, dpr);
        canvas.translate(0, yOffset);
        painter.paint(canvas, size);
        final image = await recorder.endRecording().toImage(10, imgHeight);
        final bytes =
            (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        final alphas = <int>[];
        for (int y = 0; y < imgHeight; y++) {
          final a = bytes.getUint8((y * 10 + 5) * 4 + 3);
          if (a > 0) alphas.add(a);
        }
        return alphas;
      }

      final intakeAlphas =
          await sampleColumnAlphas(intakeDivider.painter!, intakeSize, 0.0);
      final expAlphas =
          await sampleColumnAlphas(expDivider.painter!, expSize, 10.9);
      expect(intakeAlphas, hasLength(3));
      expect(expAlphas, intakeAlphas);
    });
  });

  testWidgets(
      'TodayScreen displays Vytvořit jídlo button in dusty rose AppActionRowButton style and routes to Potravina page',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    final fakeDiary = _FakeDiaryEntryService(fakeDb);

    await tester.pumpWidget(
      MaterialApp(
        home: TodayScreen(
          userDatabase: fakeDb,
          selectedDate: testDate,
          diaryEntryService: fakeDiary,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final actionButtons = find.byType(AppActionRowButton);
    expect(actionButtons, findsNWidgets(4));

    final customFoodBtnFinder = find.ancestor(
      of: find.text('Vytvořit vlastní jídlo'),
      matching: find.byType(AppActionRowButton),
    );
    final customFoodBtn = tester.widget<AppActionRowButton>(customFoodBtnFinder);
    expect(customFoodBtn.icon, Icons.soup_kitchen);
    expect(customFoodBtn.iconBgColor, AppColors.customFoodSoftRose);
    expect(customFoodBtn.accentColor, AppColors.macroProtein);
    expect(customFoodBtn.trailingIcon, Icons.add);

    // Same vertical height as other action row buttons on Dnes.
    final drinkSize = tester.getSize(actionButtons.at(0));
    final customFoodSize = tester.getSize(customFoodBtnFinder);
    expect(customFoodSize, drinkSize);

    // Tapping Vytvořit vlastní jídlo opens CustomItemsScreen on the Potravina tab and logs back to Dnes.
    await tester.tap(customFoodBtnFinder);
    await tester.pumpAndSettle();

    expect(find.byType(CustomItemsScreen), findsOneWidget);
    expect(find.text('Vlastní potravina'), findsOneWidget);
    expect(find.byKey(const Key('custom_food_name_field')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('custom_food_name_field')),
      'Tvarohová pěna',
    );
    await tester.enterText(
      find.byKey(const Key('custom_food_kcal_field')),
      '140',
    );
    await tester.enterText(
      find.byKey(const Key('custom_food_protein_field')),
      '15',
    );
    await tester.enterText(
      find.byKey(const Key('custom_food_carbs_field')),
      '8',
    );
    await tester.enterText(
      find.byKey(const Key('custom_food_fat_field')),
      '4',
    );
    await tester.tap(find.byKey(const Key('custom_food_save_and_log_button')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.byType(TodayScreen), findsOneWidget);
    expect(fakeDb.customFoods.length, 1);
    expect(fakeDb.diaryEntries.length, 1);
    expect(fakeDb.diaryEntries.first.foodName, 'Tvarohová pěna');
    expect(find.text('Jídlo bylo zapsáno do deníku.'), findsOneWidget);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).duration,
      const Duration(milliseconds: 2500),
    );
  });
}
