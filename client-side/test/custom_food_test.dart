import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/custom_meal.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/screens/custom_food_screen.dart';
import 'package:calculate/screens/saved_custom_items_screen.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/test_database_scope.dart';

Future<void> _pumpDb(WidgetTester tester) async {
  for (int i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  for (int i = 0; i < 20; i++) {
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      break;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void _configurePhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(412, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  final databaseScope = TestDatabaseScope('custom_food_test_');

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('CustomFood validace a datový model (AC)', () {
    setUp(databaseScope.setUp);
    tearDown(databaseScope.tearDown);

    test('nepovinné nutriční hodnoty se při nevyplnění uloží jako 0', () async {
      final food = CustomFood(name: 'Domácí vývar', kcalPer100: 25);

      final id = await UserDatabase.instance.insertCustomFood(food);
      final saved = await UserDatabase.instance.getCustomFoodById(id);

      expect(saved, isNotNull);
      expect(saved!.name, 'Domácí vývar');
      expect(saved.kcalPer100, 25);
      expect(saved.proteinG, 0.0);
      expect(saved.carbsG, 0.0);
      expect(saved.sugarsG, 0.0);
      expect(saved.fatG, 0.0);
      expect(saved.saturatedFatG, 0.0);
      expect(saved.fibersG, 0.0);
      expect(saved.saltG, 0.0);
    });

    test('nelze uložit produkt s prázdným názvem', () async {
      final invalid = CustomFood(name: '   ', kcalPer100: 120);

      expect(
        () => UserDatabase.instance.insertCustomFood(invalid),
        throwsA(isA<CustomFoodValidationException>()),
      );
    });

    test('žádná nutriční hodnota nesmí být záporná', () async {
      final cases = <CustomFood>[
        CustomFood(name: 'A', kcalPer100: -1),
        CustomFood(name: 'A', kcalPer100: 100, proteinG: -0.1),
        CustomFood(name: 'A', kcalPer100: 100, carbsG: -5),
        CustomFood(name: 'A', kcalPer100: 100, sugarsG: -1),
        CustomFood(name: 'A', kcalPer100: 100, fatG: -2),
        CustomFood(name: 'A', kcalPer100: 100, saturatedFatG: -0.5),
        CustomFood(name: 'A', kcalPer100: 100, fibersG: -1),
        CustomFood(name: 'A', kcalPer100: 100, saltG: -0.01),
      ];

      for (final food in cases) {
        expect(
          () => UserDatabase.instance.insertCustomFood(food),
          throwsA(isA<CustomFoodValidationException>()),
        );
      }
    });

    test(
      'hodnota z toho cukry nesmí být vyšší než celkové sacharidy',
      () async {
        final invalid = CustomFood(
          name: 'Sušenka',
          kcalPer100: 450,
          carbsG: 50,
          sugarsG: 50.1,
        );

        expect(
          () => UserDatabase.instance.insertCustomFood(invalid),
          throwsA(isA<CustomFoodValidationException>()),
        );
      },
    );

    test(
      'hodnota z toho nasycené MK nesmí být vyšší než celkové tuky',
      () async {
        final invalid = CustomFood(
          name: 'Máslo',
          kcalPer100: 720,
          fatG: 80,
          saturatedFatG: 81,
        );

      expect(
        () => UserDatabase.instance.insertCustomFood(invalid),
        throwsA(isA<CustomFoodValidationException>()),
      );
    });

    test('energie nesmí přesáhnout 10 000 kcal a součet živin nesmí přesáhnout 100 g',
        () async {
      // 10 000 kcal succeeds; > 10 000 throws.
      final maxKcalValid = CustomFood(
        name: 'Max kcal',
        kcalPer100: 10000,
        fatG: 100,
      );
      expect(
        await UserDatabase.instance.insertCustomFood(maxKcalValid),
        greaterThan(0),
      );

      final tooManyKcal = CustomFood(
        name: 'Moc kcal',
        kcalPer100: 10000.1,
        fatG: 100,
      );
      expect(
        () => UserDatabase.instance.insertCustomFood(tooManyKcal),
        throwsA(isA<CustomFoodValidationException>()),
      );

      // Single nutrient > 100 g throws.
      final singleOver100 = CustomFood(
        name: 'Moc bílkovin',
        kcalPer100: 400,
        proteinG: 100.1,
      );
      expect(
        () => UserDatabase.instance.insertCustomFood(singleOver100),
        throwsA(isA<CustomFoodValidationException>()),
      );

      // Combined non-overlapping nutrients == 100 g (even with sugars/sat fat) succeeds.
      final exact100 = CustomFood(
        name: 'Přesně 100',
        kcalPer100: 500,
        proteinG: 20,
        carbsG: 50,
        sugarsG: 40,
        fatG: 20,
        saturatedFatG: 15,
        fibersG: 8,
        saltG: 2,
      );
      expect(
        await UserDatabase.instance.insertCustomFood(exact100),
        greaterThan(0),
      );

      // Combined non-overlapping nutrients > 100 g throws.
      final combinedOver100 = CustomFood(
        name: 'Přes 100 g',
        kcalPer100: 500,
        proteinG: 40,
        carbsG: 30,
        fatG: 25,
        fibersG: 5,
        saltG: 1,
      );
      expect(
        () => UserDatabase.instance.insertCustomFood(combinedOver100),
        throwsA(isA<CustomFoodValidationException>()),
      );
    });
  });

  group('CustomFood CRUD, vyhledávání, jídelníček a recepty (AC)', () {
    setUp(databaseScope.setUp);
    tearDown(databaseScope.tearDown);

    test(
      'vytvoření, úprava, smazání a okamžité dohledání podle názvu',
      () async {
        final db = UserDatabase.instance;
        final searchService = FoodSearchService();

        // 1. Vytvoření
        final id = await db.insertCustomFood(
          CustomFood(
            name: 'Ovesné vločky jemné',
            kcalPer100: 370,
            proteinG: 13,
            carbsG: 59,
            sugarsG: 1,
            fatG: 7,
            saturatedFatG: 1.3,
            fibersG: 10,
            saltG: 0.02,
          ),
        );

        // 2. Ihned dohledatelné podle názvu přes FoodSearchService
        final foundAfterInsert = await searchService.searchCustomFoods(
          'Ovesné',
          limit: 20,
        );
        expect(foundAfterInsert.length, 1);
        expect(foundAfterInsert.first.id, id);
        expect(foundAfterInsert.first.kcalPer100, 370);

        // 3. Úprava
        final existing = await db.getCustomFoodById(id);
        await db.updateCustomFood(
          existing!.copyWith(name: 'Ovesné vločky BIO', kcalPer100: 375),
        );

        final foundAfterUpdate = await searchService.searchCustomFoods(
          'BIO',
          limit: 20,
        );
        expect(foundAfterUpdate.length, 1);
        expect(foundAfterUpdate.first.kcalPer100, 375);

        // 4. Smazání
        await db.deleteCustomFood(id);
        final foundAfterDelete = await searchService.searchCustomFoods(
          'Ovesné',
          limit: 20,
        );
        expect(foundAfterDelete, isEmpty);
      },
    );

    test(
      'vlastní potravinu lze zapsat do denního jídelníčku i do receptu',
      () async {
        final db = UserDatabase.instance;

        final foodId = await db.insertCustomFood(
          CustomFood(
            name: 'Domácí tvaroh',
            kcalPer100: 100,
            proteinG: 12,
            carbsG: 4,
            sugarsG: 4,
            fatG: 3.5,
            saturatedFatG: 2.1,
          ),
        );

        // Zápis do denního jídelníčku
        final entryId = await db.insertDiaryEntry(
          DiaryEntry(
            foodId: 0,
            customFoodId: foodId,
            foodName: 'Domácí tvaroh',
            amount: 200,
            kcal: 200,
            proteinG: 24,
            carbsG: 8,
            sugarsG: 8,
            fatG: 7,
            saturatedFatG: 4.2,
            mealType: 'breakfast',
            date: '2026-12-04',
          ),
        );
        expect(entryId, greaterThan(0));

        final entries = await db.getDiaryEntriesByDate('2026-12-04');
        expect(entries.length, 1);
        expect(entries.first.customFoodId, foodId);
        expect(entries.first.kcal, 200);

        // Použití jako suroviny při tvorbě receptu (2 porce)
        final mealId = await db.insertCustomMeal(
          CustomMeal(name: 'Tvarohový dezert', totalPortions: 2),
          [
            CustomMealIngredient(
              mealId: 0,
              customFoodId: foodId,
              foodName: 'Domácí tvaroh',
              amountGrams: 200,
              kcal: 200,
              proteinG: 24,
              carbsG: 8,
              fatG: 7,
            ),
          ],
        );

        final portion = await db.getPortionNutrition(mealId);
        expect(portion['kcal'], 100);
        expect(portion['protein_g'], 12);
      },
    );
  });

  group('CustomFoodScreen widget testy', () {
    setUp(databaseScope.setUp);
    tearDown(databaseScope.tearDown);

    testWidgets(
        'vytvoří produkt s nepovinnými poli jako 0 a zobrazí ho v Uložené',
        (tester) async {
      _configurePhoneViewport(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomFoodScreen(userDatabase: UserDatabase.instance),
        ),
      );
      await _pumpDb(tester);

      // No * indicators in redesigned UI.
      expect(find.text('Název'), findsOneWidget);
      expect(find.text('Název potraviny *'), findsNothing);
      expect(find.text('Energie'), findsOneWidget);
      expect(find.text('Energie *'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Mandlové mléko',
      );
      await tester.tap(find.text('na 100 ml'));
      await tester.pump();
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '24',
      );

      // Bílkoviny, Sacharidy, Tuky are mandatory (0 is allowed).
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pump();
      expect(find.text('Povinný údaj'), findsNWidgets(3));

      await tester.enterText(
        find.byKey(const Key('custom_food_protein_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_carbs_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '0',
      );

      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await _pumpDb(tester);

      final all =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomFoods());
      expect(all!.length, 1);
      expect(all.first.name, 'Mandlové mléko');
      expect(all.first.unit, 'ml');
      expect(all.first.proteinG, 0.0);

      // Open SavedCustomItemsScreen via Vlastní jídla header pill.
      expect(
        find.descendant(
          of: find.byKey(const Key('custom_food_saved_button')),
          matching: find.text('Vlastní jídla'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('custom_food_saved_button')));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(find.text('Mandlové mléko'), findsOneWidget);
      expect(find.text('24 kcal'), findsOneWidget);
      expect(find.text(' / 100 ml'), findsOneWidget);

      // Tapping item opens "Upravit potravinu" with Uložené button still visible.
      await tester.tap(find.text('Mandlové mléko'));
      await _pumpDb(tester);

      expect(find.text('Upravit potravinu'), findsOneWidget);
      expect(find.byKey(const Key('custom_food_saved_button')), findsOneWidget);
      expect(find.byKey(const Key('custom_items_tab_switcher')), findsNothing);
      expect(find.text('Uložit změny'), findsOneWidget);
      expect(find.text('Smazat potravinu'), findsOneWidget);

      // Edit name and save changes.
      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Mandlové mléko neslazené',
      );
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(find.text('Mandlové mléko neslazené'), findsOneWidget);

      // Re-open and delete.
      await tester.tap(find.text('Mandlové mléko neslazené'));
      await _pumpDb(tester);
      await tester.tap(find.byKey(const Key('custom_food_delete_editing_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Smazat'));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(find.text('Mandlové mléko neslazené'), findsNothing);
      final remaining =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomFoods());
      expect(remaining, isEmpty);
    });

    testWidgets('zobrazí chybu, pokud jsou cukry vyšší než sacharidy',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomFoodScreen(userDatabase: UserDatabase.instance),
        ),
      );
      await _pumpDb(tester);

      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Test sladkost',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '200',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_protein_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_carbs_field')),
        '10',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_sugars_field')),
        '15',
      );

      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pump();

      expect(find.text('Vyšší než sacharidy'), findsOneWidget);
      final all = await tester.runAsync(
        () => UserDatabase.instance.getAllCustomFoods(),
      );
      expect(all, isEmpty);
    });

    testWidgets(
        'stisknutí Enter v nutričních polích přesune fokus na další pole pod ním',
        (tester) async {
      _configurePhoneViewport(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomFoodScreen(userDatabase: UserDatabase.instance),
        ),
      );
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_food_kcal_field')));
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();

      final proteinField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('custom_food_protein_field')),
          matching: find.byType(TextField),
        ),
      );
      expect(proteinField.focusNode?.hasFocus, isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      final carbsField = tester.widget<TextField>(
        find.descendant(
          of: find.byKey(const Key('custom_food_carbs_field')),
          matching: find.byType(TextField),
        ),
      );
      expect(carbsField.focusNode?.hasFocus, isTrue);
    });

    testWidgets(
        'blokuje energii nad 10 000 kcal, jednotlivé živiny nad 100 g i jejich součet nad 100 g',
        (tester) async {
      _configurePhoneViewport(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomFoodScreen(userDatabase: UserDatabase.instance),
        ),
      );
      await _pumpDb(tester);

      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Test limit',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '10001',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_protein_field')),
        '101',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_carbs_field')),
        '0',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '0',
      );

      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pump();
      expect(find.text('Max. 10 000 kcal'), findsOneWidget);
      expect(find.text('Max. 100 g'), findsOneWidget);

      // Fix individual fields to <= 10 000 kcal and <= 100 g, but combined total = 105 g > 100 g.
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '10000',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_protein_field')),
        '40',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_carbs_field')),
        '40',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '25',
      );

      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await _pumpDb(tester);
      expect(
        find.text(
          'Součet živin (bílkoviny, sacharidy, tuky, vláknina, sůl) nesmí být vyšší než 100 g.',
        ),
        findsOneWidget,
      );
      final beforeFix =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomFoods());
      expect(beforeFix, isEmpty);

      // Lower fat to 20 -> total 100 g -> saves successfully.
      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '20',
      );
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await _pumpDb(tester);
      final afterFix =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomFoods());
      expect(afterFix!.length, 1);
      expect(afterFix.first.kcalPer100, 10000);
    });

    testWidgets(
        'energie zobrazuje Povinný údaj, chyby v polích i součet živin okamžitě zmizí po úpravě (i při úpravě potraviny) a používají jednotnou barvu chyby',
        (tester) async {
      _configurePhoneViewport(tester);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomFoodScreen(userDatabase: UserDatabase.instance),
        ),
      );
      await _pumpDb(tester);

      // Submit completely empty -> Název error + Povinný údaj for Energie, Bílkoviny, Sacharidy, Tuky.
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pump();
      expect(find.text('Vyplňte název potraviny'), findsOneWidget);
      expect(find.text('Vyplňte energii'), findsNothing);
      expect(find.text('Povinný údaj'), findsNWidgets(4));

      // Typing into Název immediately clears its error; typing into Energie clears one Povinný údaj.
      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Tvaroh',
      );
      await tester.pump();
      expect(find.text('Vyplňte název potraviny'), findsNothing);
      // Clearing Název back to empty keeps the warning hidden until next Save.
      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        '',
      );
      await tester.pump();
      expect(find.text('Vyplňte název potraviny'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Tvaroh',
      );

      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '70',
      );
      await tester.pump();
      expect(find.text('Povinný údaj'), findsNWidgets(3));

      await tester.enterText(
        find.byKey(const Key('custom_food_protein_field')),
        '105',
      );
      await tester.pump();
      expect(find.text('Povinný údaj'), findsNWidgets(2));
      expect(find.text('Max. 100 g'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('custom_food_protein_field')),
        '40',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_carbs_field')),
        '40',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '25',
      );
      await tester.pump();
      expect(find.text('Povinný údaj'), findsNothing);

      // Verify "Vyšší než tuky" wording and sticky-hide on edit.
      await tester.enterText(
        find.byKey(const Key('custom_food_sat_fat_field')),
        '30',
      );
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pump();
      expect(find.text('Vyšší než tuky'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('custom_food_sat_fat_field')),
        '28',
      );
      await tester.pump();
      expect(find.text('Vyšší než tuky'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('custom_food_sat_fat_field')),
        '',
      );
      await tester.pump();

      // Sum > 100 g error uses Theme.of(context).colorScheme.error and clears immediately when editing a nutrient.
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await _pumpDb(tester);
      const sumErrorText =
          'Součet živin (bílkoviny, sacharidy, tuky, vláknina, sůl) nesmí být vyšší než 100 g.';
      expect(find.text(sumErrorText), findsOneWidget);
      final sumWidget = tester.widget<Text>(find.text(sumErrorText));
      expect(
        sumWidget.style?.color,
        Theme.of(tester.element(find.text(sumErrorText))).colorScheme.error,
      );

      await tester.enterText(
        find.byKey(const Key('custom_food_fat_field')),
        '5',
      );
      await tester.pump();
      expect(find.text(sumErrorText), findsNothing);

      // Same behavior on editing an existing food.
      final existing = CustomFood(
        id: 1,
        name: 'Jogurt',
        kcalPer100: 60,
        proteinG: 4,
        carbsG: 5,
        fatG: 3,
      );
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('edit_custom_food_validation'),
          theme: AppTheme.light(),
          home: CustomFoodScreen(
            editingFood: existing,
            userDatabase: UserDatabase.instance,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        '',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '',
      );
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pump();
      expect(find.text('Vyplňte název potraviny'), findsOneWidget);
      expect(find.text('Povinný údaj'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Jogurt bílý',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '65',
      );
      await tester.pump();
      expect(find.text('Vyplňte název potraviny'), findsNothing);
      expect(find.text('Povinný údaj'), findsNothing);

      // Unchanged existing food save produces no notification.
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('edit_custom_food_noop_save'),
          theme: AppTheme.light(),
          home: CustomFoodScreen(
            editingFood: existing,
            userDatabase: UserDatabase.instance,
          ),
        ),
      );
      await _pumpDb(tester);
      await tester.tap(find.byKey(const Key('custom_food_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Potravina „Jogurt“ byla upravena.'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });
  });
}
