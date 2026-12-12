import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/food_detail_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/primitives/app_macro_pill.dart';
import 'package:calculate/widgets/save_entry_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUserDatabase implements UserDatabase {
  UserProfile? profile;
  List<DiaryEntry> entries = const [];

  @override
  Future<UserProfile?> getUserProfile() async => profile;

  @override
  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async =>
      entries.where((e) => e.date == date).toList();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDiaryEntryService extends DiaryEntryService {
  DiaryEntry? savedEntry;
  List<DiaryEntryError> nextErrors = const [];

  @override
  Future<DiaryEntryValidationResult> saveEntry({
    required FoodSearchResult? selectedFood,
    required String amountText,
    required String mealType,
    required String date,
    bool isFluidIntake = false,
  }) async {
    if (nextErrors.isNotEmpty) {
      return DiaryEntryValidationResult(errors: nextErrors);
    }
    final validation = validate(
      selectedFood: selectedFood,
      amountText: amountText,
      mealType: mealType,
      date: date,
      isFluidIntake: isFluidIntake,
    );
    if (!validation.isValid) return validation;
    savedEntry = validation.entry!.copyWith(id: 42);
    return DiaryEntryValidationResult(entry: savedEntry, errors: const []);
  }
}

void main() {
  const milk = FoodSearchResult(
    id: 1,
    name: 'Polotučné mléko',
    source: FoodSource.catalog,
    kcalPer100: 47,
    proteinPer100: 3.3,
    carbsPer100: 4.8,
    fatPer100: 1.5,
    sugarsPer100: 4.8,
    saturatedFatPer100: 1.0,
    fibersPer100: 0.0,
    saltPer100: 0.1,
    unit: 'ml',
  );

  const chicken = FoodSearchResult(
    id: 2,
    name: 'Kuřecí prsa',
    source: FoodSource.catalog,
    kcalPer100: 165,
    proteinPer100: 31,
    carbsPer100: 0,
    fatPer100: 3.6,
    unit: 'g',
  );

  testWidgets('FoodDetailScreen renders Figma elements and recalculates live',
      (tester) async {
    final fakeService = _FakeDiaryEntryService();
    final testDate = DateTime(2026, 11, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          food: milk,
          selectedDate: testDate,
          createdAt: testDate,
          initialAmount: 250,
          initialMealType: DiaryEntry.morningSnack,
          diaryEntryService: fakeService,
        ),
      ),
    );

    expect(find.text('Zápis jídla'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
    expect(find.text('1. lis 2026'), findsOneWidget);
    expect(find.text('Polotučné mléko'), findsOneWidget);
    expect(find.text('ml'), findsOneWidget);
    expect(find.text('Jednotka'), findsNothing);
    expect(find.text('Započítat do tekutin'), findsOneWidget);
    expect(find.text('Zobrazit podrobnosti'), findsOneWidget);
    expect(find.text('Zapsat do deníku'), findsOneWidget);

    expect(
      tester.widget<Text>(find.text('Bílkoviny')).style?.color,
      AppColors.macroProteinOver,
    );
    expect(
      tester.widget<Text>(find.text('Sacharidy')).style?.color,
      AppColors.macroCarbsOver,
    );
    expect(
      tester.widget<Text>(find.text('Tuky')).style?.color,
      AppColors.macroFatOver,
    );

    // 47 * 2.5 = 117.5 -> rounded to 118 kcal (6 % of default 1950 kcal goal)
    expect(find.text('Na 250 ml'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '118 kcal',
      ),
      findsOneWidget,
    );
    expect(find.text('6 % denního cíle'), findsOneWidget);
    expect(find.text('zbývá 1 832 kcal'), findsOneWidget);
    expect(find.byType(MacroRatioBar), findsOneWidget);

    // Update amount to 100
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    expect(find.text('Na 100 ml'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '47 kcal',
      ),
      findsOneWidget,
    );
    expect(find.text('2 % denního cíle'), findsOneWidget);
    expect(find.text('zbývá 1 903 kcal'), findsOneWidget);

    // Rejects zero and leading zeros, and strips non-digit characters
    expect(
      tester.widget<TextField>(find.byType(TextField)).keyboardType,
      TextInputType.number,
    );

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '');

    await tester.enterText(find.byType(TextField), '050');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '50');

    await tester.enterText(find.byType(TextField), '12.5abc');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '125');

    await tester.enterText(find.byType(TextField), '13');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '13');

    // Expand nutrition details (chevron matches AppSelectorRow's green 22dp arrow)
    final detailsChevronBefore = tester.widget<Icon>(
      find.byIcon(Icons.keyboard_arrow_down).last,
    );
    expect(detailsChevronBefore.color, AppColors.green);
    expect(detailsChevronBefore.size, 22);
    await tester.ensureVisible(find.text('Zobrazit podrobnosti'));
    await tester.tap(find.text('Zobrazit podrobnosti'));
    await tester.pump();
    expect(find.text('Skrýt podrobnosti'), findsOneWidget);
    final detailsChevronAfter =
        tester.widget<Icon>(find.byIcon(Icons.keyboard_arrow_up));
    expect(detailsChevronAfter.color, AppColors.green);
    expect(detailsChevronAfter.size, 22);
    expect(
      tester.widget<Text>(find.text('Bílkoviny')).style?.color,
      AppColors.macroProteinOver,
    );
    expect(
      tester.widget<Text>(find.text('Sacharidy')).style?.color,
      AppColors.macroCarbsOver,
    );
    expect(
      tester.widget<Text>(find.text('Tuky')).style?.color,
      AppColors.macroFatOver,
    );
    expect(find.text('z toho cukry'), findsOneWidget);
    expect(find.text('z toho nasycené mastné kyseliny'), findsOneWidget);
    expect(find.text('Vláknina'), findsOneWidget);
    expect(find.text('Sůl'), findsOneWidget);

    // Remaining kcal value on the right must align with expanded detail values.
    final remainingRight =
        tester.getTopRight(find.text('zbývá 1 944 kcal')).dx;
    final fiberRight = tester.getTopRight(find.text('0 g')).dx;
    expect(remainingRight, closeTo(fiberRight, 1.0));

    // Open meal type bottom sheet and pick Večeře
    await tester.ensureVisible(find.text('Dopolední svačina'));
    await tester.tap(find.text('Dopolední svačina'));
    await tester.pumpAndSettle();
    expect(find.text('Zařadit do jídla'), findsOneWidget);
    await tester.tap(find.text('Večeře'));
    await tester.pumpAndSettle();

    // Save entry
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(fakeService.savedEntry, isNotNull);
    expect(fakeService.savedEntry!.amount, 13);
    expect(fakeService.savedEntry!.isFluidIntake, isTrue);
    expect(fakeService.savedEntry!.mealType, DiaryEntry.dinner);
    expect(fakeService.savedEntry!.date, '2026-11-01');
  });

  testWidgets('Fluid intake toggle hides when food unit is g', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: FoodDetailScreen(food: chicken),
      ),
    );

    expect(find.text('g'), findsOneWidget);
    expect(find.text('Započítat do tekutin'), findsNothing);
  });

  testWidgets('Zero is blocked on input and empty amount blocks save; 1 succeeds',
      (tester) async {
    final fakeService = _FakeDiaryEntryService();
    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          food: chicken,
          diaryEntryService: fakeService,
        ),
      ),
    );

    // Starts empty with greyed-out '100' placeholder while showing per-100 nutrition.
    final initialField = tester.widget<TextField>(find.byType(TextField));
    expect(initialField.controller?.text, '');
    expect(initialField.decoration?.hintText, '100');
    expect(find.text('Na 100 g'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '165 kcal',
      ),
      findsOneWidget,
    );

    // Entering '200' directly overwrites without needing to clear '100',
    // and clearing back to empty restores per-100 nutrition.
    await tester.enterText(find.byType(TextField), '200');
    await tester.pump();
    expect(find.text('Na 200 g'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '330 kcal',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, '');

    // Clearing the field shows the greyed-out '100' placeholder and falls back to per-100 nutrition.
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    final emptyField = tester.widget<TextField>(find.byType(TextField));
    expect(emptyField.controller?.text, '');
    expect(emptyField.decoration?.hintText, '100');
    expect(find.text('Na 100 g'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '165 kcal',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(fakeService.savedEntry, isNull);
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.errorText,
      'Zadejte prosím platné množství.',
    );
    expect(find.text('Zadejte prosím platné množství.'), findsOneWidget);
    expect(
      tester.widget<SaveEntryButton>(find.byType(SaveEntryButton)).errorMessage,
      isNull,
    );

    // Editing clears the field error immediately even if another invalid value is entered.
    await tester.enterText(find.byType(TextField), '20001');
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.errorText,
      isNull,
    );

    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(fakeService.savedEntry, isNotNull);
    expect(fakeService.savedEntry!.amount, 1);
    expect(find.byType(DiaryMainScreen), findsOneWidget);
  });

  testWidgets('Amount larger than 20000 g shows warning on field and blocks save',
      (tester) async {
    final fakeService = _FakeDiaryEntryService();
    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          food: chicken,
          diaryEntryService: fakeService,
        ),
      ),
    );

    // Input is capped at 5 digits.
    await tester.enterText(find.byType(TextField), '999999');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text,
        '99999');

    // 20001 g blocks save and shows warning under Množství (not above button).
    await tester.enterText(find.byType(TextField), '20001');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();
    expect(fakeService.savedEntry, isNull);
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.errorText,
      'Maximální množství je 20000 g.',
    );
    expect(find.text('Maximální množství je 20000 g.'), findsOneWidget);
    expect(
      tester.widget<SaveEntryButton>(find.byType(SaveEntryButton)).errorMessage,
      isNull,
    );

    // Editing clears the warning and keeps it hidden until next save attempt.
    await tester.enterText(find.byType(TextField), '20002');
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.errorText,
      isNull,
    );

    // 20000 g succeeds.
    await tester.enterText(find.byType(TextField), '20000');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();
    expect(fakeService.savedEntry, isNotNull);
    expect(fakeService.savedEntry!.amount, 20000);
  });

  testWidgets('Amount larger than 20000 ml shows warning on field and blocks save',
      (tester) async {
    final fakeService = _FakeDiaryEntryService();
    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          food: milk,
          diaryEntryService: fakeService,
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '20001');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();
    expect(fakeService.savedEntry, isNull);
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.errorText,
      'Maximální množství je 20000 ml.',
    );
    expect(find.text('Maximální množství je 20000 ml.'), findsOneWidget);
    expect(
      tester.widget<SaveEntryButton>(find.byType(SaveEntryButton)).errorMessage,
      isNull,
    );
  });

  testWidgets('Tapping množství field focuses it and opens number keyboard',
      (tester) async {
    final fakeService = _FakeDiaryEntryService();
    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          food: chicken,
          diaryEntryService: fakeService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fieldFinder = find.byType(TextField);
    final editableFinder = find.byType(EditableText);

    // Tap center of the field
    await tester.tap(fieldFinder);
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableFinder).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    // Tap outside to unfocus
    await tester.tap(find.text('Množství'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableFinder).focusNode.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    // Tap on the right edge (unit suffix 'g') of the field
    final rect = tester.getRect(fieldFinder);
    await tester.tapAt(Offset(rect.right - 12, rect.center.dy));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableFinder).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets(
      'Nutrition overview card computes daily goal %, remaining kcal, over-goal state, and editing delta from UserDatabase',
      (tester) async {
    final fakeDb = _FakeUserDatabase()
      ..profile = UserProfile(
        name: 'Test',
        age: 25,
        gender: 'M',
        weightKg: 70,
        heightCm: 175,
        dailyKcalGoal: 2000,
        dailyKcalExpenditureGoal: 2500,
        dailyProteinGoal: 120,
        dailyCarbsGoal: 220,
        dailyFatGoal: 65,
        dailyWaterGoalMl: 2000,
      )
      ..entries = [
        DiaryEntry(
          id: 1,
          foodId: 99,
          foodName: 'Snídaně',
          amount: 100,
          kcal: 446,
          proteinG: 10,
          carbsG: 50,
          fatG: 10,
          mealType: DiaryEntry.breakfast,
          date: '2026-11-01',
        ),
        DiaryEntry(
          id: 2,
          foodId: 2,
          foodName: 'Kuřecí prsa',
          amount: 100,
          kcal: 165,
          proteinG: 31,
          carbsG: 0,
          fatG: 3.6,
          mealType: DiaryEntry.lunch,
          date: '2026-11-01',
        ),
      ];

    const banana = FoodSearchResult(
      id: 3,
      name: 'Banán',
      source: FoodSource.catalog,
      kcalPer100: 89.333,
      proteinPer100: 1.133,
      carbsPer100: 22.8,
      fatPer100: 0.333,
      unit: 'g',
    );

    // Adding new entry (150 g banana = 134 kcal): 2000 - (446 + 165 + 134) = 1255 kcal left.
    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          food: banana,
          selectedDate: DateTime(2026, 11, 1),
          initialAmount: 150,
          userDatabase: fakeDb,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Na 150 g'), findsOneWidget);
    final kcalRich = tester.widget<RichText>(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText() == '134 kcal',
      ),
    );
    final kcalSpan = kcalRich.text as TextSpan;
    expect(kcalSpan.children![0].style?.color, AppColors.green);
    expect(kcalSpan.children![1].style?.color, AppColors.green);
    expect(find.text('7 % denního cíle'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('zbývá 1 255 kcal')).style?.color,
      AppColors.green,
    );

    // MacroRatioBar renders 3 colored segments when all 3 macros > 0.
    final macroBarFinder = find.byType(MacroRatioBar);
    expect(macroBarFinder, findsOneWidget);
    expect(
      find.descendant(
        of: macroBarFinder,
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).color != null,
        ),
      ),
      findsNWidgets(3),
    );

    // Editing existing entry #2 (replacing 165 kcal with 200 g = 330 kcal) ->
    // 2000 - (446 + 330) = 1224 kcal left (not double-counting old 165 kcal).
    await tester.pumpWidget(
      MaterialApp(
        home: FoodDetailScreen(
          key: const ValueKey('edit_entry_screen'),
          food: chicken,
          selectedDate: DateTime(2026, 11, 1),
          editingEntry: fakeDb.entries[1],
          userDatabase: fakeDb,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '200');
    await tester.pump();
    expect(find.text('Na 200 g'), findsOneWidget);
    expect(find.text('17 % denního cíle'), findsOneWidget);
    expect(find.text('zbývá 1 224 kcal'), findsOneWidget);

    // Carbs == 0 on chicken -> only 2 colored segments (protein + fat) in MacroRatioBar.
    expect(
      find.descendant(
        of: find.byType(MacroRatioBar),
        matching: find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).color != null,
        ),
      ),
      findsNWidgets(2),
    );

    // Entering huge amount shows over-goal text ("přes cíl ... kcal").
    await tester.enterText(find.byType(TextField), '1200');
    await tester.pump();
    // 1200 g chicken = 1980 kcal; 446 + 1980 = 2426 -> 426 kcal over 2000 goal.
    expect(find.text('99 % denního cíle'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('přes cíl 426 kcal')).style?.color,
      AppColors.activityRed,
    );
  });
}
