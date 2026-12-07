import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/custom_meal.dart';
import 'package:calculate/screens/custom_meal_screen.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/diary_action_flows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
            .where((item) => item.name.toLowerCase().contains(trimmed))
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
  await UserDatabase.instance.close();
  final dbPath = await getDatabasesPath();
  await deleteDatabase('$dbPath/app.db');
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
  await tester.pump(const Duration(milliseconds: 300));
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
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('CustomMeal CRUD v UserDatabase', () {
    setUp(_resetDatabase);
    tearDown(() => UserDatabase.instance.close());

    test('vloží recept s více surovinami, upraví ho a kaskádově smaže',
        () async {
      final db = UserDatabase.instance;

      // Vytvoření vlastní potraviny, aby prošel FOREIGN KEY na CustomFood(id)
      final customRiceId = await db.insertCustomFood(
        CustomFood(
          name: 'Rýže basmati',
          kcalPer100: 350,
          proteinG: 8,
          carbsG: 77,
          fatG: 1,
        ),
      );

      // 1. Vložení receptu (kombinace katalogové a vlastní suroviny)
      final mealId = await db.insertCustomMeal(
        CustomMeal(name: 'Kuřecí rizoto', totalPortions: 1),
        [
          CustomMealIngredient(
            mealId: 0,
            foodId: 10,
            foodName: 'Kuřecí prsa',
            amountGrams: 200,
            kcal: 220,
            proteinG: 46,
            carbsG: 0,
            fatG: 2.4,
          ),
          CustomMealIngredient(
            mealId: 0,
            customFoodId: customRiceId,
            foodName: 'Rýže basmati',
            amountGrams: 100,
            kcal: 350,
            proteinG: 8,
            carbsG: 77,
            fatG: 1,
          ),
        ],
      );

      final meals = await db.getAllCustomMeals();
      expect(meals.length, 1);
      expect(meals.first.id, mealId);
      expect(meals.first.name, 'Kuřecí rizoto');
      expect(meals.first.totalPortions, 1);

      final ingredients = await db.getMealIngredients(mealId);
      expect(ingredients.length, 2);
      expect(ingredients[0].foodId, 10);
      expect(ingredients[1].customFoodId, customRiceId);

      // 2. Úprava receptu (nový název i nové složení surovin)
      await db.updateCustomMeal(
        CustomMeal(
          id: mealId,
          name: 'Kuřecí rizoto se zeleninou',
          totalPortions: 1,
        ),
        [
          CustomMealIngredient(
            mealId: mealId,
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
      final updatedIngredients = await db.getMealIngredients(mealId);
      expect(updatedIngredients.length, 1);
      expect(updatedIngredients.single.amountGrams, 250);

      // 3. Smazání receptu včetně surovin
      await db.deleteCustomMeal(mealId);
      expect(await db.getAllCustomMeals(), isEmpty);
      expect(await db.getMealIngredients(mealId), isEmpty);
    });
  });

  group('CustomMealScreen widget testy', () {
    testWidgets('validuje prázdný název i recept bez surovin', (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() => tester.runAsync(() => UserDatabase.instance.close()));

      final fakeSearchService = _FakeFoodSearchService(const []);

      await tester.pumpWidget(
        MaterialApp(
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      // Pokus o uložení bez názvu
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();
      expect(find.text('Vyplňte název receptu'), findsOneWidget);

      // Vyplnění názvu, ale bez jediné suroviny
      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Prázdný recept',
      );
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await tester.pump();

      expect(
        find.text('Přidejte do receptu alespoň jednu potravinu.'),
        findsOneWidget,
      );
      final meals =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomMeals());
      expect(meals, isEmpty);
    });

    testWidgets(
        'přidá více surovin, spočítá celkové hodnoty a uloží recept do DB',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() => tester.runAsync(() => UserDatabase.instance.close()));

      final customRiceId = await tester.runAsync(
        () => UserDatabase.instance.insertCustomFood(
          CustomFood(
            name: 'Rýže basmati',
            kcalPer100: 350,
            proteinG: 8,
            carbsG: 77,
            fatG: 1,
          ),
        ),
      );

      final fakeSearchService = _FakeFoodSearchService([
        const FoodSearchResult(
          id: 1,
          name: 'Kuřecí prsa',
          source: FoodSource.catalog,
          kcalPer100: 110,
          proteinPer100: 23,
          carbsPer100: 0,
          fatPer100: 1.2,
        ),
        FoodSearchResult(
          id: customRiceId!,
          name: 'Rýže basmati',
          source: FoodSource.custom,
          kcalPer100: 350,
          proteinPer100: 8,
          carbsPer100: 77,
          fatPer100: 1,
        ),
      ]);

      await tester.pumpWidget(
        MaterialApp(
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      // Název receptu
      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Kuře s rýží',
      );

      // 1. surovina: Kuřecí prsa (200 g -> 220 kcal)
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);

      await tester.tap(find.text('Kuřecí prsa'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, '200');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Přidat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 2. surovina: Rýže basmati (100 g -> 350 kcal)
      await tester.tap(find.byKey(const Key('custom_meal_add_ingredient_button')));
      await _pumpDb(tester);

      await tester.tap(find.text('Rýže basmati'));
      await tester.pump();
      await tester.enterText(find.byType(TextField).last, '100');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Přidat'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Ověření průběžného součtu hmotnosti a kalorií (300 g, 570 kcal)
      expect(find.text('Celkem za recept (300 g)'), findsOneWidget);
      expect(find.text('570 kcal'), findsOneWidget);

      // Uložení receptu
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await _pumpDb(tester);

      // Ověření v databázi i v UI
      final savedMeals =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomMeals());
      expect(savedMeals!.length, 1);
      expect(savedMeals.first.name, 'Kuře s rýží');

      final savedIngredients = await tester.runAsync(
        () => UserDatabase.instance.getMealIngredients(savedMeals.first.id!),
      );
      expect(savedIngredients!.length, 2);
      expect(savedIngredients[0].foodId, 1);
      expect(savedIngredients[1].customFoodId, customRiceId);

      await tester.scrollUntilVisible(
        find.text('Kuře s rýží'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Kuře s rýží'), findsOneWidget);
    });

    testWidgets('umožní upravit a smazat existující recept', (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() => tester.runAsync(() => UserDatabase.instance.close()));

      final mealId = await tester.runAsync(
        () => UserDatabase.instance.insertCustomMeal(
          CustomMeal(name: 'Ovesná kaše', totalPortions: 1),
          [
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
          ],
        ),
      );

      final fakeSearchService = _FakeFoodSearchService(const []);

      await tester.pumpWidget(
        MaterialApp(
          home: CustomMealScreen(
            userDatabase: UserDatabase.instance,
            foodSearchService: fakeSearchService,
          ),
        ),
      );
      await _pumpDb(tester);

      // Odscrollování k sekci "Moje vlastní recepty"
      await tester.scrollUntilVisible(
        find.text('Ovesná kaše'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ovesná kaše'), findsOneWidget);

      // Zahájení úpravy receptu
      await tester.tap(find.byKey(Key('edit_custom_meal_$mealId')));
      await tester.pump();

      await tester.enterText(
        find.byKey(const Key('custom_meal_name_field')),
        'Ovesná kaše s proteinem',
      );
      await tester.tap(find.byKey(const Key('custom_meal_save_button')));
      await _pumpDb(tester);

      await tester.scrollUntilVisible(
        find.text('Ovesná kaše s proteinem'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ovesná kaše s proteinem'), findsOneWidget);

      // Smazání receptu
      await tester.tap(find.byKey(Key('delete_custom_meal_$mealId')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.widgetWithText(TextButton, 'Smazat'));
      await _pumpDb(tester);

      expect(find.text('Ovesná kaše s proteinem'), findsNothing);
      final remaining =
          await tester.runAsync(() => UserDatabase.instance.getAllCustomMeals());
      expect(remaining, isEmpty);
    });
  });

  group('CustomItemsScreen přepínání produkt / recept', () {
    testWidgets(
        'otevře se přes DiaryActionFlows.addCustomFood a přepne na Vlastní recept',
        (tester) async {
      _configurePhoneViewport(tester);
      await tester.runAsync(_resetDatabase);
      addTearDown(() => tester.runAsync(() => UserDatabase.instance.close()));

      final fakeSearchService = _FakeFoodSearchService(const []);

      await tester.pumpWidget(
        MaterialApp(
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

      // Kliknutí na tlačítko "Vlastní"
      await tester.tap(find.text('Vlastní'));
      await tester.pump();
      await _pumpDb(tester);

      // Výchozí záložka je "Vlastní produkt"
      expect(find.byKey(const Key('custom_items_tab_switcher')), findsOneWidget);
      expect(find.byKey(const Key('custom_food_name_field')), findsOneWidget);
      expect(find.byKey(const Key('custom_meal_name_field')), findsNothing);

      // Přepnutí na "Vlastní recept"
      await tester.tap(find.text('Vlastní recept'));
      await _pumpDb(tester);

      expect(find.byKey(const Key('custom_meal_name_field')), findsOneWidget);
      expect(find.byKey(const Key('custom_food_name_field')), findsNothing);
    });
  });
}