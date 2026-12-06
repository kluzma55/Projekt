import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/activity.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/daily_progress_rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserDatabase implements UserDatabase {
  final Map<String, double> pureWaterByDate = {};
  final List<DiaryEntry> diaryEntries = [];
  final List<Activity> activities = [
    Activity(id: 1, name: 'Běh', kcalPerHourPerKg: 10.0, hasDistance: true),
  ];
  final List<ActivityLog> activityLogs = [];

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

    expect(find.text('Přidat tekutiny'), findsOneWidget);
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
    expect(textField.decoration?.hintText, '350');
    expect(textField.decoration?.hintStyle?.fontSize, 16);
    expect(textField.decoration?.hintStyle?.color, AppColors.hint);
    expect(textField.style?.fontSize, 16);
    final mlSuffix = tester.widget<Text>(
      find.descendant(
        of: customTextFieldFinder(),
        matching: find.text('ml'),
      ),
    );
    expect(mlSuffix.style?.color, AppColors.darkGreen);
    expect(mlSuffix.style?.fontSize, 16);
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
    expect(find.text('Přidat tekutiny'), findsOneWidget);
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
    expect(find.text('Přidat tekutiny'), findsOneWidget);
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
    expect(find.text('Přidat tekutiny'), findsOneWidget);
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
      tester.widget<TextField>(customTextFieldFinder()).controller?.text,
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

  testWidgets(
      'Summary card aligns ring and legend symmetrically using AppEqualRow on both pages',
      (WidgetTester tester) async {
    setPhoneSurface(tester);
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    final cardFinder = find.ancestor(
      of: find.byType(PageView),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).color == AppColors.lightGreen,
      ),
    );
    final cardRect = tester.getRect(cardFinder.first);
    final ringRect = tester.getRect(find.byType(IntakeRingsWidget));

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
    expect(leftGap, closeTo(18.0, 1.0));
    expect(middleGap, greaterThan(18.0));
    expect(rightGap, greaterThanOrEqualTo(18.0));

    // Swipe to Expenditure card and ensure clean layout + balanced column split.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    final expCardRect = tester.getRect(cardFinder.first);
    final expRingRect = tester.getRect(find.byType(ExpenditureRingWidget));
    final expColumnRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Celkový výdej'),
            matching: find.byType(Column),
          )
          .first,
    );

    expect(expRingRect.left - expCardRect.left, closeTo(18.0, 1.0));
    expect(expColumnRect.left - expRingRect.right, greaterThan(18.0));
    expect(expCardRect.right - expColumnRect.right, greaterThanOrEqualTo(18.0));

    // Bottom expenditure columns center their labels and calorie totals.
    final basalDotRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Bazální metabolismus'),
            matching: find.byType(Row),
          )
          .first,
    );
    final basalValueRect = tester.getRect(find.text('0 kcal').at(1));
    expect(basalValueRect.center.dx, closeTo(basalDotRect.center.dx, 1.0));

    final actDotRect = tester.getRect(
      find
          .ancestor(
            of: find.text('Aktivity'),
            matching: find.byType(Row),
          )
          .first,
    );
    final actValueRect = tester.getRect(find.text('0 kcal').at(2));
    expect(actValueRect.center.dx, closeTo(actDotRect.center.dx, 1.0));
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

    await tester.tap(find.text('Přidat tekutiny'));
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
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.text('Jídlo bylo zapsáno do deníku.'), findsOneWidget);

    // 2. Catalog activity flow
    await tester.tap(find.text('Zapsat aktivity'));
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
    await tester.tap(find.text('Zapsat aktivity'));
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
}
