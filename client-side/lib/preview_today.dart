import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'database/food_database.dart';
import 'database/user_database.dart';
import 'screens/today_screen.dart';
import 'widgets/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  const wipeUserDb = bool.fromEnvironment('WIPE_USER_DB');
  if (wipeUserDb) {
    await _resetDatabasesForTesting();
  }

  await _seedTestFoods();

  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const TodayScreen(),
    ),
  );
}

Future<void> _resetDatabasesForTesting() async {
  await UserDatabase.instance.close();
  await FoodDatabase.instance.close();
  final dbPath = await getDatabasesPath();
  await deleteDatabase(p.join(dbPath, 'app.db'));
  await deleteDatabase(p.join(dbPath, 'food.db'));
  await UserDatabase.instance.database;
}

Future<void> _seedTestFoods() async {
  final db = await FoodDatabase.instance.database;
  final columnsInfo = await db.rawQuery('PRAGMA table_info(Food)');
  final validColumns =
      columnsInfo.map((col) => col['name'] as String).toSet();

  final rawFoods = [
    {
      'id': 1,
      'ean': '',
      'name': 'Jablko',
      'unit': 'g',
      'image_path': '',
      'kcal_per_100': 52.0,
      'protein_g': 0.3,
      'carbs_g': 13.8,
      'sugars_g': 10.4,
      'fat_g': 0.2,
      'saturated_fat_g': 0.0,
      'fibers_g': 2.4,
      'salt_g': 0.0,
      'is_used': 0,
      'is_active': 1,
    },
    {
      'id': 2,
      'ean': '',
      'name': 'Polotučné mléko',
      'unit': 'ml',
      'image_path': '',
      'kcal_per_100': 47.0,
      'protein_g': 3.3,
      'carbs_g': 4.8,
      'sugars_g': 4.8,
      'fat_g': 1.5,
      'saturated_fat_g': 1.0,
      'fibers_g': 0.0,
      'salt_g': 0.13,
      'is_used': 0,
      'is_active': 1,
    },
    {
      'id': 3,
      'ean': '',
      'name': 'Kuřecí miska s quinoou',
      'unit': 'g',
      'image_path': '',
      'kcal_per_100': 528.0,
      'protein_g': 32.0,
      'carbs_g': 54.0,
      'sugars_g': 4.0,
      'fat_g': 19.0,
      'saturated_fat_g': 3.2,
      'fibers_g': 6.0,
      'salt_g': 1.1,
      'is_used': 0,
      'is_active': 1,
    },
    {
      'id': 4,
      'ean': '',
      'name': 'Ovesné vločky',
      'unit': 'g',
      'image_path': '',
      'kcal_per_100': 372.0,
      'protein_g': 13.5,
      'carbs_g': 68.0,
      'sugars_g': 1.0,
      'fat_g': 7.0,
      'saturated_fat_g': 1.2,
      'fibers_g': 10.0,
      'salt_g': 0.01,
      'is_used': 0,
      'is_active': 1,
    },
  ];

  for (final food in rawFoods) {
    final filteredRow = Map<String, dynamic>.fromEntries(
      food.entries.where((e) => validColumns.contains(e.key)),
    );
    await db.insert(
      'Food',
      filteredRow,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}