import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'database/food_database.dart';
import 'main.dart' show MyApp;
import 'services/food_sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  final db = await FoodDatabase.instance.database;
  final syncService = FoodSyncService(db);
  const localSnapshotPath = '/data/local/tmp/snapshot_1.db.gz';

  if (await syncService.getCurrentVersion() < 1 &&
      await File(localSnapshotPath).exists()) {
    await syncService.importFromSnapshot(localSnapshotPath);
  }

  runApp(const MyApp());
}