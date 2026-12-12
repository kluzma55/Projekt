import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/tables/food.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/services/search_service.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'helpers/test_database_scope.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  final databaseScope = TestDatabaseScope('search_and_diary_test_');

  setUp(databaseScope.setUp);

  tearDown(databaseScope.tearDown);

  // ---------------------------------------------------------------------------
  // SearchService – unit tests (generic engine)
  // ---------------------------------------------------------------------------

  group('SearchService – generický engine', () {
    test('vrátí všechny záznamy při prázdném dotazu', () async {
      // Insert test foods
      await FoodDatabase.instance.insertFood(Food(
        id: 1,
        name: 'Jablko',
        kcalPer100: 52,
        proteinG: 0.3,
        carbsG: 14,
        sugarsG: 10,
        fatG: 0.2,
        saturatedFatG: 0,
        fibersG: 2.4,
        saltG: 0,
      ));
      await FoodDatabase.instance.insertFood(Food(
        id: 2,
        name: 'Banán',
        kcalPer100: 89,
        proteinG: 1.1,
        carbsG: 23,
        sugarsG: 12,
        fatG: 0.3,
        saturatedFatG: 0,
        fibersG: 2.6,
        saltG: 0,
      ));

      final db = await FoodDatabase.instance.database;
      final source = SearchSource<String>(
        database: db,
        tableName: 'Food',
        searchColumns: ['name'],
        orderBy: 'name ASC',
        fromRow: (row) => row['name'] as String,
      );

      final service = SearchService();
      final results = await service.searchSingle('', source);

      expect(results.length, 2);
      expect(results, containsAll(['Jablko', 'Banán']));
    });

    test('filtruje záznamy podle LIKE dotazu', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 10,
        name: 'Ovesné vločky',
        kcalPer100: 370,
        proteinG: 13,
        carbsG: 60,
        sugarsG: 1,
        fatG: 7,
        saturatedFatG: 1.5,
        fibersG: 10,
        saltG: 0.01,
      ));
      await FoodDatabase.instance.insertFood(Food(
        id: 11,
        name: 'Ovesná kaše',
        kcalPer100: 68,
        proteinG: 2.4,
        carbsG: 12,
        sugarsG: 0.5,
        fatG: 1.2,
        saturatedFatG: 0.3,
        fibersG: 1.5,
        saltG: 0.1,
      ));
      await FoodDatabase.instance.insertFood(Food(
        id: 12,
        name: 'Rýže',
        kcalPer100: 130,
        proteinG: 2.7,
        carbsG: 28,
        sugarsG: 0.1,
        fatG: 0.3,
        saturatedFatG: 0.1,
        fibersG: 0.4,
        saltG: 0,
      ));

      final db = await FoodDatabase.instance.database;
      final source = SearchSource<String>(
        database: db,
        tableName: 'Food',
        searchColumns: ['name'],
        orderBy: 'name ASC',
        fromRow: (row) => row['name'] as String,
      );

      final service = SearchService();
      final results = await service.searchSingle('Oves', source);

      expect(results.length, 2);
      expect(results, containsAll(['Ovesné vločky', 'Ovesná kaše']));
      expect(results, isNot(contains('Rýže')));
    });

    test('prohledá více sloupců (name OR ean)', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 20,
        ean: '8590000000012',
        name: 'Mléko 1.5%',
        kcalPer100: 46,
        proteinG: 3.3,
        carbsG: 4.8,
        sugarsG: 4.8,
        fatG: 1.5,
        saturatedFatG: 1.0,
        fibersG: 0,
        saltG: 0.1,
      ));

      final db = await FoodDatabase.instance.database;
      final source = SearchSource<Map<String, dynamic>>(
        database: db,
        tableName: 'Food',
        searchColumns: ['name', 'ean'],
        orderBy: 'name ASC',
        fromRow: (row) => Map<String, dynamic>.from(row),
      );

      final service = SearchService();

      // Search by EAN
      final byEan = await service.searchSingle('859000000001', source);
      expect(byEan.length, 1);
      expect(byEan.first['name'], 'Mléko 1.5%');

      // Search by name
      final byName = await service.searchSingle('Mléko', source);
      expect(byName.length, 1);
    });

    test('limit omezuje počet vrácených výsledků', () async {
      for (int i = 1; i <= 5; i++) {
        await FoodDatabase.instance.insertFood(Food(
          id: 100 + i,
          name: 'Testovací potravina $i',
          kcalPer100: 100,
          proteinG: 5,
          carbsG: 15,
          sugarsG: 2,
          fatG: 3,
          saturatedFatG: 1,
          fibersG: 1,
          saltG: 0,
        ));
      }

      final db = await FoodDatabase.instance.database;
      final source = SearchSource<String>(
        database: db,
        tableName: 'Food',
        searchColumns: ['name'],
        orderBy: 'name ASC',
        limit: 3,
        fromRow: (row) => row['name'] as String,
      );

      final service = SearchService();
      final results = await service.searchSingle('Testovací', source);
      expect(results.length, 3);
    });

    test('agreguje výsledky z více zdrojů', () async {
      // Source 1: food.db
      await FoodDatabase.instance.insertFood(Food(
        id: 200,
        name: 'Katalogová tyčinka',
        kcalPer100: 450,
        proteinG: 20,
        carbsG: 40,
        sugarsG: 10,
        fatG: 18,
        saturatedFatG: 5,
        fibersG: 3,
        saltG: 0.2,
      ));

      // Source 2: app.db
      await UserDatabase.instance.insertCustomFood(CustomFood(
        name: 'Vlastní tyčinka',
        kcalPer100: 410,
        proteinG: 18,
        carbsG: 45,
        fatG: 16,
      ));

      final foodDb = await FoodDatabase.instance.database;
      final userDb = await UserDatabase.instance.database;

      final sources = [
        SearchSource<String>(
          database: foodDb,
          tableName: 'Food',
          searchColumns: ['name'],
          orderBy: 'name ASC',
          fromRow: (row) => row['name'] as String,
        ),
        SearchSource<String>(
          database: userDb,
          tableName: 'CustomFood',
          searchColumns: ['name'],
          orderBy: 'name ASC',
          fromRow: (row) => row['name'] as String,
        ),
      ];

      final service = SearchService();
      final results = await service.search('tyčinka', sources);

      expect(results.length, 2);
      expect(results, containsAll(['Katalogová tyčinka', 'Vlastní tyčinka']));
    });
  });

  // ---------------------------------------------------------------------------
  // FoodSearchService – integration tests
  // ---------------------------------------------------------------------------

  group('FoodSearchService – integrační testy', () {
    late FoodSearchService foodSearch;

    setUp(() {
      foodSearch = FoodSearchService();
    });

    test('searchByName najde potraviny v obou databázích', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 300,
        name: 'Jogurt bílý',
        kcalPer100: 61,
        proteinG: 5,
        carbsG: 7,
        sugarsG: 7,
        fatG: 1.5,
        saturatedFatG: 1,
        fibersG: 0,
        saltG: 0.1,
      ));
      await UserDatabase.instance.insertCustomFood(CustomFood(
        name: 'Jogurt domácí',
        kcalPer100: 55,
        proteinG: 4,
        carbsG: 6,
        fatG: 1,
      ));

      final results = await foodSearch.searchByName('Jogurt');
      expect(results.length, 2);

      final sources = results.map((r) => r.source).toSet();
      expect(sources, containsAll([FoodSource.catalog, FoodSource.custom]));
    });

    test('searchByName vrátí prázdný seznam, pokud nic neodpovídá', () async {
      final results = await foodSearch.searchByName('XYZ_neexistuje_12345');
      expect(results, isEmpty);
    });

    test('searchCatalogFoods prohledá pouze food.db', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 400,
        name: 'Sýr eidam 30%',
        kcalPer100: 290,
        proteinG: 25,
        carbsG: 0.5,
        sugarsG: 0.5,
        fatG: 20,
        saturatedFatG: 13,
        fibersG: 0,
        saltG: 1.5,
      ));
      await UserDatabase.instance.insertCustomFood(CustomFood(
        name: 'Sýr domácí',
        kcalPer100: 320,
        proteinG: 22,
        carbsG: 1,
        fatG: 24,
      ));

      final results = await foodSearch.searchCatalogFoods('Sýr');
      expect(results.length, 1);
      expect(results.first.source, FoodSource.catalog);
      expect(results.first.name, 'Sýr eidam 30%');
    });

    test('searchCustomFoods prohledá pouze app.db', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 500,
        name: 'Brambory',
        kcalPer100: 77,
        proteinG: 2,
        carbsG: 17,
        sugarsG: 0.8,
        fatG: 0.1,
        saturatedFatG: 0,
        fibersG: 2.2,
        saltG: 0,
      ));
      await UserDatabase.instance.insertCustomFood(CustomFood(
        name: 'Brambory pečené',
        kcalPer100: 93,
        proteinG: 2.5,
        carbsG: 21,
        fatG: 0.2,
      ));

      final results = await foodSearch.searchCustomFoods('Brambory');
      expect(results.length, 1);
      expect(results.first.source, FoodSource.custom);
      expect(results.first.name, 'Brambory pečené');
    });

    test('FoodSearchResult.nutritionFor přepočítá hodnoty správně', () {
      const food = FoodSearchResult(
        id: 1,
        name: 'Testovací potravina',
        source: FoodSource.catalog,
        kcalPer100: 200,
        proteinPer100: 10,
        carbsPer100: 30,
        fatPer100: 5,
      );

      final nutrition = food.nutritionFor(150);

      expect(nutrition['kcal'], closeTo(300.0, 0.001));
      expect(nutrition['protein_g'], closeTo(15.0, 0.001));
      expect(nutrition['carbs_g'], closeTo(45.0, 0.001));
      expect(nutrition['fat_g'], closeTo(7.5, 0.001));
    });

    test('searchByEan najde potravinu v food.db dle EAN', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 600,
        ean: '8590000000099',
        name: 'Proteinová tyčinka',
        kcalPer100: 380,
        proteinG: 30,
        carbsG: 35,
        sugarsG: 8,
        fatG: 10,
        saturatedFatG: 3,
        fibersG: 5,
        saltG: 0.3,
      ));

      final results = await foodSearch.searchByEan('8590000000099');
      expect(results.length, 1);
      expect(results.first.name, 'Proteinová tyčinka');
      expect(results.first.source, FoodSource.catalog);
    });

    test('searchByEan vrátí prázdný seznam pro prázdný EAN', () async {
      final results = await foodSearch.searchByEan('');
      expect(results, isEmpty);
    });

    test('neaktivní (soft-deleted) potraviny se nezobrazí ve vyhledávání',
        () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 601,
        ean: '8590000000101',
        name: 'Neaktivní mléko',
        kcalPer100: 50,
        proteinG: 3,
        carbsG: 5,
        sugarsG: 5,
        fatG: 1.5,
        saturatedFatG: 1,
        fibersG: 0,
        saltG: 0.1,
        isUsed: true,
        isActive: false,
      ));

      expect(await foodSearch.searchByName('Neaktivní'), isEmpty);
      expect(await foodSearch.searchCatalogFoods('Neaktivní'), isEmpty);
      expect(await foodSearch.searchByEan('8590000000101'), isEmpty);
    });

    test('searchByName respektuje celkový limit napříč CustomFood a Food',
        () async {
      for (int i = 1; i <= 30; i++) {
        await UserDatabase.instance.insertCustomFood(CustomFood(
          name: 'Limit položka custom $i',
          kcalPer100: 100,
          proteinG: 5,
          carbsG: 10,
          fatG: 3,
        ));
      }
      for (int i = 1; i <= 35; i++) {
        await FoodDatabase.instance.insertFood(Food(
          id: 800 + i,
          name: 'Limit položka catalog $i',
          kcalPer100: 120,
          proteinG: 6,
          carbsG: 12,
          sugarsG: 2,
          fatG: 4,
          saturatedFatG: 1,
          fibersG: 1,
          saltG: 0.1,
        ));
      }

      final combined =
          await foodSearch.searchByName('Limit položka', limit: 50);
      expect(combined.length, 50);
      expect(
        combined.where((r) => r.source == FoodSource.custom).length,
        30,
      );
      expect(
        combined.where((r) => r.source == FoodSource.catalog).length,
        20,
      );

      final customOnlyCapped =
          await foodSearch.searchByName('Limit položka', limit: 10);
      expect(customOnlyCapped.length, 10);
      expect(
        customOnlyCapped.every((r) => r.source == FoodSource.custom),
        isTrue,
      );

      expect(await foodSearch.searchByName('Limit položka', limit: 0), isEmpty);
    });

    test('searchByEan hledá pouze přesnou shodu a nevyvolá kolize podřetězců',
        () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 901,
        ean: '8590000000012',
        name: 'Přesný EAN katalog',
        kcalPer100: 100,
        proteinG: 5,
        carbsG: 10,
        sugarsG: 1,
        fatG: 2,
        saturatedFatG: 0.5,
        fibersG: 1,
        saltG: 0.1,
      ));
      await FoodDatabase.instance.insertFood(Food(
        id: 902,
        ean: '85900000000129',
        name: 'Delší EAN katalog',
        kcalPer100: 110,
        proteinG: 5,
        carbsG: 10,
        sugarsG: 1,
        fatG: 2,
        saturatedFatG: 0.5,
        fibersG: 1,
        saltG: 0.1,
      ));
      await UserDatabase.instance.insertCustomFood(CustomFood(
        ean: '1234567890123',
        name: 'Přesný EAN vlastní',
        kcalPer100: 200,
        proteinG: 8,
        carbsG: 20,
        fatG: 6,
      ));

      // Substring prefixes/suffixes must not match
      expect(await foodSearch.searchByEan('859000000001'), isEmpty);
      expect(await foodSearch.searchByEan('000000012'), isEmpty);
      expect(await foodSearch.searchByEan('123456'), isEmpty);

      // Exact catalog EAN match returns only the exact record
      final exactCatalog = await foodSearch.searchByEan('8590000000012');
      expect(exactCatalog.length, 1);
      expect(exactCatalog.first.name, 'Přesný EAN katalog');

      // Exact custom EAN match works
      final exactCustom = await foodSearch.searchByEan('1234567890123');
      expect(exactCustom.length, 1);
      expect(exactCustom.first.name, 'Přesný EAN vlastní');

      // Search bars (searchByName & searchIngredients) also match typed EANs
      final typedNameOrEan = await foodSearch.searchByName('1234567890123');
      expect(typedNameOrEan.length, 1);
      expect(typedNameOrEan.first.name, 'Přesný EAN vlastní');

      final ingredientByEan =
          await foodSearch.searchIngredients('85900000000129');
      expect(ingredientByEan.length, 1);
      expect(ingredientByEan.first.name, 'Delší EAN katalog');
    });

    test('použije injektované FoodDatabase a UserDatabase místo singletonů',
        () async {
      final tempDir = await Directory.systemTemp.createTemp('calc_di_test_');
      final rawFoodDb = await databaseFactory.openDatabase(
        p.join(tempDir.path, 'injected_food.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE Food (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                ean TEXT NOT NULL DEFAULT '',
                name TEXT NOT NULL,
                unit TEXT NOT NULL DEFAULT 'g',
                kcal_per_100 REAL NOT NULL,
                protein_g REAL NOT NULL,
                carbs_g REAL NOT NULL,
                sugars_g REAL NOT NULL,
                fat_g REAL NOT NULL,
                saturated_fat_g REAL NOT NULL,
                fibers_g REAL NOT NULL,
                salt_g REAL NOT NULL,
                is_used INTEGER NOT NULL DEFAULT 0,
                is_active INTEGER NOT NULL DEFAULT 1
              )
            ''');
          },
        ),
      );
      final rawUserDb = await databaseFactory.openDatabase(
        p.join(tempDir.path, 'injected_user.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE CustomFood (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                ean TEXT NOT NULL DEFAULT '',
                name TEXT NOT NULL,
                unit TEXT NOT NULL DEFAULT 'g',
                kcal_per_100 REAL NOT NULL,
                protein_g REAL NOT NULL,
                carbs_g REAL NOT NULL,
                sugars_g REAL NOT NULL DEFAULT 0,
                fat_g REAL NOT NULL,
                saturated_fat_g REAL NOT NULL DEFAULT 0,
                fibers_g REAL NOT NULL DEFAULT 0,
                salt_g REAL NOT NULL DEFAULT 0
              )
            ''');
          },
        ),
      );
      addTearDown(() async {
        await rawFoodDb.close();
        await rawUserDb.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      await rawFoodDb.insert('Food', {
        'id': 1,
        'ean': '7770001112223',
        'name': 'Injektovaný katalog',
        'unit': 'g',
        'kcal_per_100': 150.0,
        'protein_g': 10.0,
        'carbs_g': 15.0,
        'sugars_g': 2.0,
        'fat_g': 5.0,
        'saturated_fat_g': 1.0,
        'fibers_g': 1.0,
        'salt_g': 0.2,
        'is_used': 0,
        'is_active': 1,
      });
      await rawUserDb.insert('CustomFood', {
        'id': 1,
        'ean': '7770001112224',
        'name': 'Injektovaný vlastní',
        'unit': 'g',
        'kcal_per_100': 210.0,
        'protein_g': 12.0,
        'carbs_g': 20.0,
        'fat_g': 8.0,
      });

      final injectedSearch = FoodSearchService(
        foodDatabase: _InjectedFoodDatabase(rawDb: rawFoodDb),
        userDatabase: _InjectedUserDatabase(rawDb: rawUserDb),
      );

      // Singleton DBs remain empty, while injected DBs serve all queries.
      expect(await foodSearch.searchByName('Injektovaný'), isEmpty);

      final combined = await injectedSearch.searchByName('Injektovaný');
      expect(combined.length, 2);
      expect(combined.first.source, FoodSource.custom);
      expect(combined.last.source, FoodSource.catalog);

      final catalogOnly = await injectedSearch.searchCatalogFoods('Injektovaný');
      expect(catalogOnly.length, 1);
      expect(catalogOnly.first.name, 'Injektovaný katalog');

      final customOnly = await injectedSearch.searchCustomFoods('Injektovaný');
      expect(customOnly.length, 1);
      expect(customOnly.first.name, 'Injektovaný vlastní');

      final byCatalogEan = await injectedSearch.searchByEan('7770001112223');
      expect(byCatalogEan.length, 1);
      expect(byCatalogEan.first.name, 'Injektovaný katalog');

      final byCustomEan = await injectedSearch.searchByEan('7770001112224');
      expect(byCustomEan.length, 1);
      expect(byCustomEan.first.name, 'Injektovaný vlastní');
    });
  });

  // ---------------------------------------------------------------------------
  // DiaryEntryService – unit tests for validation and saving
  // ---------------------------------------------------------------------------

  group('DiaryEntryService – validace', () {
    late DiaryEntryService service;
    const testFood = FoodSearchResult(
      id: 1,
      name: 'Testovací potravina',
      source: FoodSource.catalog,
      kcalPer100: 200,
      proteinPer100: 10,
      carbsPer100: 30,
      fatPer100: 5,
    );

    setUp(() {
      service = DiaryEntryService();
    });

    test('validace projde při správných vstupech', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: '150',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(result.isValid, isTrue);
      expect(result.entry, isNotNull);
    });

    test('vrátí chybu při nevybrané potravině', () {
      final result = service.validate(
        selectedFood: null,
        amountText: '150',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(result.errors, contains(DiaryEntryError.noFoodSelected));
    });

    test('vrátí chybu při nulovém množství', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: '0',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(result.errors, contains(DiaryEntryError.invalidAmount));
    });

    test('vrátí chybu při záporném množství', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: '-50',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(result.errors, contains(DiaryEntryError.invalidAmount));
    });

    test('vrátí chybu při množství menším než 1', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: '0',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(result.errors, contains(DiaryEntryError.invalidAmount));

      final minResult = service.validate(
        selectedFood: testFood,
        amountText: '1',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(minResult.isValid, isTrue);
    });

    test('vrátí chybu při neplatném formátu množství', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: 'abc',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(result.errors, contains(DiaryEntryError.invalidAmountFormat));
    });

    test('odmítne desetinné číslo jako neplatný formát', () {
      final dotResult = service.validate(
        selectedFood: testFood,
        amountText: '150.5',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(dotResult.errors, contains(DiaryEntryError.invalidAmountFormat));

      final commaResult = service.validate(
        selectedFood: testFood,
        amountText: '150,5',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );
      expect(commaResult.errors, contains(DiaryEntryError.invalidAmountFormat));
    });

    test('vrátí chybu při neplatném datu a odmítne neexistující kalendářní dny', () {
      for (final invalidDate in const [
        '27-11-2026', // invalid format
        '2026-02-31', // February 31 does not exist (DateTime overflow trap)
        '2026-02-29', // non-leap year
        '2026-04-31', // April has 30 days
        '2026-13-01', // month > 12
        '2026-00-10', // month 0
        '2026-01-00', // day 0
      ]) {
        final result = service.validate(
          selectedFood: testFood,
          amountText: '100',
          mealType: DiaryEntry.breakfast,
          date: invalidDate,
        );
        expect(
          result.errors,
          contains(DiaryEntryError.invalidDate),
          reason: 'Expected invalidDate for $invalidDate',
        );
      }

      final leapYearResult = service.validate(
        selectedFood: testFood,
        amountText: '100',
        mealType: DiaryEntry.breakfast,
        date: '2024-02-29',
      );
      expect(leapYearResult.isValid, isTrue);
    });

    test('vrátí chybu při neplatném typu jídla', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: '100',
        mealType: 'Neplatný typ',
        date: '2026-11-27',
      );
      expect(result.errors, contains(DiaryEntryError.invalidMealType));
    });

    test('přepočítá nutriční hodnoty správně', () {
      final result = service.validate(
        selectedFood: testFood,
        amountText: '200',
        mealType: DiaryEntry.lunch,
        date: '2026-11-27',
      );
      expect(result.isValid, isTrue);
      expect(result.entry?.kcal, closeTo(400.0, 0.001)); // 200 * 2
      expect(result.entry?.proteinG, closeTo(20.0, 0.001));
      expect(result.entry?.carbsG, closeTo(60.0, 0.001));
      expect(result.entry?.fatG, closeTo(10.0, 0.001));
    });

    test('recalculate vrátí správné hodnoty', () {
      final nutrition = service.recalculate(
        selectedFood: testFood,
        amount: 100,
      );
      expect(nutrition, isNotNull);
      expect(nutrition!['kcal'], closeTo(200.0, 0.001));
    });

    test('recalculate vrátí null při nulovém množství', () {
      final nutrition = service.recalculate(
        selectedFood: testFood,
        amount: 0,
      );
      expect(nutrition, isNull);
    });
  });

  group('DiaryEntryService – uložení do DB', () {
    late DiaryEntryService service;

    setUp(() {
      service = DiaryEntryService();
    });

    test('saveEntry uloží katalogovou potravinu a označí ji jako is_used', () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 700,
        name: 'Kuřecí prsa',
        kcalPer100: 165,
        proteinG: 31,
        carbsG: 0,
        sugarsG: 0,
        fatG: 3.6,
        saturatedFatG: 1,
        fibersG: 0,
        saltG: 0.07,
      ));

      const food = FoodSearchResult(
        id: 700,
        name: 'Kuřecí prsa',
        source: FoodSource.catalog,
        kcalPer100: 165,
        proteinPer100: 31,
        carbsPer100: 0,
        sugarsPer100: 0.5,
        fatPer100: 3.6,
        saturatedFatPer100: 1.0,
        fibersPer100: 0.2,
        saltPer100: 0.07,
      );

      final result = await service.saveEntry(
        selectedFood: food,
        amountText: '200',
        mealType: DiaryEntry.lunch,
        date: '2026-11-27',
      );

      expect(result.isValid, isTrue);
      expect(result.entry?.id, isNotNull);
      expect(result.entry?.foodId, 700);
      expect(result.entry?.customFoodId, isNull);
      expect(result.entry?.kcal, closeTo(330.0, 0.001));
      expect(result.entry?.sugarsG, closeTo(1.0, 0.001));
      expect(result.entry?.saturatedFatG, closeTo(2.0, 0.001));
      expect(result.entry?.fibersG, closeTo(0.4, 0.001));
      expect(result.entry?.saltG, closeTo(0.14, 0.001));

      // Verify that is_used was set
      final food700 = await FoodDatabase.instance.getFoodById(700);
      expect(food700?.isUsed, isTrue);

      // Verify that the entry is in the diary
      final entries =
          await UserDatabase.instance.getDiaryEntriesByDate('2026-11-27');
      expect(entries.length, 1);
      expect(entries.first.foodName, 'Kuřecí prsa');
      expect(entries.first.sugarsG, closeTo(1.0, 0.001));
      expect(entries.first.saturatedFatG, closeTo(2.0, 0.001));
      expect(entries.first.fibersG, closeTo(0.4, 0.001));
      expect(entries.first.saltG, closeTo(0.14, 0.001));
    });

    test('saveEntry uloží vlastní potravinu (custom_food_id, food_id=0)', () async {
      await UserDatabase.instance.insertCustomFood(CustomFood(
        name: 'Domácí granola',
        kcalPer100: 450,
        proteinG: 12,
        carbsG: 55,
        fatG: 20,
      ));
      final customFoods =
          await UserDatabase.instance.searchCustomFoodsByName('granola');
      final customId = customFoods.first.id!;

      final food = FoodSearchResult(
        id: customId,
        name: 'Domácí granola',
        source: FoodSource.custom,
        kcalPer100: 450,
        proteinPer100: 12,
        carbsPer100: 55,
        fatPer100: 20,
      );

      final result = await service.saveEntry(
        selectedFood: food,
        amountText: '50',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );

      expect(result.isValid, isTrue);
      expect(result.entry?.foodId, 0);
      expect(result.entry?.customFoodId, customId);
      expect(result.entry?.kcal, closeTo(225.0, 0.001));
    });

    test('saveEntry selže při neplatných vstupech a nic neuloží', () async {
      final result = await service.saveEntry(
        selectedFood: null,
        amountText: '-10',
        mealType: DiaryEntry.breakfast,
        date: '2026-11-27',
      );

      expect(result.isValid, isFalse);
      expect(result.errors, isNotEmpty);

      final entries =
          await UserDatabase.instance.getDiaryEntriesByDate('2026-11-27');
      expect(entries, isEmpty);
    });

    test('saveEntry odmítne uložit neaktivní (soft-deleted) potravinu',
        () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 701,
        name: 'Smazané jídlo',
        kcalPer100: 100,
        proteinG: 5,
        carbsG: 10,
        sugarsG: 2,
        fatG: 3,
        saturatedFatG: 1,
        fibersG: 1,
        saltG: 0.1,
        isUsed: true,
        isActive: false,
      ));

      const staleSearchResult = FoodSearchResult(
        id: 701,
        name: 'Smazané jídlo',
        source: FoodSource.catalog,
        kcalPer100: 100,
        proteinPer100: 5,
        carbsPer100: 10,
        fatPer100: 3,
      );

      final result = await service.saveEntry(
        selectedFood: staleSearchResult,
        amountText: '100',
        mealType: DiaryEntry.lunch,
        date: '2026-11-27',
      );

      expect(result.isValid, isFalse);
      expect(result.errors, contains(DiaryEntryError.foodInactive));
      expect(
        await UserDatabase.instance.getDiaryEntriesByDate('2026-11-27'),
        isEmpty,
      );
    });

    test('saveEntry používá injektovanou FoodDatabase pro markFoodAsUsed místo singletonu',
        () async {
      await FoodDatabase.instance.insertFood(Food(
        id: 950,
        name: 'Globální jablko',
        kcalPer100: 52,
        proteinG: 0.3,
        carbsG: 14,
        sugarsG: 10,
        fatG: 0.2,
        saturatedFatG: 0,
        fibersG: 2.4,
        saltG: 0,
        isUsed: false,
      ));

      final injectedFoodDb = _InjectedFoodDatabase(
        foodsById: {
          950: Food(
            id: 950,
            name: 'Injektované jablko',
            kcalPer100: 52,
            proteinG: 0.3,
            carbsG: 14,
            sugarsG: 10,
            fatG: 0.2,
            saturatedFatG: 0,
            fibersG: 2.4,
            saltG: 0,
            isActive: true,
          ),
        },
      );

      final injectedService = DiaryEntryService(
        userDatabase: UserDatabase.instance,
        foodDatabase: injectedFoodDb,
      );

      final result = await injectedService.saveEntry(
        selectedFood: const FoodSearchResult(
          id: 950,
          name: 'Injektované jablko',
          source: FoodSource.catalog,
          kcalPer100: 52,
          proteinPer100: 0.3,
          carbsPer100: 14,
          fatPer100: 0.2,
        ),
        amountText: '100',
        mealType: DiaryEntry.morningSnack,
        date: '2026-11-28',
      );

      expect(result.isValid, isTrue);
      expect(injectedFoodDb.markedUsedIds, [950]);
      // Global FoodDatabase.instance must remain untouched.
      expect((await FoodDatabase.instance.getFoodById(950))?.isUsed, isFalse);

      // Direct insertDiaryEntry with explicit foodDatabase uses injected DB too.
      final secondInjectedDb = _InjectedFoodDatabase();
      await UserDatabase.instance.insertDiaryEntry(
        DiaryEntry(
          foodId: 950,
          foodName: 'Přímý zápis',
          amount: 50,
          kcal: 26,
          proteinG: 0.15,
          carbsG: 7,
          fatG: 0.1,
          date: '2026-11-28',
        ),
        foodDatabase: secondInjectedDb,
      );
      expect(secondInjectedDb.markedUsedIds, [950]);
      expect((await FoodDatabase.instance.getFoodById(950))?.isUsed, isFalse);
    });

    test(
      'vyhledávání ignoruje diakritiku, interpunkci a velikost písmen a řadí shody od začátku slova jako první',
      () async {
        final foodSearch = FoodSearchService();
        await FoodDatabase.instance.insertFood(Food(
          id: 960,
          name: 'Polotučné mléko',
          kcalPer100: 47,
          proteinG: 3.3,
          carbsG: 4.8,
          sugarsG: 4.8,
          fatG: 1.5,
          saturatedFatG: 1.0,
          fibersG: 0,
          saltG: 0.1,
        ));
        await FoodDatabase.instance.insertFood(Food(
          id: 961,
          name: 'Mléko 1.5%',
          kcalPer100: 46,
          proteinG: 3.3,
          carbsG: 4.8,
          sugarsG: 4.8,
          fatG: 1.5,
          saturatedFatG: 1.0,
          fibersG: 0,
          saltG: 0.1,
        ));
        await FoodDatabase.instance.insertFood(Food(
          id: 962,
          name: 'Řetkvička červená',
          kcalPer100: 16,
          proteinG: 0.7,
          carbsG: 3.4,
          sugarsG: 1.9,
          fatG: 0.1,
          saturatedFatG: 0,
          fibersG: 1.6,
          saltG: 0.05,
        ));
        await UserDatabase.instance.insertCustomFood(
          CustomFood(
            name: 'Káva s mlékem',
            kcalPer100: 30,
            proteinG: 1.5,
            carbsG: 2.5,
            fatG: 1.0,
          ),
        );

        // Diacritics + case + punctuation insensitivity
        final mleko = await foodSearch.searchByName('Mleko');
        expect(mleko.map((r) => r.name), contains('Mléko 1.5%'));

        final commaPercent = await foodSearch.searchByName('1,5%');
        expect(commaPercent.map((r) => r.name), contains('Mléko 1.5%'));

        final retkvicka = await foodSearch.searchByName('RETKVICKA!');
        expect(retkvicka.map((r) => r.name), ['Řetkvička červená']);

        // Prefix-first ordering for "ml": Mléko 1.5% comes before word/mid matches
        final mlResults = await foodSearch.searchByName('ml');
        expect(mlResults.first.name, 'Mléko 1.5%');
        expect(
          mlResults.map((r) => r.name).toList(),
          ['Mléko 1.5%', 'Káva s mlékem', 'Polotučné mléko'],
        );
      },
    );
  });
}

class _InjectedFoodDatabase implements FoodDatabase {
  final Database? rawDb;
  final Map<int, Food> foodsById;
  final List<int> markedUsedIds = [];

  _InjectedFoodDatabase({
    this.rawDb,
    this.foodsById = const {},
  });

  @override
  Future<Database> get database async => rawDb!;

  @override
  Future<Food?> getFoodById(int id) async => foodsById[id];

  @override
  Future<int> markFoodAsUsed(int foodId, {bool isUsed = true}) async {
    if (isUsed) markedUsedIds.add(foodId);
    return 1;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _InjectedUserDatabase implements UserDatabase {
  final Database rawDb;

  _InjectedUserDatabase({required this.rawDb});

  @override
  Future<Database> get database async => rawDb;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
