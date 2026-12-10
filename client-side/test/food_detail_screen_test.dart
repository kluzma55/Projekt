import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/food_detail_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

    // 47 * 2.5 = 117.5 -> rounded to 118 kcal
    expect(find.text('118'), findsOneWidget);

    // Update amount to 100
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    expect(find.text('47'), findsOneWidget);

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

    // Expand nutrition details
    await tester.ensureVisible(find.text('Zobrazit podrobnosti'));
    await tester.tap(find.text('Zobrazit podrobnosti'));
    await tester.pump();
    expect(find.text('Skrýt podrobnosti'), findsOneWidget);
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

    // Energie kcal value must align to the right edge alongside detail values.
    final kcalRight = tester.getTopRight(find.text(' kcal')).dx;
    final fiberRight = tester.getTopRight(find.text('0 g')).dx;
    expect(kcalRight, closeTo(fiberRight, 1.0));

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

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller?.text, '');

    // Clearing the field shows the greyed-out '100' placeholder while initially defaulting to '100'.
    await tester.enterText(find.byType(TextField), '');
    await tester.pump();
    final emptyField = tester.widget<TextField>(find.byType(TextField));
    expect(emptyField.controller?.text, '');
    expect(emptyField.decoration?.hintText, '100');

    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(fakeService.savedEntry, isNull);
    expect(find.text('Zadejte prosím platné množství.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(fakeService.savedEntry, isNotNull);
    expect(fakeService.savedEntry!.amount, 1);
    expect(find.byType(DiaryMainScreen), findsOneWidget);
  });

  testWidgets('Amount larger than 20000 g shows warning and blocks save',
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

    // 20001 g shows warning and blocks save.
    await tester.enterText(find.byType(TextField), '20001');
    await tester.pump();
    expect(find.text('Maximální množství je 20000 g.'), findsOneWidget);

    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();
    expect(fakeService.savedEntry, isNull);
    expect(find.text('Maximální množství je 20000 g.'), findsNWidgets(2));

    // 20000 g succeeds.
    await tester.enterText(find.byType(TextField), '20000');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();
    expect(fakeService.savedEntry, isNotNull);
    expect(fakeService.savedEntry!.amount, 20000);
  });

  testWidgets('Amount larger than 20000 ml shows warning and blocks save',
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
    expect(find.text('Maximální množství je 20000 ml.'), findsOneWidget);

    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();
    expect(fakeService.savedEntry, isNull);
    expect(find.text('Maximální množství je 20000 ml.'), findsNWidgets(2));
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
}
