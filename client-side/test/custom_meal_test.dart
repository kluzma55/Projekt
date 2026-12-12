import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/custom_meal.dart';
import 'package:calculate/models/tables/food.dart';
import 'package:calculate/screens/custom_items_screen.dart';
import 'package:calculate/screens/custom_meal_screen.dart';
import 'package:calculate/screens/saved_custom_items_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/diary_action_flows.dart';
import 'package:calculate/widgets/primitives/app_macro_pill.dart';
import 'package:calculate/widgets/primitives/app_search_bar.dart';
import 'package:calculate/widgets/save_entry_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'helpers/test_database_scope.dart';

class _FakeFoodSearchService extends FoodSearchService {
  final List<FoodSearchResult> items;

  _FakeFoodSearchService(this.items);

  @override
  Future<List<FoodSearchResult>> searchByName(
    String query, {
    int? limit,
  }) async {
    final trimmed = query.trim().toLowerCase();
    final filtered = trimmed.isEmpty
        ? items
        : items
            .where(
              (item) =>
                  item.name.toLowerCase().contains(trimmed) ||
                  item.ean.toLowerCase().contains(trimmed),
            )
            .toList();
    if (limit != null && filtered.length > limit) {
      return filtered.take(limit).toList();
    }
    return filtered;
  }

  @override
  Future<List<FoodSearchResult>> searchIngredients(
    String query, {
    int? limit,
  }) async {
    final trimmed = query.trim().toLowerCase();
    final filtered = items
        .where((item) => item.source != FoodSource.meal)
        .where(
          (item) =>
              trimmed.isEmpty ||
              item.name.toLowerCase().contains(trimmed) ||
              item.ean.toLowerCase().contains(trimmed),
        )
        .toList();
    if (limit != null && filtered.length > limit) {
      return filtered.take(limit).toList();
    }
    return filtered;
  }

  @override
  Future<List<FoodSearchResult>> searchByEan(String ean) async {
    final trimmed = ean.trim();
    return items.where((item) => item.ean == trimmed).toList();
  }
}

