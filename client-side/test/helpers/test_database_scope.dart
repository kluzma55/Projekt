import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Gives one test case its own database directory.
///
/// The application database classes are singletons and use the fixed file
/// names `app.db` and `food.db`. A unique directory keeps those names local to
/// one test case, so parallel Flutter test isolates cannot delete or lock one
/// another's files.
class TestDatabaseScope {
  TestDatabaseScope(this.prefix);

  final String prefix;
  late Directory directory;

  Future<void> setUp() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    directory = await Directory.systemTemp.createTemp(prefix);
    await databaseFactory.setDatabasesPath(directory.path);
  }

  Future<void> tearDown() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
  }
}
