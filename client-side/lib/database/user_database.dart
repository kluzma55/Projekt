import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/tables/custom_food.dart';
import '../models/tables/custom_meal.dart';
import '../models/tables/diary_entry.dart';
import '../models/tables/user_profile.dart';
import '../models/tables/activity.dart';
import '../models/tables/activity_log.dart';
import '../models/in_memory/daily_summary_snapshot.dart';
import 'food_database.dart';
import '../models/tables/body_measurement.dart';
import '../models/in_memory/macro_statistics.dart' show MacroGrams;
import '../models/in_memory/hydration_statistics.dart' show HydrationAmounts;
import '../models/in_memory/activity_statistics.dart' show ActivityDayTotals;
import '../models/tables/water_log.dart';

class UserDatabase {
  static final UserDatabase instance = UserDatabase._init();
  Database? _database;
  Future<Database>? _opening;
  final bool _inMemory;

  UserDatabase._init() : _inMemory = false;

  /// Opens a separate, temporary database for previews and tests.
  UserDatabase.inMemory() : _inMemory = true;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null) return existing;
    final opening = _opening ??= _initDB('app.db');
    try {
      return _database = await opening;
    } finally {
      if (identical(_opening, opening)) _opening = null;
    }
  }

  Future<Database> _initDB(String fileName) async {
    final path = _inMemory
        ? inMemoryDatabasePath
        : join(await getDatabasesPath(), fileName);

    return await openDatabase(
      path,
      singleInstance: !_inMemory,
      version: 8,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final cols = await db.rawQuery('PRAGMA table_info(DiaryEntry)');
      final hasUnit = cols.any((c) => c['name'] == 'unit');
      if (hasUnit) {
        await db.transaction((txn) async {
          await txn.execute('''
            CREATE TABLE DiaryEntry_new (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              food_id INTEGER NOT NULL,
              custom_food_id INTEGER,
              meal_id INTEGER,
              food_name TEXT NOT NULL,
              amount REAL NOT NULL,
              kcal REAL NOT NULL,
              protein_g REAL NOT NULL,
              carbs_g REAL NOT NULL,
              fat_g REAL NOT NULL,
              is_fluid_intake INTEGER NOT NULL DEFAULT 0,
              meal_type TEXT NOT NULL,
              date TEXT NOT NULL
            )
          ''');
          await txn.execute('''
            INSERT INTO DiaryEntry_new (
              id, food_id, custom_food_id, meal_id, food_name, amount,
              kcal, protein_g, carbs_g, fat_g, is_fluid_intake, meal_type, date
            )
            SELECT
              id, food_id, custom_food_id, meal_id, food_name, amount,
              kcal, protein_g, carbs_g, fat_g, is_fluid_intake, meal_type, date
            FROM DiaryEntry
          ''');
          await txn.execute('DROP TABLE DiaryEntry');
          await txn.execute('ALTER TABLE DiaryEntry_new RENAME TO DiaryEntry');
          await txn.execute(
            'CREATE INDEX IF NOT EXISTS idx_diary_date ON DiaryEntry (date)',
          );
        });
      }
    }
    if (oldVersion < 3) {
      final cols = await db.rawQuery('PRAGMA table_info(DiaryEntry)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      for (final col in const [
        'sugars_g',
        'saturated_fat_g',
        'fibers_g',
        'salt_g',
      ]) {
        if (!colNames.contains(col)) {
          await db.execute(
            'ALTER TABLE DiaryEntry ADD COLUMN $col REAL NOT NULL DEFAULT 0',
          );
        }
      }
    }
    if (oldVersion < 4) {
      final cols = await db.rawQuery('PRAGMA table_info(WaterLog)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('is_pure_water') ||
          !colNames.contains('diary_entry_id')) {
        await db.transaction((txn) async {
          await txn.execute('''
            CREATE TABLE WaterLog_new (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              amount_ml REAL NOT NULL,
              date TEXT NOT NULL,
              is_pure_water INTEGER NOT NULL DEFAULT 1,
              diary_entry_id INTEGER,
              FOREIGN KEY (diary_entry_id) REFERENCES DiaryEntry (id) ON DELETE CASCADE
            )
          ''');
          await txn.execute('''
            INSERT INTO WaterLog_new (id, amount_ml, date, is_pure_water, diary_entry_id)
            SELECT id, amount_ml, date, 1, NULL FROM WaterLog
          ''');
          await txn.execute('''
            INSERT INTO WaterLog_new (amount_ml, date, is_pure_water, diary_entry_id)
            SELECT amount, date, 0, id
            FROM DiaryEntry
            WHERE is_fluid_intake = 1 AND amount > 0
          ''');
          await txn.execute('DROP TABLE WaterLog');
          await txn.execute('ALTER TABLE WaterLog_new RENAME TO WaterLog');
          await txn.execute(
            'CREATE INDEX IF NOT EXISTS idx_water_date ON WaterLog (date)',
          );
          await txn.execute(
            'CREATE INDEX IF NOT EXISTS idx_water_diary_entry ON WaterLog (diary_entry_id)',
          );
        });
      }
    }
    if (oldVersion < 5) {
      final cols = await db.rawQuery('PRAGMA table_info(DiaryEntry)');
      final colNames = cols.map((c) => c['name'] as String).toSet();
      if (!colNames.contains('unit')) {
        await db.transaction((txn) async {
          await txn.execute(
            "ALTER TABLE DiaryEntry ADD COLUMN unit TEXT NOT NULL DEFAULT 'g'",
          );
          await txn.execute(
            "UPDATE DiaryEntry SET unit = 'ml' WHERE is_fluid_intake = 1",
          );
        });
      }
    }
    if (oldVersion < 6) {
      final columns = await db.rawQuery('PRAGMA table_info(UserProfile)');
      if (!columns.any((column) => column['name'] == 'target_weight_kg')) {
        await db.execute(
          'ALTER TABLE UserProfile ADD COLUMN target_weight_kg REAL',
        );
      }
    }
    if (oldVersion < 7) {
      final columns = await db.rawQuery('PRAGMA table_info(UserProfile)');
      if (!columns.any((column) => column['name'] == 'daily_kcal_expenditure_goal')) {
        await db.execute(
          'ALTER TABLE UserProfile ADD COLUMN daily_kcal_expenditure_goal '
          'REAL NOT NULL DEFAULT ${UserProfile.defaultDailyKcalExpenditureGoal}',
        );
      }
    }
    if (oldVersion < 8) {
      final tables = await db.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name IN ('CustomMeal', 'CustomMealIngredient')",
      );
      final tableNames = tables.map((r) => r['name'] as String).toSet();

      if (tableNames.contains('CustomMeal')) {
        final mealCols = await db.rawQuery('PRAGMA table_info(CustomMeal)');
        final mealColNames = mealCols.map((c) => c['name'] as String).toSet();
        final mealColumnsToAdd = <String, String>{
          'unit': "TEXT NOT NULL DEFAULT 'g'",
          'total_weight': 'REAL NOT NULL DEFAULT 0',
          'kcal_per_100': 'REAL NOT NULL DEFAULT 0',
          'protein_g': 'REAL NOT NULL DEFAULT 0',
          'carbs_g': 'REAL NOT NULL DEFAULT 0',
          'sugars_g': 'REAL NOT NULL DEFAULT 0',
          'fat_g': 'REAL NOT NULL DEFAULT 0',
          'saturated_fat_g': 'REAL NOT NULL DEFAULT 0',
          'fibers_g': 'REAL NOT NULL DEFAULT 0',
          'salt_g': 'REAL NOT NULL DEFAULT 0',
        };
        for (final entry in mealColumnsToAdd.entries) {
          if (!mealColNames.contains(entry.key)) {
            await db.execute(
              'ALTER TABLE CustomMeal ADD COLUMN ${entry.key} ${entry.value}',
            );
          }
        }
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_custom_meal_name ON CustomMeal (name)',
        );
      }

      if (tableNames.contains('CustomMealIngredient')) {
        final ingCols =
            await db.rawQuery('PRAGMA table_info(CustomMealIngredient)');
        final ingColNames = ingCols.map((c) => c['name'] as String).toSet();
        final ingColumnsToAdd = <String, String>{
          'unit': "TEXT NOT NULL DEFAULT 'g'",
          'sugars_g': 'REAL NOT NULL DEFAULT 0',
          'saturated_fat_g': 'REAL NOT NULL DEFAULT 0',
          'fibers_g': 'REAL NOT NULL DEFAULT 0',
          'salt_g': 'REAL NOT NULL DEFAULT 0',
        };
        for (final entry in ingColumnsToAdd.entries) {
          if (!ingColNames.contains(entry.key)) {
            await db.execute(
              'ALTER TABLE CustomMealIngredient ADD COLUMN ${entry.key} ${entry.value}',
            );
          }
        }
      }

      if (tableNames.contains('CustomMeal') &&
          tableNames.contains('CustomMealIngredient')) {
        final mealRows = await db.query('CustomMeal');
        for (final row in mealRows) {
          final mealId = row['id'] as int?;
          if (mealId == null) continue;
          final ingRows = await db.query(
            'CustomMealIngredient',
            where: 'meal_id = ?',
            whereArgs: [mealId],
          );
          if (ingRows.isEmpty) continue;
          final ingredients =
              ingRows.map((m) => CustomMealIngredient.fromMap(m)).toList();
          final meal = CustomMeal.fromMap(row);
          final recomputed = CustomMeal.fromIngredients(
            id: meal.id,
            name: meal.name,
            totalPortions: meal.totalPortions,
            unit: meal.unit,
            ingredients: ingredients,
          );
          await db.update(
            'CustomMeal',
            recomputed.toMap(),
            where: 'id = ?',
            whereArgs: [mealId],
          );
        }
      }
    }
  }