Future<void> _resetDatabase() async {
  await FoodDatabase.instance.close();
  await UserDatabase.instance.close();
  final dbPath = await getDatabasesPath();
  final foodFile = File(p.join(dbPath, 'food.db'));
  final appFile = File(p.join(dbPath, 'app.db'));
  if (await foodFile.exists()) await foodFile.delete();
  if (await appFile.exists()) await appFile.delete();
}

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
  final databaseScope = TestDatabaseScope('custom_meal_test_');

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('CustomMeal CRUD, search & diary integration', () {
    setUp(_resetDatabase);
    tearDown(() async {
      await FoodDatabase.instance.close();
      await UserDatabase.instance.close();
    });

    test('vloží recept s více surovinami, uloží hodnoty na 100 g, upraví ho a smaže',
        () async {
      final db = UserDatabase.instance;

      final customRiceId = await db.insertCustomFood(
        CustomFood(
          name: 'Rýže basmati',
          kcalPer100: 350,
          proteinG: 8,
          carbsG: 77,
          sugarsG: 0.5,
          fatG: 1,
          saturatedFatG: 0.2,
          fibersG: 2,
          saltG: 0.01,
        ),
      );

      final mealId = await db.insertCustomMeal(
        CustomMeal(name: 'Kuřecí rizoto', totalPortions: 1, unit: 'g'),
        [
          const CustomMealIngredient(
            mealId: 0,
            foodId: 10,
            foodName: 'Kuřecí prsa',
            amountGrams: 200,
            unit: 'g',
            kcal: 220,
            proteinG: 46,
            carbsG: 0,
            sugarsG: 0,
            fatG: 2.4,
            saturatedFatG: 0.6,
            fibersG: 0,
            saltG: 0.3,
          ),
          CustomMealIngredient(
            mealId: 0,
            customFoodId: customRiceId,
            foodName: 'Rýže basmati',
            amountGrams: 100,
            unit: 'g',
            kcal: 350,
            proteinG: 8,
            carbsG: 77,
            sugarsG: 0.5,
            fatG: 1,
            saturatedFatG: 0.2,
            fibersG: 2,
            saltG: 0.01,
          ),
        ],
      );

      final meals = await db.getAllCustomMeals();
      expect(meals.length, 1);
      expect(meals.first.id, mealId);
      expect(meals.first.name, 'Kuřecí rizoto');
      expect(meals.first.totalWeight, 300);
      expect(meals.first.kcalPer100, closeTo(190.0, 0.01));
      expect(meals.first.proteinG, closeTo(18.0, 0.01));
      expect(meals.first.sugarsG, closeTo(0.166, 0.01));
      expect(meals.first.fibersG, closeTo(0.666, 0.01));

      final ingredients = await db.getMealIngredients(mealId);
      expect(ingredients.length, 2);
      expect(ingredients[0].foodId, 10);
      expect(ingredients[1].customFoodId, customRiceId);

      // Update recipe
      await db.updateCustomMeal(
        CustomMeal(id: mealId, name: 'Kuřecí rizoto se zeleninou', unit: 'g'),
        [
          const CustomMealIngredient(
            mealId: 0,
            foodId: 10,
            foodName: 'Kuřecí prsa',
            amountGrams: 250,
            kcal: 275,
            proteinG: 57.5,
            carbsG: 0,
            fatG: 3,
          ),
        ],
      );

      final updatedMeals = await db.getAllCustomMeals();
      expect(updatedMeals.single.name, 'Kuřecí rizoto se zeleninou');
      expect(updatedMeals.single.kcalPer100, closeTo(110.0, 0.01));

      await db.deleteCustomMeal(mealId);
      expect(await db.getAllCustomMeals(), isEmpty);
      expect(await db.getMealIngredients(mealId), isEmpty);
    });

    test('recept se zobrazí ve vyhledávání potravin (ne v ingrediencích) a zapíše se do deníku',
        () async {
      final db = UserDatabase.instance;
      await FoodDatabase.instance.insertFood(
        Food(
          id: 5,
          name: 'Ovesné vločky',
          kcalPer100: 370,
          proteinG: 13,
          carbsG: 60,
          sugarsG: 1,
          fatG: 7,
          saturatedFatG: 1.5,
          fibersG: 10,
          saltG: 0.02,
        ),
      );

      final mealId = await db.insertCustomMeal(
        CustomMeal(name: 'Domácí smoothie', unit: 'ml'),
        const [
          CustomMealIngredient(
            mealId: 0,
            foodId: 5,
            foodName: 'Ovesné vločky',
            amountGrams: 50,
            unit: 'g',
            kcal: 185,
            proteinG: 6.5,
            carbsG: 30,
            sugarsG: 0.5,
            fatG: 3.5,
            saturatedFatG: 0.75,
            fibersG: 5,
            saltG: 0.01,
          ),
          CustomMealIngredient(
            mealId: 0,
            foodId: 6,
            foodName: 'Mléko',
            amountGrams: 150,
            unit: 'ml',
            kcal: 75,
            proteinG: 5,
            carbsG: 7.5,
            sugarsG: 7.5,
            fatG: 2.25,
            saturatedFatG: 1.5,
            fibersG: 0,
            saltG: 0.15,
          ),
        ],
      );

      final searchService = FoodSearchService();
      final diarySearch = await searchService.searchByName('Domácí', limit: 20);
      expect(diarySearch.length, 1);
      expect(diarySearch.first.source, FoodSource.meal);
      expect(diarySearch.first.unit, 'ml');
      expect(diarySearch.first.kcalPer100, closeTo(130.0, 0.01));

      // Recipes must NOT appear when searching for ingredients of another recipe.
      final ingredientSearch =
          await searchService.searchIngredients('Domácí', limit: 20);
      expect(ingredientSearch, isEmpty);

      // Logging the recipe to diary stores mealId and scaled values.
      final diaryService = DiaryEntryService();
      final result = await diaryService.saveEntry(
        selectedFood: diarySearch.first,
        amountText: '200',
        mealType: 'Snídaně',
        date: '2026-12-10',
        isFluidIntake: true,
      );
      expect(result.isValid, isTrue);
      expect(result.entry!.mealId, mealId);
      expect(result.entry!.kcal, closeTo(260.0, 0.01));
      expect(result.entry!.unit, 'ml');
    });
  });

  group('CustomMealScreen widget testy', () {
    testWidgets('validuje prázdný název i recept s méně než 2 surovinami',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Ovesné vločky',
          source: FoodSource.catalog,
          kcalPer100: 370,
          proteinPer100: 13,
          carbsPer100: 60,
          fatPer100: 7,
          unit: 'g',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsOneWidget);
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );
      final nameErrorWidget =
          tester.widget<Text>(find.text('Vyplňte název receptu'));
      final ingredientsErrorWidget = tester.widget<Text>(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
      );
      expect(
        ingredientsErrorWidget.style?.color,
        nameErrorWidget.style?.color ??
            Theme.of(
              tester.element(
                find.text('Recept musí obsahovat alespoň 2 potraviny'),
              ),
            ).colorScheme.error,
      );
      expect(
        find.descendant(
          of: find.byType(AppActionFooter),
          matching: find.text('Recept musí obsahovat alespoň 2 potraviny'),
        ),
        findsNothing,
      );

      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Prázdný recept',
      );
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();

      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );

      // Adding only 1 ingredient still blocks both save buttons.
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Ovesné vločky'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('custom_meal_save_and_log_button')));
      await tester.pump();
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );

      final meals =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomMeals());
      expect(meals, isEmpty);
    });

    testWidgets(
        'přidá suroviny v g i ml (bez jiných receptů), upraví gramáž inline a uloží recept',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final customMilkId = await tester.runAsync(
        () => UserDatabase.instance.insertCustomFood(
          CustomFood(
            name: 'Mandlové mléko',
            unit: 'ml',
            kcalPer100: 25,
            proteinG: 1,
            carbsG: 3,
            fatG: 1,
          ),
        ),
      );

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Ovesné vločky',
          source: FoodSource.catalog,
          kcalPer100: 370,
          proteinPer100: 13,
          carbsPer100: 60,
          fatPer100: 7,
          unit: 'g',
        ),
        FoodSearchResult(
          id: customMilkId!,
          name: 'Mandlové mléko',
          source: FoodSource.custom,
          kcalPer100: 25,
          proteinPer100: 1,
          carbsPer100: 3,
          fatPer100: 1,
          unit: 'ml',
        ),
        const FoodSearchResult(
          id: 99,
          name: 'Jiný recept',
          source: FoodSource.meal,
          kcalPer100: 200,
          proteinPer100: 10,
          carbsPer100: 20,
          fatPer100: 5,
          unit: 'g',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Ovesný nápoj',
      );
      // Switch recipe unit to ml.
      await tester.tap(find.text('na 100 ml'));
      await tester.pump();

      // Open ingredient picker and confirm other recipes are excluded.
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      expect(find.text('Jiný recept'), findsNothing);

      // 1. Ovesné vločky (100 g -> 370 kcal)
      await tester.tap(find.text('Ovesné vločky'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);

      // 2. Mandlové mléko (200 ml -> 50 kcal)
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Mandlové mléko'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, '200');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);

      // Verify ingredient rows keep their own units (g and ml) even though recipe is ml.
      expect(find.text('Celkem na recept (300 ml)'), findsOneWidget);
      expect(find.text('420 kcal'), findsOneWidget);

      // Edit first ingredient amount inline from 100 -> 50 g (185 kcal + 50 kcal = 235 kcal).
      await tester.enterText(
        find.byKey(const Key('ingredient_amount_0')),
        '50',
      );
      await tester.pump();

      expect(find.text('Celkem na recept (250 ml)'), findsOneWidget);
      expect(find.text('235 kcal'), findsOneWidget);

      // Save recipe.
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await _pumpDb(tester);

      expect(find.text('Recept se nepodařilo uložit.'), findsNothing);
      expect(find.text('Recept „Ovesný nápoj“ byl uložen.'), findsOneWidget);

      final savedMeals =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomMeals());
      expect(savedMeals!.length, 1);
      expect(savedMeals.first.name, 'Ovesný nápoj');
      expect(savedMeals.first.unit, 'ml');
      expect(savedMeals.first.kcalPer100, closeTo(94.0, 0.01));

      final savedIngredients = await tester.runAsync(
        () => UserDatabase.instance.getMealIngredients(savedMeals.first.id!),
      );
      expect(savedIngredients!.length, 2);
      expect(savedIngredients[0].unit, 'g');
      expect(savedIngredients[0].amountGrams, 50);
      expect(savedIngredients[1].unit, 'ml');
      expect(savedIngredients[1].amountGrams, 200);
    });

    testWidgets('umožní otevřít recept z Uložené, upravit ho i smazat',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      await tester.runAsync(
        () => UserDatabase.instance.insertCustomMeal(
          CustomMeal(name: 'Ovesná kaše', unit: 'g'),
          const [
            CustomMealIngredient(
              mealId: 0,
              foodId: 3,
              foodName: 'Ovesné vločky',
              amountGrams: 80,
              kcal: 296,
              proteinG: 10.4,
              carbsG: 47.2,
              fatG: 5.6,
            ),
            CustomMealIngredient(
              mealId: 0,
              foodId: 4,
              foodName: 'Mléko',
              unit: 'ml',
              amountGrams: 20,
              kcal: 74,
              proteinG: 2.6,
              carbsG: 11.8,
              fatG: 1.4,
            ),
          ],
        ),
      );

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 4,
          name: 'Mléko',
          source: FoodSource.catalog,
          kcalPer100: 370,
          proteinPer100: 13,
          carbsPer100: 59,
          fatPer100: 7,
          unit: 'ml',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomItemsScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
            initialTab: CustomItemTab.meal,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_items_saved_button')));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(find.text('Ovesná kaše'), findsOneWidget);
      expect(find.text('370 kcal'), findsOneWidget);
      expect(find.text(' / 100 g'), findsOneWidget);

      // Tap recipe row to open "Upravit recept".
      await tester.tap(find.text('Ovesná kaše'));
      await _pumpDb(tester);

      expect(find.text('Upravit recept'), findsOneWidget);
      expect(find.byKey(const Key('custom_items_tab_switcher')), findsNothing);
      expect(find.byKey(const Key('custom_meal_saved_button')), findsOneWidget);
      expect(find.text('Smazat recept'), findsOneWidget);
      expect(find.text('Uložit změny'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Ovesná kaše s proteinem',
      );
      // Removing an ingredient leaving only 1 blocks saving changes.
      await tester.drag(find.text('Mléko'), const Offset(-350, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );

      // Re-add 2nd ingredient and save changes.
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Mléko'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(find.text('Ovesná kaše s proteinem'), findsOneWidget);

      // Open again and delete.
      await tester.tap(find.text('Ovesná kaše s proteinem'));
      await _pumpDb(tester);
      await tester.tap(find.byKey(const Key('custom_meal_delete_editing_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Smazat'));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(find.text('Ovesná kaše s proteinem'), findsNothing);
      final remaining =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomMeals());
      expect(remaining, isEmpty);
    });
  });

  group('CustomItemsScreen přepínání produkt / recept', () {
    setUp(databaseScope.setUp);
    tearDown(databaseScope.tearDown);

    testWidgets(
        'přepíná Potravina / Recept se správnými nadpisy a Uložené limituje 50 položek s checkboxem Ukázat vše',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      await tester.runAsync(() async {
        for (int i = 1; i <= 55; i++) {
          await UserDatabase.instance.insertCustomFood(
            CustomFood(name: 'Položka $i', kcalPer100: 100 + i.toDouble()),
          );
        }
        await UserDatabase.instance.insertCustomMeal(
          CustomMeal(name: 'Můj recept', unit: 'g'),
          const [
            CustomMealIngredient(
              mealId: 0,
              foodId: 1,
              foodName: 'Surovina',
              amountGrams: 100,
              kcal: 250,
              proteinG: 10,
              carbsG: 30,
              fatG: 8,
            ),
          ],
        );
      });

      final fakeSearchService = _FakeFoodSearchService(const []);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => DiaryActionFlows.addCustomFood(
                    context: context,
                    date: DateTime(2026, 12, 5),
                    userDatabase: UserDatabase.instance,
                    foodSearchService: fakeSearchService,
                  ),
                  child: const Text('Vlastní'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Vlastní'));
      await _pumpDb(tester);

      expect(find.text('Vlastní potravina'), findsOneWidget);
      expect(find.byKey(const Key('custom_items_tab_switcher')), findsOneWidget);
      expect(find.text('Potravina'), findsOneWidget);
      expect(find.text('Recept'), findsOneWidget);
      expect(find.byKey(const Key('custom_food_name_field')), findsOneWidget);

      await tester.tap(find.text('Recept'));
      await _pumpDb(tester);

      expect(find.text('Vlastní recept'), findsOneWidget);
      expect(find.byKey(const Key('custom_meal_name_field')), findsOneWidget);

      // Navigate to Vlastní jídla.
      await tester.tap(find.byKey(const Key('custom_items_saved_button')));
      await _pumpDb(tester);

      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(SavedCustomItemsScreen),
          matching: find.text('Vlastní jídla'),
        ),
        findsOneWidget,
      );
      expect(find.text('(50 výsledků)'), findsOneWidget);

      // Toggle "Ukázat vše" to display all 56 items.
      await tester.tap(find.byKey(const Key('saved_items_show_all_checkbox')));
      await _pumpDb(tester);

      expect(find.text('(56 výsledků)'), findsOneWidget);

      // Filter by Recepty.
      await tester.tap(find.byKey(const Key('saved_filter_meals')));
      await _pumpDb(tester);

      expect(find.text('(1 výsledek)'), findsOneWidget);
      expect(find.text('Můj recept'), findsOneWidget);
    });

    testWidgets(
        'škáluje se bez přetečení na úzkém displeji 320px s 1.4x velikostí písma',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      await tester.runAsync(
        () => UserDatabase.instance.insertCustomMeal(
          CustomMeal(name: 'Dlouhý název testovacího receptu', unit: 'g'),
          const [
            CustomMealIngredient(
              mealId: 0,
              foodId: 1,
              foodName: 'Kuřecí prsa s dlouhým názvem',
              amountGrams: 250,
              kcal: 275,
              proteinG: 57.5,
              carbsG: 0,
              fatG: 3,
            ),
          ],
        ),
      );

      final fakeSearchService = _FakeFoodSearchService(const []);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: MaterialApp(
            theme: AppTheme.light(),
            home: CustomItemsScreen(
              userDatabase: UserDatabase.instance,
              foodSearchService: fakeSearchService,
            ),
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.tap(find.text('Recept'));
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_items_saved_button')));
      await _pumpDb(tester);

      await tester.tap(find.text('Dlouhý název testovacího receptu'));
      await _pumpDb(tester);
    });

    testWidgets(
        'zarovná přepínač jednotek doprava, zarovná g/kcal vpravo a dialog suroviny lze zavřít klepnutím mimo',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Avokádo',
          source: FoodSource.catalog,
          kcalPer100: 160,
          proteinPer100: 2,
          carbsPer100: 8.5,
          fatPer100: 14.7,
          unit: 'g',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomItemsScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      // 1. Right edge of AppUnitPillSwitch aligns with the form field right edge,
      // and EAN field height matches Name field height.
      final nameFieldRect =
          tester.getRect(find.byKey(const Key('custom_food_name_field')));
      final eanFieldRect =
          tester.getRect(find.byKey(const Key('custom_food_ean_field')));
      expect(eanFieldRect.height, closeTo(nameFieldRect.height, 1.0));

      final unitSwitchRect = tester.getRect(find.byType(AppUnitPillSwitch));
      expect(unitSwitchRect.right, closeTo(nameFieldRect.right, 1.0));

      // 2. Right edge of 'g' matches right edge of 'kcal' in nutrient fields.
      final kcalUnitRect = tester.getRect(find.text('kcal').first);
      final gramUnitRect = tester.getRect(find.text('g').first);
      expect(gramUnitRect.right, closeTo(kcalUnitRect.right, 1.0));

      // 3. Switch to Recept and check alignment + tapping outside picker sheet dismisses it.
      await tester.tap(find.text('Recept'));
      await _pumpDb(tester);

      final mealNameRect =
          tester.getRect(find.byKey(const Key('custom_meal_name_field')));
      final mealSwitchRect = tester.getRect(find.byType(AppUnitPillSwitch));
      expect(mealSwitchRect.right, closeTo(mealNameRect.right, 1.0));

      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      expect(find.text('Přidat potravinu do receptu'), findsOneWidget);
      expect(find.text('Vyhledat jídlo...'), findsOneWidget);
      expect(find.text('Skenovat EAN'), findsOneWidget);

      // Tap near top outside the modal sheet to dismiss it (no X button needed).
      await tester.tapAt(const Offset(200, 40));
      await _pumpDb(tester);
      expect(find.text('Přidat potravinu do receptu'), findsNothing);

      // 4. Open Uložené and verify Ukázat vše sits to the right of Recepty pill & EAN search works.
      await tester.runAsync(
        () => UserDatabase.instance.insertCustomFood(
          CustomFood(
            name: 'Čokoláda hořká',
            ean: '8594001234567',
            kcalPer100: 540,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('custom_items_saved_button')));
      await _pumpDb(tester);

      final mealsPillRect =
          tester.getRect(find.byKey(const Key('saved_filter_meals')));
      final showAllRect =
          tester.getRect(find.byKey(const Key('saved_items_show_all_checkbox')));
      expect(showAllRect.left, greaterThanOrEqualTo(mealsPillRect.right));
      expect(find.text('Skenovat EAN'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('saved_items_search_field')),
        '8594001234567',
      );
      await tester.pump();
      expect(find.text('Čokoláda hořká'), findsOneWidget);
    });

    testWidgets(
        'surovina s vysokými kcal nepřeteče, nemá tlačítko X a lze ji smazat přejetím prstem',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Koncentrovaný tuk',
          source: FoodSource.catalog,
          kcalPer100: 99999,
          proteinPer100: 0,
          carbsPer100: 0,
          fatPer100: 9999,
          unit: 'g',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Koncentrovaný tuk'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, '10000');
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);

      // No overflow exception and no X button on ingredient row.
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('remove_ingredient_0')), findsNothing);
      expect(find.text('Koncentrovaný tuk'), findsOneWidget);

      // Swipe left past dismiss threshold removes the ingredient.
      await tester.drag(find.text('Koncentrovaný tuk'), const Offset(-350, 0));
      await tester.pumpAndSettle();
      expect(find.text('Koncentrovaný tuk'), findsNothing);
    });

    testWidgets(
        'přepínač na 100 g / na 100 ml má stejnou šířku obou položek',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: AppUnitPillSwitch(
                unit: 'g',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      final pillG = find.ancestor(
        of: find.text('na 100 g'),
        matching: find.byType(Container),
      ).first;
      final pillMl = find.ancestor(
        of: find.text('na 100 ml'),
        matching: find.byType(Container),
      ).first;

      expect(
        tester.getSize(pillG).width,
        closeTo(tester.getSize(pillMl).width, 0.5),
      );
    });

    testWidgets(
        'výběr položky v modalu skryje ostatní výsledky a klepnutí mimo je obnoví',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Avokádo',
          source: FoodSource.catalog,
          kcalPer100: 160,
          proteinPer100: 2,
          carbsPer100: 8.5,
          fatPer100: 14.7,
          unit: 'g',
        ),
        const FoodSearchResult(
          id: 2,
          name: 'Banán',
          source: FoodSource.catalog,
          kcalPer100: 89,
          proteinPer100: 1.1,
          carbsPer100: 22.8,
          fatPer100: 0.3,
          unit: 'g',
        ),
        const FoodSearchResult(
          id: 3,
          name: 'Basmati rýže vařená',
          source: FoodSource.catalog,
          kcalPer100: 121,
          proteinPer100: 3.1,
          carbsPer100: 25.4,
          fatPer100: 0.4,
          unit: 'g',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);

      expect(find.text('Avokádo'), findsOneWidget);
      expect(find.text('Banán'), findsOneWidget);
      expect(find.text('Basmati rýže vařená'), findsOneWidget);
      expect(find.text('121 kcal'), findsOneWidget);

      final unselectedContainer = find
          .ancestor(
            of: find.text('Basmati rýže vařená'),
            matching: find.byType(Container),
          )
          .first;
      final unselectedSize = tester.getSize(unselectedContainer);

      // Verify modal height stays identical before and after selecting an item when keyboard is closed.
      final sheetFinder = find.ancestor(
        of: find.text('Přidat potravinu do receptu'),
        matching: find.byType(ConstrainedBox),
      );
      final sheetHeightBeforeSelection =
          tester.getSize(sheetFinder.first).height;

      // Select Basmati rýže vařená: only it stays at top and amount panel appears.
      await tester.tap(find.text('Basmati rýže vařená'));
      await tester.pumpAndSettle();

      final sheetHeightAfterSelection =
          tester.getSize(sheetFinder.first).height;
      expect(
        sheetHeightAfterSelection,
        closeTo(sheetHeightBeforeSelection, 0.5),
      );

      expect(
        find.byKey(const Key('picker_selected_food_card')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('picker_amount_panel')), findsOneWidget);
      expect(find.text('Basmati rýže vařená'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('picker_selected_food_card')),
          matching: find.text('121 kcal'),
        ),
        findsOneWidget,
      );
      final amountPanelKcalText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('picker_amount_panel')),
          matching: find.text('121 kcal'),
        ),
      );
      expect(amountPanelKcalText.style?.color, AppColors.green);
      expect(find.text('Avokádo'), findsNothing);
      expect(find.text('Banán'), findsNothing);

      // Selected item keeps the exact same dimensions as before selection.
      final selectedSize =
          tester.getSize(find.byKey(const Key('picker_selected_food_card')));
      expect(selectedSize.width, closeTo(unselectedSize.width, 0.5));
      expect(selectedSize.height, closeTo(unselectedSize.height, 0.5));

      // Selected card sits near top, separated from the bottom amount panel.
      final selectedCardRect =
          tester.getRect(find.byKey(const Key('picker_selected_food_card')));
      final amountPanelRect =
          tester.getRect(find.byKey(const Key('picker_amount_panel')));
      expect(selectedCardRect.bottom, lessThan(amountPanelRect.top - 20));

      // Expanding keyboard tightens the gap between selected food and amount panel.
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(() => tester.view.viewInsets = FakeViewPadding.zero);
      await tester.pumpAndSettle();

      final keyboardSelectedRect =
          tester.getRect(find.byKey(const Key('picker_selected_food_card')));
      final keyboardPanelRect =
          tester.getRect(find.byKey(const Key('picker_amount_panel')));
      final keyboardGap = keyboardPanelRect.top - keyboardSelectedRect.bottom;
      expect(keyboardGap, greaterThan(16));
      expect(keyboardGap, lessThanOrEqualTo(40));

      // Tapping empty space under the selected item deselects, hides amount panel, and restores results.
      final emptySpacePoint = Offset(
        keyboardSelectedRect.center.dx,
        (keyboardSelectedRect.bottom + keyboardPanelRect.top) / 2,
      );
      await tester.tapAt(emptySpacePoint);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('picker_selected_food_card')),
        findsNothing,
      );
      expect(find.byKey(const Key('picker_amount_panel')), findsNothing);
      expect(find.text('Avokádo'), findsOneWidget);
      expect(find.text('Banán'), findsOneWidget);
      expect(find.text('Basmati rýže vařená'), findsOneWidget);

      // Re-selecting a food and tapping the search bar also deselects it and hides the amount panel.
      await tester.tap(find.text('Banán'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('picker_selected_food_card')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('picker_amount_panel')), findsOneWidget);

      await tester.tap(find.byType(AppSearchBar));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('picker_selected_food_card')),
        findsNothing,
      );
      expect(find.byKey(const Key('picker_amount_panel')), findsNothing);
      expect(find.text('Avokádo'), findsOneWidget);
      expect(find.text('Basmati rýže vařená'), findsOneWidget);
    });

    testWidgets(
        'zobrazí červené (!) u upravené či smazané suroviny v receptu a umožní aktualizaci',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final customId = await tester.runAsync(
        () => UserDatabase.instance.insertCustomFood(
          CustomFood(
            name: 'Proteinová tyčinka',
            unit: 'g',
            kcalPer100: 300,
            proteinG: 30,
            carbsG: 35,
            fatG: 5,
          ),
        ),
      );
      final catalogId = await tester.runAsync(
        () => FoodDatabase.instance.insertFood(
          Food(
            id: 50,
            name: 'Jablko',
            unit: 'g',
            kcalPer100: 52,
            proteinG: 0.3,
            carbsG: 14,
            sugarsG: 10,
            fatG: 0.2,
            saturatedFatG: 0,
            fibersG: 2.4,
            saltG: 0,
          ),
        ),
      );

      final mealId = await tester.runAsync(
        () => UserDatabase.instance.insertCustomMeal(
          CustomMeal(name: 'Svačina', unit: 'g'),
          [
            CustomMealIngredient(
              mealId: 0,
              customFoodId: customId,
              foodName: 'Proteinová tyčinka',
              unit: 'g',
              amountGrams: 100,
              kcal: 300,
              proteinG: 30,
              carbsG: 35,
              fatG: 5,
            ),
            CustomMealIngredient(
              mealId: 0,
              foodId: catalogId,
              foodName: 'Jablko',
              unit: 'g',
              amountGrams: 100,
              kcal: 52,
              proteinG: 0.3,
              carbsG: 14,
              fatG: 0.2,
            ),
          ],
        ),
      );
      final savedMeal = (await tester
              .runAsync(() => UserDatabase.instance.getAllCustomMeals()))!
          .firstWhere((m) => m.id == mealId);

      // Modify CustomFood AND catalog Food after saving the recipe.
      await tester.runAsync(
        () => UserDatabase.instance.updateCustomFood(
          CustomFood(
            id: customId,
            name: 'Nová tyčinka',
            unit: 'g',
            kcalPer100: 450,
            proteinG: 35,
            carbsG: 40,
            fatG: 12,
          ),
        ),
      );
      await tester.runAsync(
        () => FoodDatabase.instance.insertFood(
          Food(
            id: catalogId,
            name: 'Jablko',
            unit: 'g',
            kcalPer100: 70,
            proteinG: 0.3,
            carbsG: 18,
            sugarsG: 14,
            fatG: 0.2,
            saturatedFatG: 0,
            fibersG: 2.4,
            saltG: 0,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            editingMeal: savedMeal,
            userDatabase: UserDatabase.instance,
            foodDatabase: FoodDatabase.instance,
            foodSearchService: _FakeFoodSearchService(const []),
          ),
        ),
      );
      await _pumpDb(tester);

      // Both changed ingredients display the red (!) icon matching size 15.
      final warning0 = find.byKey(const Key('ingredient_changed_warning_0'));
      final warning1 = find.byKey(const Key('ingredient_changed_warning_1'));
      expect(warning0, findsOneWidget);
      expect(warning1, findsOneWidget);

      final warningIcon = tester.widget<Icon>(
        find.descendant(
          of: warning0,
          matching: find.byIcon(Icons.error_outline),
        ),
      );
      expect(warningIcon.size, 15);
      expect(
        warningIcon.color,
        Theme.of(tester.element(warning0)).colorScheme.error,
      );

      // Tap (!) on Proteinová tyčinka -> "Ponechat" leaves old values and keeps (!).
      await tester.tap(warning0);
      await tester.pumpAndSettle();
      expect(find.text('Změněná potravina'), findsOneWidget);
      await tester.tap(find.text('Ponechat'));
      await tester.pumpAndSettle();
      expect(warning0, findsOneWidget);
      expect(find.text('300 kcal'), findsOneWidget);

      // Tap (!) again -> "Aktualizovat" applies new nutrition & clears (!).
      await tester.tap(warning0);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Aktualizovat'));
      await tester.pumpAndSettle();
      expect(warning0, findsNothing);
      expect(find.text('Nová tyčinka'), findsOneWidget);
      expect(find.text('450 kcal'), findsOneWidget);

      // Deleting the remaining CustomFood after saving shows "Smazaná potravina" dialog.
      await tester.runAsync(() => UserDatabase.instance.deleteCustomFood(customId!));
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await _pumpDb(tester);

      final refreshedMeal = (await tester
              .runAsync(() => UserDatabase.instance.getAllCustomMeals()))!
          .firstWhere((m) => m.id == mealId);
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('deleted_source_check'),
          theme: AppTheme.light(),
          home: CustomMealScreen(
            editingMeal: refreshedMeal,
            userDatabase: UserDatabase.instance,
            foodDatabase: FoodDatabase.instance,
            foodSearchService: _FakeFoodSearchService(const []),
          ),
        ),
      );
      await _pumpDb(tester);

      expect(warning0, findsOneWidget);
      await tester.tap(warning0);
      await tester.pumpAndSettle();
      expect(find.text('Smazaná potravina'), findsOneWidget);
      await tester.tap(find.text('Zavřít'));
      await tester.pumpAndSettle();
    });
  });

  group('CustomItemsScreen draft persistence', () {
    setUp(databaseScope.setUp);
    tearDown(databaseScope.tearDown);

    testWidgets(
        'zachová rozepsanou potravinu i recept při přepínání záložek a návštěvě Uložené, zapomene až po odchodu',
        (tester) async {
      _configurePhoneViewport(tester);

      await tester.runAsync(
        () => UserDatabase.instance.insertCustomFood(
          CustomFood(name: 'Existující tvaroh', kcalPer100: 67, proteinG: 12),
        ),
      );

      final fakeSearch = _FakeFoodSearchService(const [
        FoodSearchResult(
          id: 1,
          name: 'Jablko',
          source: FoodSource.catalog,
          kcalPer100: 52,
          proteinPer100: 0.3,
          carbsPer100: 14,
          fatPer100: 0.2,
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CustomItemsScreen(
                        userDatabase: UserDatabase.instance,
                        foodSearchService: fakeSearch,
                      ),
                    ),
                  ),
                  child: const Text('Otevřít vlastní'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Otevřít vlastní'));
      await _pumpDb(tester);

      // Fill Potravina draft.
      await tester.enterText(
        find.byKey(const Key('custom_food_name_field')),
        'Rozepsaná potravina',
      );
      await tester.enterText(
        find.byKey(const Key('custom_food_kcal_field')),
        '315',
      );

      // Switch to Recept and fill draft + add 1 ingredient.
      await tester.tap(find.text('Recept'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Rozepsaný recept',
      );
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Jablko'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);

      // Switch back to Potravina -> draft still intact.
      await tester.tap(find.text('Potravina'));
      await tester.pumpAndSettle();
      expect(find.text('Rozepsaná potravina'), findsOneWidget);
      expect(find.text('315'), findsOneWidget);

      // Navigate to Uložené -> open a different saved food -> back -> back -> both drafts remain.
      await tester.tap(find.byKey(const Key('custom_items_saved_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Existující tvaroh'));
      await _pumpDb(tester);
      expect(find.text('Upravit potravinu'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left));
      await _pumpDb(tester);
      expect(find.byType(SavedCustomItemsScreen), findsOneWidget);
      await tester.tap(find.byIcon(Icons.chevron_left));
      await _pumpDb(tester);

      expect(find.text('Rozepsaná potravina'), findsOneWidget);
      expect(find.text('315'), findsOneWidget);
      await tester.tap(find.text('Recept'));
      await tester.pumpAndSettle();
      expect(find.text('Rozepsaný recept'), findsOneWidget);
      expect(find.text('Jablko'), findsOneWidget);

      // Leaving CustomItemsScreen completely resets drafts on re-entry.
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Otevřít vlastní'));
      await _pumpDb(tester);
      expect(find.text('Rozepsaná potravina'), findsNothing);
    });

    testWidgets(
        'chyby v receptu zůstanou trvale skryté po úpravě i při následném smazání textu nebo suroviny (i v editaci)',
        (tester) async {
      _configurePhoneViewport(tester);

      final fakeSearch = _FakeFoodSearchService(const [
        FoodSearchResult(
          id: 1,
          name: 'Jablko',
          source: FoodSource.catalog,
          kcalPer100: 52,
          proteinPer100: 0.3,
          carbsPer100: 14,
          fatPer100: 0.2,
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearch,
          ),
        ),
      );
      await _pumpDb(tester);

      // Submit empty -> both warnings appear.
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsOneWidget);
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );

      // Type in name then clear it -> name warning stays permanently hidden.
      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'A',
      );
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        '',
      );
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsNothing);

      // Add 1 ingredient -> ingredient warning hides and stays hidden even if swiped away.
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Jablko'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Přidat'));
      await _pumpDb(tester);
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsNothing,
      );

      // Also verify editing an existing meal follows the exact same sticky-hide behavior.
      final mealId = await tester.runAsync(
        () => UserDatabase.instance.insertCustomMeal(
          CustomMeal(name: 'Existující recept', unit: 'g'),
          const [
            CustomMealIngredient(
              mealId: 0,
              foodId: 1,
              foodName: 'Jablko',
              amountGrams: 100,
              kcal: 52,
              proteinG: 0.3,
              carbsG: 14,
              fatG: 0.2,
            ),
          ],
        ),
      );
      final savedMeal = (await tester.runAsync(
        () => UserDatabase.instance.getAllCustomMeals(),
      ))!
          .firstWhere((m) => m.id == mealId);

      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('edit_meal_sticky_errors'),
          theme: AppTheme.light(),
          home: CustomMealScreen(
            editingMeal: savedMeal,
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearch,
          ),
        ),
      );
      await _pumpDb(tester);

      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        '',
      );
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsOneWidget);
      expect(
        find.text('Recept musí obsahovat alespoň 2 potraviny'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'B',
      );
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsNothing);
      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        '',
      );
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsNothing);

      // Unchanged existing recipe save produces no notification.
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('edit_meal_noop_save'),
          theme: AppTheme.light(),
          home: CustomMealScreen(
            editingMeal: savedMeal,
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearch,
          ),
        ),
      );
      await _pumpDb(tester);
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Recept „Kaše“ byl upraven.'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
        'klepnutí na vybranou i přidanou surovinu zobrazí nutriční hodnoty na 100 g/ml',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
      });

      final fakeSearch = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Řecký jogurt',
          source: FoodSource.catalog,
          kcalPer100: 96,
          proteinPer100: 9.0,
          carbsPer100: 3.5,
          sugarsPer100: 3.2,
          fatPer100: 5.0,
          saturatedFatPer100: 3.1,
          fibersPer100: 0.4,
          saltPer100: 0.12,
          unit: 'g',
        ),
        const FoodSearchResult(
          id: 2,
          name: 'Mandlové mléko',
          source: FoodSource.catalog,
          kcalPer100: 29,
          proteinPer100: 7.04,
          carbsPer100: 7.0,
          fatPer100: 1.0,
          unit: 'ml',
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearch,
          ),
        ),
      );
      await _pumpDb(tester);

      // Open search picker, select Řecký jogurt, and tap selected card.
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Řecký jogurt'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('picker_selected_food_card')));
      await tester.pumpAndSettle();

      final pickerDialog = find.byKey(const Key('ingredient_nutrition_dialog'));
      expect(pickerDialog, findsOneWidget);
      expect(
        find.descendant(of: pickerDialog, matching: find.text('Řecký jogurt')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: pickerDialog,
          matching: find.text('Výživové hodnoty na 100 g'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('Energie')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('96 kcal')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('9 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('3,2 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('3,1 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('0,4 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pickerDialog, matching: find.text('0,12 g')),
        findsOneWidget,
      );

      // Closing dialog keeps the selected food ready to be added.
      await tester.tap(find.byTooltip('Zavřít'));
      await tester.pumpAndSettle();
      expect(pickerDialog, findsNothing);
      expect(find.byKey(const Key('picker_selected_food_card')), findsOneWidget);
      expect(find.byKey(const Key('picker_amount_panel')), findsOneWidget);

      // Add 250 g of Řecký jogurt to the recipe.
      await tester.enterText(
        find.descendant(
          of: find.byKey(const Key('picker_amount_panel')),
          matching: find.byType(TextField),
        ),
        '250',
      );
      await tester.pump();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('picker_amount_panel')),
          matching: find.text('Přidat'),
        ),
      );
      await tester.pumpAndSettle();

      // Added ingredient row shows scaled 250 g values (240 kcal), while tapping it
      // shows its per-100 g nutritional details (96 kcal, 9 g protein, 3,2 g sugars).
      expect(
        find.descendant(
          of: find.byKey(const Key('ingredient_detail_tap_0')),
          matching: find.text('240 kcal'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('ingredient_detail_tap_0')));
      await tester.pumpAndSettle();

      final addedDialog = find.byKey(const Key('ingredient_nutrition_dialog'));
      expect(addedDialog, findsOneWidget);
      expect(
        find.descendant(
          of: addedDialog,
          matching: find.text('Výživové hodnoty na 100 g'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addedDialog, matching: find.text('Energie')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addedDialog, matching: find.text('96 kcal')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addedDialog, matching: find.text('9 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addedDialog, matching: find.text('3,5 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addedDialog, matching: find.text('5 g')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: addedDialog, matching: find.text('3,2 g')),
        findsOneWidget,
      );

      await tester.tap(find.byTooltip('Zavřít'));
      await tester.pumpAndSettle();
      expect(addedDialog, findsNothing);

      // Float precision / .0 trailing zeros must always format cleanly without ',0'.
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);
      await tester.tap(find.text('Mandlové mléko'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('picker_amount_panel')),
          matching: find.text('Přidat'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('29 kcal'), findsOneWidget);
      expect(find.text('29,0 kcal'), findsNothing);
      expect(find.textContaining(',0 g'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('ingredient_detail_tap_1')),
          matching: find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText() == 'B 7 g',
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('ingredient_detail_tap_1')),
          matching: find.byWidgetPredicate(
            (w) => w is RichText && w.text.toPlainText() == 'S 7 g',
          ),
        ),
        findsOneWidget,
      );
    });
  });
}
