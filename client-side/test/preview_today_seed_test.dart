import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/daily_summary_snapshot.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/preview_today.dart';
import 'package:calculate/widgets/diary_date_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDbDir;

  setUp(() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    tempDbDir = await Directory.systemTemp.createTemp('preview_seed_test_');
    await databaseFactory.setDatabasesPath(tempDbDir.path);
  });

  tearDown(() async {
    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    if (await tempDbDir.exists()) {
      await tempDbDir.delete(recursive: true);
    }
  });

  test('seedManualTestData seeds Czech catalog, multi-week sparse history, all features, and keeps today empty', () async {
    final refToday = DateTime(2026, 12, 1);
    await seedManualTestData(referenceDate: refToday);

    // 1. Food catalog is expanded with Czech foods; UserProfile and CustomFood are not seeded.
    final foods = await FoodDatabase.instance.getAllFoods();
    expect(foods.length, greaterThanOrEqualTo(25));
    expect(foods.any((f) => f.name == 'Řecký jogurt bílý 0%'), isTrue);
    expect(foods.any((f) => f.ean.isNotEmpty), isTrue);

    expect(await UserDatabase.instance.getUserProfile(), isNull);
    expect(await UserDatabase.instance.searchCustomFoodsByName(''), isEmpty);

    // 2. Today stays completely empty always.
    final todayKey = DiaryDateUtils.formatDateKey(refToday);
    final todaySummary = await DailySummarySnapshot.loadForDate(
      userDb: UserDatabase.instance,
      dateKey: todayKey,
    );
    expect(todaySummary.diaryEntries, isEmpty);
    expect(todaySummary.activityLogs, isEmpty);
    expect(todaySummary.eatenKcal, 0);
    expect(todaySummary.waterLiters, 0);
    expect(todaySummary.otherDrinksLiters, 0);
    expect(todaySummary.activityKcal, 0);

    // 3. Yesterday exercises every meal type, fluid & non-fluid drinks,
    //    pure water, and both catalog & custom activities.
    final yesterdayKey = DiaryDateUtils.formatDateKey(
      DateTime(refToday.year, refToday.month, refToday.day - 1),
    );
    final yesterdaySummary = await DailySummarySnapshot.loadForDate(
      userDb: UserDatabase.instance,
      dateKey: yesterdayKey,
    );
    final mealTypes =
        yesterdaySummary.diaryEntries.map((e) => e.mealType).toSet();
    expect(mealTypes, containsAll(DiaryEntry.allowedMealTypes));
    expect(
      yesterdaySummary.diaryEntries.every((e) => e.customFoodId == null && e.foodId > 0),
      isTrue,
    );
    expect(
      yesterdaySummary.diaryEntries.any((e) => e.isFluidIntake),
      isTrue,
    );
    expect(
      yesterdaySummary.diaryEntries.any((e) => !e.isFluidIntake && e.unit == 'ml'),
      isTrue,
    );
    expect(yesterdaySummary.waterLiters, greaterThan(0));
    expect(yesterdaySummary.otherDrinksLiters, greaterThan(0));
    expect(
      yesterdaySummary.activityLogs.any((a) => !a.isCustomActivity),
      isTrue,
    );
    expect(
      yesterdaySummary.activityLogs.any((a) => a.isCustomActivity),
      isTrue,
    );

    // 4. Multi-week span (back > 3 weeks) + natural empty gap days.
    final threeWeeksAgoKey = DiaryDateUtils.formatDateKey(
      DateTime(refToday.year, refToday.month, refToday.day - 24),
    );
    final threeWeeksAgoSummary = await DailySummarySnapshot.loadForDate(
      userDb: UserDatabase.instance,
      dateKey: threeWeeksAgoKey,
    );
    expect(threeWeeksAgoSummary.diaryEntries, isNotEmpty);
    expect(threeWeeksAgoSummary.activityLogs, isNotEmpty);

    for (final gapDaysAgo in const [3, 6, 10, 14, 17, 20, 22, 23]) {
      final gapKey = DiaryDateUtils.formatDateKey(
        DateTime(refToday.year, refToday.month, refToday.day - gapDaysAgo),
      );
      final gapSummary = await DailySummarySnapshot.loadForDate(
        userDb: UserDatabase.instance,
        dateKey: gapKey,
      );
      expect(gapSummary.diaryEntries, isEmpty, reason: 'Expected no food -$gapDaysAgo d');
      expect(gapSummary.activityLogs, isEmpty, reason: 'Expected no activity -$gapDaysAgo d');
      expect(gapSummary.waterLiters, 0, reason: 'Expected no water -$gapDaysAgo d');
      expect(gapSummary.otherDrinksLiters, 0);
    }

    // 5. Re-running without reset does not duplicate entries.
    final countBefore = yesterdaySummary.diaryEntries.length;
    await seedManualTestData(referenceDate: refToday);
    final afterSecondSeed = await UserDatabase.instance.getDiaryEntriesByDate(yesterdayKey);
    expect(afterSecondSeed.length, countBefore);
  });
}