// insertion of basic activities into the Activity table (can be modified further)
  Future<void> _seedDefaultActivities(Database db) async {
    final defaultActivities = [
      {'name': 'Běh', 'kcal_per_hour_per_kg': 10.0, 'has_distance': 1},
      {'name': 'Běh na pásu', 'kcal_per_hour_per_kg': 9.5, 'has_distance': 1},
      {'name': 'Běh v terénu', 'kcal_per_hour_per_kg': 11.0, 'has_distance': 1},
      {'name': 'Chůze', 'kcal_per_hour_per_kg': 3.8, 'has_distance': 1},
      {'name': 'Jízda na kole', 'kcal_per_hour_per_kg': 7.5, 'has_distance': 1},
      {'name': 'Plavání', 'kcal_per_hour_per_kg': 7.0, 'has_distance': 1},
      {'name': 'Posilovna / silový trénink', 'kcal_per_hour_per_kg': 5.0, 'has_distance': 0},
      {'name': 'Jóga / protažení', 'kcal_per_hour_per_kg': 2.5, 'has_distance': 0},
    ];

    for (final item in defaultActivities) {
      await db.insert('Activity', item);
    }
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE UserProfile (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        server_user_id INTEGER,
        email TEXT,
        name TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        target_weight_kg REAL,
        height_cm REAL NOT NULL,
        age INTEGER NOT NULL,
        gender TEXT NOT NULL,
        daily_kcal_goal REAL NOT NULL,
        daily_kcal_expenditure_goal REAL NOT NULL DEFAULT ${UserProfile.defaultDailyKcalExpenditureGoal},
        daily_protein_goal REAL NOT NULL,
        daily_carbs_goal REAL NOT NULL,
        daily_fat_goal REAL NOT NULL,
        daily_water_goal_ml REAL NOT NULL
      )
    ''');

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

await db.execute('''
      CREATE TABLE CustomMeal (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        total_portions INTEGER NOT NULL DEFAULT 1,
        unit TEXT NOT NULL DEFAULT 'g',
        total_weight REAL NOT NULL DEFAULT 0,
        kcal_per_100 REAL NOT NULL DEFAULT 0,
        protein_g REAL NOT NULL DEFAULT 0,
        carbs_g REAL NOT NULL DEFAULT 0,
        sugars_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL DEFAULT 0,
        saturated_fat_g REAL NOT NULL DEFAULT 0,
        fibers_g REAL NOT NULL DEFAULT 0,
        salt_g REAL NOT NULL DEFAULT 0
      )
    ''');

await db.execute('''
      CREATE TABLE CustomMealIngredient (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        meal_id INTEGER NOT NULL,
        food_id INTEGER,
        custom_food_id INTEGER,
        food_name TEXT NOT NULL,
        amount_grams REAL NOT NULL,
        unit TEXT NOT NULL DEFAULT 'g',
        kcal REAL NOT NULL,
        protein_g REAL NOT NULL,
        carbs_g REAL NOT NULL,
        sugars_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL,
        saturated_fat_g REAL NOT NULL DEFAULT 0,
        fibers_g REAL NOT NULL DEFAULT 0,
        salt_g REAL NOT NULL DEFAULT 0,
        FOREIGN KEY (meal_id) REFERENCES CustomMeal (id) ON DELETE CASCADE,
        FOREIGN KEY (custom_food_id) REFERENCES CustomFood (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE DiaryEntry (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        food_id INTEGER NOT NULL,
        custom_food_id INTEGER,
        meal_id INTEGER,
        food_name TEXT NOT NULL,
        amount REAL NOT NULL,
        unit TEXT NOT NULL DEFAULT 'g',
        kcal REAL NOT NULL,
        protein_g REAL NOT NULL,
        carbs_g REAL NOT NULL,
        sugars_g REAL NOT NULL DEFAULT 0,
        fat_g REAL NOT NULL,
        saturated_fat_g REAL NOT NULL DEFAULT 0,
        fibers_g REAL NOT NULL DEFAULT 0,
        salt_g REAL NOT NULL DEFAULT 0,
        is_fluid_intake INTEGER NOT NULL DEFAULT 0,
        meal_type TEXT NOT NULL,
        date TEXT NOT NULL
      )
    ''');
    await db.execute('CREATE INDEX idx_custom_food_name ON CustomFood (name)');
    await db.execute('CREATE INDEX idx_custom_food_ean ON CustomFood (ean)');
    await db.execute('CREATE INDEX idx_custom_meal_name ON CustomMeal (name)');
    await db.execute('CREATE INDEX idx_diary_date ON DiaryEntry (date)');
  
    await db.execute('''
      CREATE TABLE Activity (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        kcal_per_hour_per_kg REAL NOT NULL,
        has_distance INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE ActivityLog (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        activity_id INTEGER,
        activity_name TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        distance_km REAL,
        burned_kcal REAL NOT NULL,
        date TEXT NOT NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_activity_catalog_name ON Activity (name)');
    await db.execute('CREATE INDEX idx_activity_date ON ActivityLog (date)');

    await _seedDefaultActivities(db);

    await db.execute('''
      CREATE TABLE BodyMeasurement (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        weight_kg REAL NOT NULL,
        body_fat_percent REAL,
        muscle_mass_kg REAL
      )
    ''');

    await db.execute('CREATE INDEX idx_measurement_date ON BodyMeasurement (date)');
  
    await db.execute('''
      CREATE TABLE WaterLog (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount_ml REAL NOT NULL,
        date TEXT NOT NULL,
        is_pure_water INTEGER NOT NULL DEFAULT 1,
        diary_entry_id INTEGER,
        FOREIGN KEY (diary_entry_id) REFERENCES DiaryEntry (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX idx_water_date ON WaterLog (date)');
    await db.execute(
      'CREATE INDEX idx_water_diary_entry ON WaterLog (diary_entry_id)',
    );
  }
  // --- CRUD for CustomFood ---

Future<int> insertCustomFood(CustomFood food) async {
    food.validate();
    final db = await database;
    return await db.insert('CustomFood', food.toMap());
  }

  Future<CustomFood?> getCustomFoodById(int id) async {
    final db = await database;
    final maps = await db.query('CustomFood', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return CustomFood.fromMap(maps.first);
  }

  Future<CustomFood?> getCustomFoodByEan(String ean) async {
    final db = await database;
    final maps = await db.query(
      'CustomFood',
      where: 'ean = ?',
      whereArgs: [ean],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return CustomFood.fromMap(maps.first);
  }

  Future<List<CustomFood>> getAllCustomFoods() async {
    final db = await database;
    final maps = await db.query('CustomFood', orderBy: 'name ASC');
    return maps.map((m) => CustomFood.fromMap(m)).toList();
  }

  Future<List<CustomFood>> searchCustomFoodsByName(String query) async {
    final db = await database;
    final maps = await db.query(
      'CustomFood',
      where: 'name LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'name ASC',
    );
    return maps.map((m) => CustomFood.fromMap(m)).toList();
  }

  Future<int> updateCustomFood(CustomFood food) async {
    if (food.id == null) {
      throw const CustomFoodValidationException(
        'Nelze upravit potravinu bez ID.',
      );
    }
    food.validate();
    final db = await database;
    return await db.update(
      'CustomFood',
      food.toMap(),
      where: 'id = ?',
      whereArgs: [food.id],
    );
  }

  Future<int> deleteCustomFood(int id) async {
    final db = await database;
    return await db.delete('CustomFood', where: 'id = ?', whereArgs: [id]);
  }

  //CRUD for CustomMeal

  CustomMeal _mealWithComputedNutrition(
    CustomMeal meal,
    List<CustomMealIngredient> ingredients,
  ) {
    if (ingredients.isEmpty) return meal;
    return CustomMeal.fromIngredients(
      id: meal.id,
      name: meal.name.trim(),
      totalPortions: meal.totalPortions,
      unit: meal.unit,
      ingredients: ingredients,
    );
  }

  Future<int> insertCustomMeal(
      CustomMeal meal, List<CustomMealIngredient> ingredients) async {
    final db = await database;
    final normalizedMeal = _mealWithComputedNutrition(meal, ingredients);
    return await db.transaction((txn) async {
      final mealId = await txn.insert('CustomMeal', normalizedMeal.toMap());
      for (final ing in ingredients) {
        final map = ing.toMap();
        map['meal_id'] = mealId;
        await txn.insert('CustomMealIngredient', map);
      }
      return mealId;
    });
  }

  Future<List<CustomMeal>> getAllCustomMeals() async {
    final db = await database;
    final maps = await db.query('CustomMeal', orderBy: 'name ASC');
    return maps.map((m) => CustomMeal.fromMap(m)).toList();
  }

  /// Returns the [CustomMeal] with [id], or null if it does not exist.
  Future<CustomMeal?> getCustomMealById(int id) async {
    final db = await database;
    final maps = await db.query(
      'CustomMeal',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return CustomMeal.fromMap(maps.first);
  }

  Future<List<CustomMeal>> searchCustomMealsByName(String query) async {
    final db = await database;
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return await getAllCustomMeals();
    }
    final maps = await db.query(
      'CustomMeal',
      where: 'name LIKE ?',
      whereArgs: ['%$trimmed%'],
      orderBy: 'name ASC',
    );
    return maps.map((m) => CustomMeal.fromMap(m)).toList();
  }

  Future<List<CustomMealIngredient>> getMealIngredients(int mealId) async {
    final db = await database;
    final maps = await db.query('CustomMealIngredient',
        where: 'meal_id = ?', whereArgs: [mealId]);
    return maps.map((m) => CustomMealIngredient.fromMap(m)).toList();
  }

  Future<void> updateCustomMeal(
      CustomMeal meal, List<CustomMealIngredient> ingredients) async {
    final db = await database;
    final normalizedMeal = _mealWithComputedNutrition(meal, ingredients);
    await db.transaction((txn) async {
      await txn.update(
        'CustomMeal',
        normalizedMeal.toMap(),
        where: 'id = ?',
        whereArgs: [meal.id],
      );
      await txn.delete(
        'CustomMealIngredient',
        where: 'meal_id = ?',
        whereArgs: [meal.id],
      );
      for (final ing in ingredients) {
        final map = ing.toMap();
        map['meal_id'] = meal.id;
        await txn.insert('CustomMealIngredient', map);
      }
    });
  }

  Future<Map<String, double>> getPortionNutrition(int mealId) async {
    final db = await database;
    final mealMaps =
        await db.query('CustomMeal', where: 'id = ?', whereArgs: [mealId]);
    if (mealMaps.isEmpty) return {};

    final portions = (mealMaps.first['total_portions'] as int).clamp(1, 1000);
    final ingredients = await getMealIngredients(mealId);

    double totalKcal = 0, totalProtein = 0, totalCarbs = 0, totalFat = 0, totalWeight = 0;
    for (final ing in ingredients) {
      totalKcal += ing.kcal;
      totalProtein += ing.proteinG;
      totalCarbs += ing.carbsG;
      totalFat += ing.fatG;
      totalWeight += ing.amountGrams;
    }

    return {
      'amount_grams': totalWeight / portions,
      'kcal': totalKcal / portions,
      'protein_g': totalProtein / portions,
      'carbs_g': totalCarbs / portions,
      'fat_g': totalFat / portions,
    };
  }

  Future<int> deleteCustomMeal(int mealId) async {
    final db = await database;
    return await db.delete('CustomMeal', where: 'id = ?', whereArgs: [mealId]);
  }

  // --- CRUD for UserProfile ---

  Future<int> insertUserProfile(UserProfile profile) async =>
      _insertUserProfile(await database, profile);

  Future<int> _insertUserProfile(DatabaseExecutor db, UserProfile profile) {
    return db.insert(
      'UserProfile',
      profile.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<UserProfile?> getUserProfile() async {
    final db = await database;
    return db.transaction((txn) async {
      final profile = await _getUserProfile(txn);
      if (profile == null) return null;
      return _withLatestWeight(profile, await _getLatestBodyMeasurement(txn));
    });
  }

  UserProfile? _withLatestWeight(
    UserProfile? profile,
    BodyMeasurement? latest,
  ) {
    if (profile == null || latest == null) return profile;
    return UserProfile.fromMap({
      ...profile.toMap(),
      'weight_kg': latest.weightKg,
    });
  }

  Future<UserProfile?> _getUserProfile(DatabaseExecutor db) async {
    final maps = await db.query('UserProfile', limit: 1);
    if (maps.isEmpty) return null;
    return UserProfile.fromMap(maps.first);
  }

  Future<int> updateUserProfile(UserProfile profile) async =>
      _updateUserProfile(await database, profile);

  Future<int> _updateUserProfile(DatabaseExecutor db, UserProfile profile) {
    return db.update(
      'UserProfile',
      profile.toMap(),
      where: 'id = ?',
      whereArgs: [profile.id],
    );
  }

  Future<UserProfile> saveUserProfile(
    UserProfile Function(UserProfile? current) buildProfile, {
    String? weightDate,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final stored = await _getUserProfile(txn);
      final latest = await _getLatestBodyMeasurement(txn);
      final current = _withLatestWeight(stored, latest);
      final profile = buildProfile(current);
      if (weightDate != null && profile.weightKg != current?.weightKg) {
        final sameDay = await _findMeasurementOnDate(txn, weightDate);
        final measurement =
            sameDay?.copyWith(weightKg: profile.weightKg) ??
            BodyMeasurement(date: weightDate, weightKg: profile.weightKg);
        if (sameDay == null) {
          await txn.insert('BodyMeasurement', measurement.toMap());
        } else {
          await _updateBodyMeasurement(txn, measurement);
        }
      }
      // Keep the legacy profile weight as the fallback when history is empty.
      final persisted = stored == null || (latest == null && weightDate == null)
          ? profile
          : UserProfile.fromMap({
              ...profile.toMap(),
              'weight_kg': stored.weightKg,
            });
      if (current == null) {
        final id = await _insertUserProfile(txn, persisted);
        return _withLatestWeight(
          UserProfile.fromMap({...persisted.toMap(), 'id': id}),
          await _getLatestBodyMeasurement(txn),
        )!;
      }
      if (await _updateUserProfile(txn, persisted) != 1) {
        throw StateError('Failed to update the user profile');
      }
      return _withLatestWeight(
        persisted,
        await _getLatestBodyMeasurement(txn),
      )!;
    });
  }

  Future<int> deleteUserProfile(int id) async {
    final db = await database;
    return await db.delete(
      'UserProfile',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- CRUD for DiaryEntry ---

  /// Aggregates the nutrition snapshots already scaled to each logged amount.
  Future<({Map<String, MacroGrams> days, UserProfile? profile})>
  getMacroHistory(String startDate, String endDate) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(
        'SELECT date, SUM(protein_g) AS protein, SUM(carbs_g) AS carbs, '
        'SUM(fat_g) AS fat FROM DiaryEntry WHERE date BETWEEN ? AND ? GROUP BY date',
        [startDate, endDate],
      );
      return (
        days: <String, MacroGrams>{
          for (final row in rows)
            row['date'] as String: (
              protein: (row['protein'] as num?)?.toDouble(),
              carbs: (row['carbs'] as num?)?.toDouble(),
              fat: (row['fat'] as num?)?.toDouble(),
            ),
        },
        profile: await _getUserProfile(txn),
      );
    });
  }

  /// Loads only daily energy totals in the requested range. An absent key
  /// means there were no rows that day, even when other days summed to zero.
  Future<
    ({
      Map<String, double> intake,
      Map<String, double> activity,
      UserProfile? profile,
    })
  >
  getEnergyHistory(String startDate, String endDate) async {
    final db = await database;
    return db.transaction((txn) async {
      final intake = await txn.rawQuery(
        'SELECT date, SUM(kcal) AS total FROM DiaryEntry '
        'WHERE date BETWEEN ? AND ? GROUP BY date',
        [startDate, endDate],
      );
      final activity = await txn.rawQuery(
        'SELECT date, SUM(burned_kcal) AS total FROM ActivityLog '
        'WHERE date BETWEEN ? AND ? GROUP BY date',
        [startDate, endDate],
      );
      final profile = await _getUserProfile(txn);
      return (
        intake: {
          for (final row in intake)
            row['date'] as String: (row['total'] as num).toDouble(),
        },
        activity: {
          for (final row in activity)
            row['date'] as String: (row['total'] as num).toDouble(),
        },
        profile: profile == null
            ? null
            : _withLatestWeight(profile, await _getLatestBodyMeasurement(txn)),
      );
    });
  }

  Future<void> _syncDiaryFluidLog(
    Transaction txn,
    DiaryEntry entry,
    int entryId,
  ) async {
    if (entry.isFluidIntake && entry.amount > 0) {
      final existing = await txn.query(
        'WaterLog',
        columns: ['id'],
        where: 'diary_entry_id = ?',
        whereArgs: [entryId],
        limit: 1,
      );
      final logMap = WaterLog(
        amountMl: entry.amount,
        date: entry.date,
        isPureWater: false,
        diaryEntryId: entryId,
      ).toMap();
      if (existing.isEmpty) {
        await txn.insert('WaterLog', logMap);
      } else {
        await txn.update(
          'WaterLog',
          logMap,
          where: 'diary_entry_id = ?',
          whereArgs: [entryId],
        );
      }
    } else {
      await txn.delete(
        'WaterLog',
        where: 'diary_entry_id = ?',
        whereArgs: [entryId],
      );
    }
  }

  Future<int> insertDiaryEntry(
    DiaryEntry entry, {
    FoodDatabase? foodDatabase,
    bool markFoodUsed = true,
  }) async {
    final db = await database;
    final id = await db.transaction((txn) async {
      final insertedId = await txn.insert('DiaryEntry', entry.toMap());
      if (entry.isFluidIntake && entry.amount > 0) {
        await _syncDiaryFluidLog(txn, entry, insertedId);
      }
      return insertedId;
    });
    // Marks the food in food.db as used (only for foods from the catalog).
    // Best-effort: failure on food.db must not fail an already-saved diary entry.
    if (markFoodUsed && entry.customFoodId == null && entry.foodId > 0) {
      try {
        await (foodDatabase ?? FoodDatabase.instance)
            .markFoodAsUsed(entry.foodId, isUsed: true);
      } catch (_) {}
    }
    return id;
  }

  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async {
    final db = await database;
    final maps = await db.query(
      'DiaryEntry',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'id ASC',
    );
    return maps.map((m) => DiaryEntry.fromMap(m)).toList();
  }

  /// Returns all [DiaryEntry] rows whose date falls within [startDate]..[endDate] inclusive.
  Future<List<DiaryEntry>> getDiaryEntriesInRange(
    String startDate,
    String endDate,
  ) async {
    final db = await database;
    final maps = await db.query(
      'DiaryEntry',
      where: 'date >= ? AND date <= ?',
      whereArgs: [startDate, endDate],
      orderBy: 'date ASC, id ASC',
    );
    return maps.map((m) => DiaryEntry.fromMap(m)).toList();
  }

  Future<int> updateDiaryEntry(DiaryEntry entry) async {
    final entryId = entry.id;
    if (entryId == null) return 0;

    final db = await database;
    return await db.transaction((txn) async {
      final updated = await txn.update(
        'DiaryEntry',
        entry.toMap(),
        where: 'id = ?',
        whereArgs: [entryId],
      );
      if (updated > 0) {
        await _syncDiaryFluidLog(txn, entry, entryId);
      }
      return updated;
    });
  }

  Future<int> deleteDiaryEntry(int id) async {
    final db = await database;
    return await db.delete(
      'DiaryEntry',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // --- CRUD for Activity ---

/// Inserting a new activity into the catalog
  Future<int> insertActivity(Activity activity) async {
    final db = await database;
    return await db.insert(
      'Activity',
      activity.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Loading all activities from the catalog (sorted alphabetically)
  Future<List<Activity>> getAllActivities() async {
    final db = await database;
    final maps = await db.query('Activity', orderBy: 'name ASC');
    return maps.map((m) => Activity.fromMap(m)).toList();
  }

  /// Searching the catalog by name (for the search field in UI)
  Future<List<Activity>> searchActivitiesByName(String query) async {
    final db = await database;
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return await getAllActivities();
    }
    final maps = await db.query(
      'Activity',
      where: 'name LIKE ?',
      whereArgs: ['%$trimmed%'],
      orderBy: 'name ASC',
    );
    return maps.map((m) => Activity.fromMap(m)).toList();
  }

  /// Updating an activity in the catalog
  Future<int> updateActivity(Activity activity) async {
    final db = await database;
    return await db.update(
      'Activity',
      activity.toMap(),
      where: 'id = ?',
      whereArgs: [activity.id],
    );
  }

  /// Deleting an activity from the catalog
  Future<int> deleteActivity(int id) async {
    final db = await database;
    return await db.delete(
      'Activity',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // CRUD for ActivityLog (Logged activities in the user's diary)

  Future<({Map<String, ActivityDayTotals> days, UserProfile? profile})>
  getActivityHistory(String startDate, String endDate) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await txn.rawQuery(
        '''
        SELECT date, COUNT(*) AS activity_count, SUM(burned_kcal) AS kcal,
          COUNT(CASE WHEN duration_minutes >= 0 THEN 1 END) AS timed_count,
          SUM(CASE WHEN duration_minutes >= 0 THEN duration_minutes END) AS minutes
        FROM ActivityLog
        WHERE date BETWEEN ? AND ?
        GROUP BY date
        ''',
        [startDate, endDate],
      );
      final profile = await _getUserProfile(txn);
      return (
        days: {
          for (final row in rows)
            row['date'] as String: (
              count: row['activity_count'] as int,
              minutes: row['minutes'] as int?,
              timedCount: row['timed_count'] as int,
              kcal: (row['kcal'] as num?)?.toDouble(),
            ),
        },
        profile: profile == null
            ? null
            : _withLatestWeight(profile, await _getLatestBodyMeasurement(txn)),
      );
    });
  }

  /// 1. Logging an activity selected "From list" (automatically calculates calories from profile)
  Future<int> logCatalogActivity({
    required Activity activity,
    required int durationMinutes,
    double? distanceKm,
    required String date,
  }) async {
    final profile = await getUserProfile();

    final burnedKcal = activity.calculateBurnedKcal(
      durationMinutes: durationMinutes,
      distanceKm: distanceKm,
      weightKg: profile?.weightKg ?? 70.0,
      heightCm: profile?.heightCm ?? 170.0,
      age: profile?.age ?? 25,
      gender: profile?.gender ?? 'F',
    );

    final log = ActivityLog(
      activityId: activity.id,
      activityName: activity.name,
      durationMinutes: durationMinutes,
      distanceKm: distanceKm,
      burnedKcal: burnedKcal,
      date: date,
    );

    return await insertActivityLog(log);
  }

  /// 2. Logging a "Custom activity" / from watch (or a ready ActivityLog object)
  Future<int> insertActivityLog(ActivityLog log) async {
    final db = await database;
    return await db.insert('ActivityLog', log.toMap());
  }

  /// Loading all logged activities for a specific day (YYYY-MM-DD)
  Future<List<ActivityLog>> getActivityLogsByDate(String date) async {
    final db = await database;
    final maps = await db.query(
      'ActivityLog',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'id ASC',
    );
    return maps.map((m) => ActivityLog.fromMap(m)).toList();
  }

  /// Loading a single diary entry by ID (e.g. when opening for editing)
  Future<ActivityLog?> getActivityLogById(int id) async {
    final db = await database;
    final maps = await db.query(
      'ActivityLog',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return ActivityLog.fromMap(maps.first);
  }

  /// Sum of all burned calories for the given day (catalog + watch combined)
  Future<double> getTotalBurnedKcalByDate(String date) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(burned_kcal) AS total FROM ActivityLog WHERE date = ?',
      [date],
    );
    final total = result.first['total'];
    return total == null ? 0.0 : (total as num).toDouble();
  }

  /// Updating an already logged activity in the diary (e.g. changing time, distance, or kcal)
  Future<int> updateActivityLog(ActivityLog log) async {
    final db = await database;
    return await db.update(
      'ActivityLog',
      log.toMap(),
      where: 'id = ?',
      whereArgs: [log.id],
    );
  }

  /// Deleting a logged activity from the diary
  Future<int> deleteActivityLog(int id) async {
    final db = await database;
    return await db.delete(
      'ActivityLog',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> close() async {
    DailySummarySnapshot.clearCacheFor(this);
    final db = _database ?? await _opening;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }

  //Crud for body measurement
  Future<int> insertBodyMeasurement(BodyMeasurement measurement) async {
    final db = await database;
    return db.transaction((txn) async {
      await _checkMeasurementDate(txn, measurement);
      return txn.insert('BodyMeasurement', measurement.toMap());
    });
  }

  Future<List<BodyMeasurement>> getAllBodyMeasurements() async =>
      _getBodyMeasurements(await database);

  Future<List<BodyMeasurement>> _getBodyMeasurements(
    DatabaseExecutor db,
  ) async {
    final maps = await db.query('BodyMeasurement', orderBy: 'date ASC, id ASC');
    return maps.map((m) => BodyMeasurement.fromMap(m)).toList();
  }

  Future<({List<BodyMeasurement> measurements, UserProfile? profile})>
  getWeightHistory() async {
    final db = await database;
    return db.transaction(
      (txn) async => (
        measurements: await _getBodyMeasurements(txn),
        profile: await _getUserProfile(txn),
      ),
    );
  }

  Future<BodyMeasurement?> getLatestBodyMeasurement() async =>
      _getLatestBodyMeasurement(await database);

  Future<BodyMeasurement?> _getLatestBodyMeasurement(
    DatabaseExecutor db,
  ) async {
    final maps = await db.query(
      'BodyMeasurement',
      orderBy: 'date DESC, id DESC',
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return BodyMeasurement.fromMap(maps.first);
  }

  Future<int> updateBodyMeasurement(BodyMeasurement measurement) async {
    final db = await database;
    return db.transaction((txn) async {
      await _checkMeasurementDate(txn, measurement);
      return _updateBodyMeasurement(txn, measurement);
    });
  }

  Future<BodyMeasurement?> _findMeasurementOnDate(
    DatabaseExecutor db,
    String date,
  ) async {
    final maps = await db.query(
      'BodyMeasurement',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'id DESC',
      limit: 1,
    );
    return maps.isEmpty ? null : BodyMeasurement.fromMap(maps.first);
  }

  Future<void> _checkMeasurementDate(
    DatabaseExecutor db,
    BodyMeasurement measurement,
  ) async {
    // Allow existing records on an already duplicated legacy day to be edited.
    final unchangedDate =
        measurement.id != null &&
        (await db.query(
          'BodyMeasurement',
          where: 'id = ? AND date = ?',
          whereArgs: [measurement.id, measurement.date],
          limit: 1,
        )).isNotEmpty;
    if (!unchangedDate &&
        await _findMeasurementOnDate(db, measurement.date) != null) {
      throw const DuplicateBodyMeasurementDate();
    }
  }

  Future<int> _updateBodyMeasurement(
    DatabaseExecutor db,
    BodyMeasurement measurement,
  ) => db.update(
    'BodyMeasurement',
    measurement.toMap(),
    where: 'id = ?',
    whereArgs: [measurement.id],
  );

  Future<int> deleteBodyMeasurement(int id) async {
    final db = await database;
    return await db.delete('BodyMeasurement', where: 'id = ?', whereArgs: [id]);
  }

  // CRUD for WaterLog

  Future<int> insertWaterLog(WaterLog log) async {
    final db = await database;
    return await db.insert('WaterLog', log.toMap());
  }

  /// Adds or subtracts pure water for [date], maintaining at most one
  /// pure-water row per date and clamping the total at 0.0 ml.
  Future<double> adjustPureWater({
    required String date,
    required double deltaMl,
  }) async {
    final db = await database;
    return await db.transaction((txn) async {
      final rows = await txn.query(
        'WaterLog',
        where: 'date = ? AND is_pure_water = 1 AND diary_entry_id IS NULL',
        whereArgs: [date],
        orderBy: 'id ASC',
      );

      final currentTotal = rows.fold<double>(
        0.0,
        (sum, row) => sum + (row['amount_ml'] as num).toDouble(),
      );
      final newTotal = (currentTotal + deltaMl).clamp(0.0, double.infinity);

      if (rows.isEmpty) {
        if (newTotal > 0) {
          await txn.insert(
            'WaterLog',
            WaterLog(
              amountMl: newTotal,
              date: date,
              isPureWater: true,
            ).toMap(),
          );
        }
        return newTotal;
      }

      final primaryId = rows.first['id'] as int;
      if (rows.length > 1) {
        await txn.delete(
          'WaterLog',
          where:
              'date = ? AND is_pure_water = 1 AND diary_entry_id IS NULL AND id != ?',
          whereArgs: [date, primaryId],
        );
      }

      if (newTotal <= 0) {
        await txn.delete(
          'WaterLog',
          where: 'id = ?',
          whereArgs: [primaryId],
        );
        return 0.0;
      }

      await txn.update(
        'WaterLog',
        {'amount_ml': newTotal},
        where: 'id = ?',
        whereArgs: [primaryId],
      );
      return newTotal;
    });
  }

  Future<List<WaterLog>> getWaterLogsByDate(String date) async {
    final db = await database;
    final maps = await db.query(
      'WaterLog',
      where: 'date = ?',
      whereArgs: [date],
      orderBy: 'id ASC',
    );
    return maps.map((m) => WaterLog.fromMap(m)).toList();
  }

  Future<WaterLog?> getWaterLogByDiaryEntryId(int diaryEntryId) async {
    final db = await database;
    final maps = await db.query(
      'WaterLog',
      where: 'diary_entry_id = ?',
      whereArgs: [diaryEntryId],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return WaterLog.fromMap(maps.first);
  }

  Future<double> _sumWaterLogs(
    String where,
    List<Object?> whereArgs,
  ) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT SUM(amount_ml) AS total FROM WaterLog WHERE $where',
      whereArgs,
    );
    final total = result.first['total'];
    return total == null ? 0.0 : (total as num).toDouble();
  }

  Future<double> getTotalWaterMlByDate(String date) {
    return _sumWaterLogs('date = ?', [date]);
  }

  Future<double> getPureWaterMlByDate(String date) {
    return _sumWaterLogs('date = ? AND is_pure_water = 1', [date]);
  }

  Future<double> getOtherDrinksMlByDate(String date) {
    return _sumWaterLogs('date = ? AND is_pure_water = 0', [date]);
  }

  Future<({Map<String, HydrationAmounts> days, double? goalMl})>
  getHydrationHistory(String startDate, String endDate) async {
    final db = await database;
    return db.transaction((txn) async {
      final rows = await _groupHydration(txn, 'date BETWEEN ? AND ?', [
        startDate,
        endDate,
      ]);
      final days = <String, List<Map<String, Object?>>>{};
      for (final row in rows) {
        (days[row['date'] as String] ??= []).add(row);
      }
      return (
        days: {
          for (final day in days.entries) day.key: _hydrationAmounts(day.value),
        },
        goalMl: (await _getUserProfile(txn))?.dailyWaterGoalMl,
      );
    });
  }

  Future<HydrationAmounts> getHydrationSummaryByDate(String date) async {
    final db = await database;
    return _hydrationAmounts(await _groupHydration(db, 'date = ?', [date]));
  }

  Future<List<Map<String, Object?>>> _groupHydration(
    DatabaseExecutor db,
    String where,
    List<String> dates,
  ) => db.rawQuery('''
      SELECT date, is_pure_water, COALESCE(SUM(amount_ml), 0) AS total
      FROM WaterLog
      WHERE $where
      GROUP BY date, is_pure_water
      ''', dates);

  HydrationAmounts _hydrationAmounts(List<Map<String, Object?>> rows) {
    double pureWaterMl = 0.0;
    double otherDrinksMl = 0.0;
    for (final row in rows) {
      final isPure = (row['is_pure_water'] as int? ?? 1) == 1;
      final total = (row['total'] as num?)?.toDouble() ?? 0.0;
      if (isPure) {
        pureWaterMl += total;
      } else {
        otherDrinksMl += total;
      }
    }
    return (pureWaterMl: pureWaterMl, otherDrinksMl: otherDrinksMl);
  }

  Future<int> updateWaterLog(WaterLog log) async {
    final db = await database;
    return await db.update(
      'WaterLog',
      log.toMap(),
      where: 'id = ?',
      whereArgs: [log.id],
    );
  }

  Future<int> deleteWaterLog(int id) async {
    final db = await database;
    return await db.delete(
      'WaterLog',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Returns all dates (`YYYY-MM-DD`) in [year]/[month] matching [filter]:
  /// - [DiaryMonthEntryFilter.all]: any food entry, activity log, or positive fluid log.
  /// - [DiaryMonthEntryFilter.intake]: food entries or positive fluid logs only.
  /// - [DiaryMonthEntryFilter.expenditure]: activity logs only.
  Future<Set<String>> getDatesWithEntriesInMonth(
    int year,
    int month, {
    DiaryMonthEntryFilter filter = DiaryMonthEntryFilter.all,
  }) async {
    final db = await database;
    final prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-%';

    final queries = <String>[
      if (filter != DiaryMonthEntryFilter.expenditure) ...[
        'SELECT date FROM DiaryEntry WHERE date LIKE ?',
        'SELECT date FROM WaterLog WHERE date LIKE ? AND amount_ml > 0',
      ],
      if (filter != DiaryMonthEntryFilter.intake)
        'SELECT date FROM ActivityLog WHERE date LIKE ?',
    ];

    final rows = await db.rawQuery(
      queries.join('\nUNION\n'),
      List<String>.filled(queries.length, prefix),
    );
    return rows.map((row) => row['date'] as String).toSet();
  }
}

/// Filters which diary records produce calendar indicator dots for a month.
enum DiaryMonthEntryFilter {
  all,
  intake,
  expenditure,
}
