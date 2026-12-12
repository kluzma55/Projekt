import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/activity.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/custom_meal.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/food.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/models/tables/water_log.dart';
import 'package:calculate/screens/custom_food_screen.dart';
import 'package:calculate/screens/custom_items_screen.dart';
import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/action_row_button.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/daily_progress_rings.dart';
import 'package:calculate/widgets/daily_summary_card.dart';
import 'package:calculate/widgets/diary_entry_section_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeUserDatabase implements UserDatabase {
  final Map<String, double> pureWaterByDate = {};
  final List<DiaryEntry> diaryEntries = [];
  final List<ActivityLog> activityLogs = [];
  final Map<int, CustomFood> customFoods = {};
  final Map<int, CustomMeal> customMeals = {};
  final List<Activity> activities = [
    Activity(id: 1, name: 'Běh', kcalPerHourPerKg: 10.0, hasDistance: true),
    Activity(
      id: 2,
      name: 'Posilovna / silový trénink',
      kcalPerHourPerKg: 5.0,
      hasDistance: false,
    ),
  ];
  UserProfile? profile;

  @override
  Future<double> adjustPureWater({
    required String date,
    required double deltaMl,
  }) async {
    final current = pureWaterByDate[date] ?? 0.0;
    final next = (current + deltaMl).clamp(0.0, double.infinity);
    if (next <= 0) {
      pureWaterByDate.remove(date);
      return 0.0;
    }
    pureWaterByDate[date] = next;
    return next;
  }

  @override
  Future<({double pureWaterMl, double otherDrinksMl})>
      getHydrationSummaryByDate(String date) async {
    final pure = pureWaterByDate[date] ?? 0.0;
    final other = diaryEntries
        .where((e) => e.date == date && e.isFluidIntake)
        .fold<double>(0.0, (sum, e) => sum + e.amount);
    return (pureWaterMl: pure, otherDrinksMl: other);
  }

  @override
  Future<List<DiaryEntry>> getDiaryEntriesByDate(String date) async =>
      diaryEntries.where((e) => e.date == date).toList();

  @override
  Future<List<DiaryEntry>> getDiaryEntriesInRange(
    String startDate,
    String endDate,
  ) async =>
      diaryEntries
          .where(
            (e) => e.date.compareTo(startDate) >= 0 && e.date.compareTo(endDate) <= 0,
          )
          .toList();

  @override
  Future<List<ActivityLog>> getActivityLogsByDate(String date) async =>
      activityLogs.where((a) => a.date == date).toList();

  @override
  Future<double> getTotalBurnedKcalByDate(String date) async => activityLogs
      .where((a) => a.date == date)
      .fold<double>(0.0, (sum, a) => sum + a.burnedKcal);

  @override
  Future<List<Activity>> getAllActivities() async => activities;

  @override
  Future<UserProfile?> getUserProfile() async => profile;

  @override
  Future<CustomFood?> getCustomFoodById(int id) async => customFoods[id];

  @override
  Future<List<CustomFood>> getAllCustomFoods() async =>
      customFoods.values.toList();

  @override
  Future<List<CustomMeal>> getAllCustomMeals() async =>
      customMeals.values.toList();

  @override
  Future<CustomMeal?> getCustomMealById(int id) async => customMeals[id];

  @override
  Future<int> insertCustomFood(CustomFood food) async {
    food.validate();
    final id = customFoods.length + 100;
    customFoods[id] = food.copyWith(id: id);
    return id;
  }

  @override
  Future<int> insertActivityLog(ActivityLog log) async {
    final inserted = log.copyWith(id: activityLogs.length + 1);
    activityLogs.add(inserted);
    return inserted.id!;
  }

  @override
  Future<int> deleteDiaryEntry(int id) async {
    final before = diaryEntries.length;
    diaryEntries.removeWhere((e) => e.id == id);
    return before - diaryEntries.length;
  }

  @override
  Future<int> deleteActivityLog(int id) async {
    final before = activityLogs.length;
    activityLogs.removeWhere((a) => a.id == id);
    return before - activityLogs.length;
  }

  @override
  Future<int> updateDiaryEntry(DiaryEntry entry) async {
    final idx = diaryEntries.indexWhere((e) => e.id == entry.id);
    if (idx == -1) return 0;
    diaryEntries[idx] = entry;
    return 1;
  }

  @override
  Future<int> updateActivityLog(ActivityLog log) async {
    final idx = activityLogs.indexWhere((a) => a.id == log.id);
    if (idx == -1) return 0;
    activityLogs[idx] = log;
    return 1;
  }

  @override
  Future<Set<String>> getDatesWithEntriesInMonth(
    int year,
    int month, {
    DiaryMonthEntryFilter filter = DiaryMonthEntryFilter.all,
  }) async {
    final prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    final result = <String>{};
    if (filter != DiaryMonthEntryFilter.expenditure) {
      for (final e in diaryEntries) {
        if (e.date.startsWith(prefix)) result.add(e.date);
      }
      for (final entry in pureWaterByDate.entries) {
        if (entry.key.startsWith(prefix) && entry.value > 0) {
          result.add(entry.key);
        }
      }
    }
    if (filter != DiaryMonthEntryFilter.intake) {
      for (final a in activityLogs) {
        if (a.date.startsWith(prefix)) result.add(a.date);
      }
    }
    return result;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFoodDatabase implements FoodDatabase {
  final Map<int, Food> foods = {};

  @override
  Future<Food?> getFoodById(int id) async => foods[id];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFoodSearchService extends FoodSearchService {
  final List<FoodSearchResult> items;
  _FakeFoodSearchService(this.items);

  @override
  Future<List<FoodSearchResult>> searchByName(
    String query, {
    int? limit,
  }) async {
    final trimmed = query.trim().toLowerCase();
    return items
        .where((item) => item.name.toLowerCase().contains(trimmed))
        .toList();
  }
}

class _FakeDiaryEntryService extends DiaryEntryService {
  final _FakeUserDatabase fakeDb;
  _FakeDiaryEntryService(this.fakeDb);

  @override
  UserDatabase get userDatabase => fakeDb;

  @override
  Future<DiaryEntryValidationResult> saveEntry({
    required FoodSearchResult? selectedFood,
    required String amountText,
    required String mealType,
    required String date,
    bool isFluidIntake = false,
  }) async {
    final validation = validate(
      selectedFood: selectedFood,
      amountText: amountText,
      mealType: mealType,
      date: date,
      isFluidIntake: isFluidIntake,
    );
    if (!validation.isValid) return validation;
    final entry = validation.entry!.copyWith(id: fakeDb.diaryEntries.length + 1);
    fakeDb.diaryEntries.add(entry);
    return DiaryEntryValidationResult(entry: entry, errors: const []);
  }

  @override
  Future<DiaryEntryValidationResult> updateEntry({
    required DiaryEntry existingEntry,
    required FoodSearchResult selectedFood,
    required String amountText,
    required String mealType,
    bool isFluidIntake = false,
  }) async {
    final validation = validate(
      selectedFood: selectedFood.isActive
          ? selectedFood
          : FoodSearchResult(
              id: selectedFood.id,
              name: selectedFood.name,
              source: selectedFood.source,
              kcalPer100: selectedFood.kcalPer100,
              proteinPer100: selectedFood.proteinPer100,
              carbsPer100: selectedFood.carbsPer100,
              fatPer100: selectedFood.fatPer100,
              unit: selectedFood.unit,
              isActive: true,
            ),
      amountText: amountText,
      mealType: mealType,
      date: existingEntry.date,
      isFluidIntake: isFluidIntake,
    );
    if (!validation.isValid || validation.entry == null) return validation;
    final updated = validation.entry!.copyWith(
      id: existingEntry.id,
      foodId: existingEntry.foodId,
      customFoodId: existingEntry.customFoodId,
      mealId: existingEntry.mealId,
      foodName: existingEntry.foodName,
      unit: existingEntry.unit,
      date: existingEntry.date,
    );
    await fakeDb.updateDiaryEntry(updated);
    return DiaryEntryValidationResult(entry: updated, errors: const []);
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final fixedToday = DateTime(2026, 10, 29);

  late _FakeUserDatabase fakeDb;
  late _FakeFoodDatabase fakeFoodDb;
  late _FakeFoodSearchService fakeSearch;
  late _FakeDiaryEntryService fakeDiaryService;

  setUp(() {
    fakeDb = _FakeUserDatabase();
    fakeFoodDb = _FakeFoodDatabase();
    fakeSearch = _FakeFoodSearchService(const [
      FoodSearchResult(
        id: 1,
        name: 'Jablko',
        source: FoodSource.catalog,
        kcalPer100: 52,
        proteinPer100: 0.3,
        carbsPer100: 13.8,
        fatPer100: 0.2,
        unit: 'g',
      ),
      FoodSearchResult(
        id: 2,
        name: 'Polotučné mléko',
        source: FoodSource.catalog,
        kcalPer100: 47,
        proteinPer100: 3.3,
        carbsPer100: 4.8,
        fatPer100: 1.5,
        unit: 'ml',
      ),
    ]);
    fakeDiaryService = _FakeDiaryEntryService(fakeDb);

    fakeFoodDb.foods[1] = Food(
      id: 1,
      name: 'Jablko',
      unit: 'g',
      kcalPer100: 52,
      proteinG: 0.3,
      carbsG: 13.8,
      sugarsG: 10.4,
      fatG: 0.2,
      saturatedFatG: 0,
      fibersG: 2.4,
      saltG: 0,
    );
    fakeFoodDb.foods[2] = Food(
      id: 2,
      name: 'Polotučné mléko',
      unit: 'ml',
      kcalPer100: 47,
      proteinG: 3.3,
      carbsG: 4.8,
      sugarsG: 4.8,
      fatG: 1.5,
      saturatedFatG: 1.0,
      fibersG: 0,
      saltG: 0.1,
    );
  });

  void setPhoneSurface(WidgetTester tester, {Size size = const Size(412, 915)}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  Widget createDiaryApp({DateTime? initialDate}) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: DiaryMainScreen(
        userDatabase: fakeDb,
        foodDatabase: fakeFoodDb,
        foodSearchService: fakeSearch,
        diaryEntryService: fakeDiaryService,
        initialDate: initialDate,
        currentDateProvider: () => fixedToday,
      ),
    );
  }

  testWidgets('Deník načítá správný den přes přelom měsíce i roku', (
    tester,
  ) async {
    setPhoneSurface(tester);
    final dates = {
      '2025-11-30': 'Listopadový oběd',
      '2025-12-01': 'Prosincová snídaně',
      '2025-12-31': 'Silvestrovská večeře',
      '2026-01-01': 'Novoroční snídaně',
    };
    for (final entry in dates.entries) {
      fakeDb.diaryEntries.add(
        DiaryEntry(
          foodId: 0,
          foodName: entry.value,
          amount: 100,
          kcal: 100,
          proteinG: 0,
          carbsG: 0,
          fatG: 0,
          mealType: DiaryEntry.breakfast,
          date: entry.key,
        ),
      );
    }

    void expectDay(String date) {
      for (final entry in dates.entries) {
        expect(
          find.text(entry.value),
          entry.key == date ? findsOneWidget : findsNothing,
        );
      }
    }

    for (final (before, after) in [
      ('2025-11-30', '2025-12-01'),
      ('2025-12-31', '2026-01-01'),
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(
        createDiaryApp(initialDate: DateTime.parse(before)),
      );
      await tester.pumpAndSettle();
      expectDay(before);
      await tester.tap(find.byKey(const ValueKey('diary_next_day_button')));
      await tester.pumpAndSettle();
      expectDay(after);
      await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
      await tester.pumpAndSettle();
      expectDay(before);
    }
  });

  testWidgets('TodayScreen načte celý den z izolované app.db', (tester) async {
    setPhoneSurface(tester);
    const date = '2026-01-01';
    final db = UserDatabase.instance;
    final directory = (await tester.runAsync(() async {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      await db.close();
      final dir = await Directory.systemTemp.createTemp('today_real_db_');
      await databaseFactory.setDatabasesPath(dir.path);
      return dir;
    }))!;
    addTearDown(() async {
      await db.close();
      await directory.delete(recursive: true);
    });
    await tester.runAsync(() async {
      await db.insertUserProfile(
        UserProfile(
          name: 'Test',
          weightKg: 80,
          heightCm: 180,
          age: 30,
          gender: 'M',
          dailyKcalGoal: 2200,
          dailyKcalExpenditureGoal: 2600,
          dailyProteinGoal: 150,
          dailyCarbsGoal: 250,
          dailyFatGoal: 70,
          dailyWaterGoalMl: 2500,
        ),
      );
      await db.insertDiaryEntry(
        DiaryEntry(
          foodId: 0,
          foodName: 'Oběd',
          amount: 100,
          kcal: 480,
          proteinG: 32,
          carbsG: 55,
          fatG: 14,
          date: date,
        ),
      );
      await db.adjustPureWater(date: date, deltaMl: 650);
      await db.insertActivityLog(
        ActivityLog(
          activityName: 'Plavání',
          durationMinutes: 45,
          burnedKcal: 389,
          date: date,
        ),
      );
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TodayScreen(userDatabase: db, selectedDate: DateTime.parse(date)),
      ),
    );
    final loaded = find.byWidgetPredicate(
      (widget) => widget is DailySummaryCard && widget.eatenKcal == 480,
    );
    for (
      var attempt = 0;
      attempt < 100 && loaded.evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(loaded, findsOneWidget);
    final card = tester.widget<DailySummaryCard>(loaded);
    expect(card.goalIntakeKcal, 2200);
    expect(card.proteinGrams, 32);
    expect(card.carbsGrams, 55);
    expect(card.fatGrams, 14);
    expect(card.waterLiters, 0.65);
    expect(card.goalLiters, 2.5);
    expect(card.basalKcal, 1780);
    expect(card.activityKcal, 389);
    expect(card.goalExpenditureKcal, 2600);
    for (final label in ['Zapsat jídlo', 'Zapsat aktivitu', 'Dnes', 'Deník']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'DiaryMainScreen defaults to today, blocks future days, shows disabled >>| on today, uses short weekdays without layout jump, and switches days via arrows and >>|',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.addAll([
      DiaryEntry(
        id: 1,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 2,
        foodId: 2,
        foodName: 'Polotučné mléko',
        amount: 250,
        kcal: 118,
        proteinG: 8.3,
        carbsG: 12.0,
        fatG: 3.8,
        isFluidIntake: true,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-28',
      ),
    ]);

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Default date is today (2026-10-29 -> Čt 29. října), current year hidden,
    // date button vertically centered between arrows, and visible but disabled
    // >>| jump-to-today button.
    expect(find.text('Deník'), findsOneWidget);
    expect(find.text('Čt 29. října'), findsOneWidget);
    expect(find.text('2026'), findsNothing);
    expect(find.text('2026 · Dnes'), findsNothing);
    expect(find.text('Zpět na dnešek'), findsNothing);
    expect(find.text('Jablko'), findsOneWidget);
    expect(find.text('Polotučné mléko'), findsNothing);

    final prevBtnCenterY =
        tester.getCenter(find.byKey(const ValueKey('diary_prev_day_button'))).dy;
    final nextBtnCenterY =
        tester.getCenter(find.byKey(const ValueKey('diary_next_day_button'))).dy;
    final dateBtnCenterY =
        tester.getCenter(find.byKey(const ValueKey('diary_calendar_button'))).dy;
    expect(dateBtnCenterY, closeTo(prevBtnCenterY, 0.5));
    expect(dateBtnCenterY, closeTo(nextBtnCenterY, 0.5));

    final initialCardTop = tester.getTopLeft(find.byType(DailySummaryCard)).dy;
    final initialPillTop =
        tester.getTopLeft(find.byType(AppCompactActionPill).first).dy;

    final todayJumpBtn = find.byKey(const ValueKey('diary_back_to_today_button'));
    expect(todayJumpBtn, findsOneWidget);
    expect(tester.widget<InkWell>(todayJumpBtn).onTap, isNull);

    // Tapping next-day arrow or >>| on today must NOT navigate away.
    await tester.tap(find.byKey(const ValueKey('diary_next_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Čt 29. října'), findsOneWidget);

    await tester.tap(todayJumpBtn);
    await tester.pumpAndSettle();
    expect(find.text('Čt 29. října'), findsOneWidget);

    // Navigate back 1 day -> yesterday (St 28. října), >>| becomes enabled and layout does not jump.
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('St 28. října'), findsOneWidget);
    expect(find.text('2026'), findsNothing);
    expect(find.text('Zpět na dnešek'), findsNothing);
    expect(tester.widget<InkWell>(todayJumpBtn).onTap, isNotNull);
    expect(find.text('Polotučné mléko'), findsOneWidget);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('Jablko'), findsNothing);
    expect(
      tester.getTopLeft(find.byType(DailySummaryCard)).dy,
      initialCardTop,
    );
    expect(
      tester.getTopLeft(find.byType(AppCompactActionPill).first).dy,
      initialPillTop,
    );

    // Navigate back through Út, Po, Ne, So, Pá -> header & content never jump vertically.
    for (final expectedLabel in [
      'Út 27. října',
      'Po 26. října',
      'Ne 25. října',
      'So 24. října',
      'Pá 23. října',
    ]) {
      await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
      await tester.pumpAndSettle();
      expect(find.text(expectedLabel), findsOneWidget);
      expect(find.text('Žádné záznamy jídla'), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(DailySummaryCard)).dy,
        initialCardTop,
      );
      expect(
        tester.getTopLeft(find.byType(AppCompactActionPill).first).dy,
        initialPillTop,
      );
    }

    // >>| button jumps back to today and disables itself again.
    await tester.tap(todayJumpBtn);
    await tester.pumpAndSettle();
    expect(find.text('Čt 29. října'), findsOneWidget);
    expect(find.text('Jablko'), findsOneWidget);
    expect(tester.widget<InkWell>(todayJumpBtn).onTap, isNull);
    expect(
      tester.getTopLeft(find.byType(DailySummaryCard)).dy,
      initialCardTop,
    );
  });

  testWidgets(
      'Calendar picker shows entry dots, prevents future day selection, and switches to chosen day',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 1,
        foodId: 0,
        foodName: 'Ovesné vločky',
        amount: 50,
        kcal: 180,
        proteinG: 6.8,
        carbsG: 30.0,
        fatG: 3.5,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-28',
      ),
    );

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Open calendar modal.
    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();

    expect(find.text('Vybrat den'), findsOneWidget);
    expect(find.text('Říjen 2026'), findsOneWidget);
    expect(find.text('Dnes · 29. 10.'), findsOneWidget);
    expect(find.text('Zobrazit 29. října'), findsOneWidget);

    // Day 28 has an entry dot (green), while day 27 does not (transparent).
    final dotOn28 = find.descendant(
      of: find.byKey(const ValueKey('calendar_day_28')),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
            (w.decoration! as BoxDecoration).color == AppColors.green &&
            w.constraints?.maxWidth == 4,
      ),
    );
    final dotOn27 = find.descendant(
      of: find.byKey(const ValueKey('calendar_day_27')),
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
            (w.decoration! as BoxDecoration).color == AppColors.green &&
            w.constraints?.maxWidth == 4,
      ),
    );
    expect(dotOn28, findsOneWidget);
    expect(dotOn27, findsNothing);

    // Day numbers sit centered inside their 1:1 circle even when an entry dot is present.
    final circle28Rect =
        tester.getRect(find.byKey(const ValueKey('calendar_day_28')));
    final text28Rect = tester.getRect(
      find.descendant(
        of: find.byKey(const ValueKey('calendar_day_28')),
        matching: find.text('28'),
      ),
    );
    expect(circle28Rect.width, closeTo(circle28Rect.height, 0.5));
    expect(text28Rect.center.dx, closeTo(circle28Rect.center.dx, 1.0));
    expect(text28Rect.center.dy, closeTo(circle28Rect.center.dy, 1.0));

    // Future day 30 cannot be selected.
    await tester.tap(find.byKey(const ValueKey('calendar_day_30')));
    await tester.pumpAndSettle();
    expect(find.text('Zobrazit 29. října'), findsOneWidget);

    // Next month arrow is disabled on current month.
    await tester.tap(find.byKey(const ValueKey('calendar_next_month_button')));
    await tester.pumpAndSettle();
    expect(find.text('Říjen 2026'), findsOneWidget);

    // Previous month navigates to September and back to October.
    await tester.tap(find.byKey(const ValueKey('calendar_prev_month_button')));
    await tester.pumpAndSettle();
    expect(find.text('Září 2026'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar_next_month_button')));
    await tester.pumpAndSettle();
    expect(find.text('Říjen 2026'), findsOneWidget);

    // Select past day 28 -> CTA updates -> confirm switches screen to Oct 28.
    await tester.tap(find.byKey(const ValueKey('calendar_day_28')));
    await tester.pumpAndSettle();
    expect(find.text('Zobrazit 28. října'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar_confirm_button')));
    await tester.pumpAndSettle();

    expect(find.text('Vybrat den'), findsNothing);
    expect(find.text('St 28. října'), findsOneWidget);
    expect(find.text('Ovesné vločky'), findsOneWidget);
    expect(find.text('Snídaně'), findsOneWidget);
  });

  testWidgets(
      'Switching summary card between Intake and Expenditure switches pills, records, and empty states; sticky headers pin during entry scroll',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.addAll([
      DiaryEntry(
        id: 1,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 2,
        foodId: 0,
        foodName: 'Kuřecí prsa',
        amount: 150,
        kcal: 248,
        proteinG: 46,
        carbsG: 0,
        fatG: 5,
        mealType: DiaryEntry.lunch,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 3,
        foodId: 0,
        foodName: 'Rýže',
        amount: 200,
        kcal: 260,
        proteinG: 5,
        carbsG: 56,
        fatG: 1,
        mealType: DiaryEntry.lunch,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 4,
        foodId: 0,
        foodName: 'Okurka',
        amount: 120,
        kcal: 19,
        proteinG: 1,
        carbsG: 3,
        fatG: 0,
        mealType: DiaryEntry.lunch,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 5,
        foodId: 0,
        foodName: 'Cottage',
        amount: 150,
        kcal: 147,
        proteinG: 18,
        carbsG: 4,
        fatG: 6,
        mealType: DiaryEntry.dinner,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 6,
        foodId: 0,
        foodName: 'Chléb',
        amount: 50,
        kcal: 120,
        proteinG: 4,
        carbsG: 24,
        fatG: 1,
        mealType: DiaryEntry.dinner,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 7,
        foodId: 0,
        foodName: 'Mandle',
        amount: 20,
        kcal: 120,
        proteinG: 4,
        carbsG: 2,
        fatG: 10,
        mealType: DiaryEntry.other,
        date: '2026-10-29',
      ),
    ]);
    fakeDb.activityLogs.add(
      ActivityLog(
        id: 1,
        activityId: 1,
        activityName: 'Běh',
        durationMinutes: 30,
        distanceKm: 5.0,
        burnedKcal: 180,
        date: '2026-10-29',
      ),
    );

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Intake view (Food) with text-only pills.
    expect(find.byType(IntakeRingsWidget), findsOneWidget);
    expect(find.text('Pitný režim'), findsOneWidget);
    expect(find.text('Zapsat jídlo'), findsOneWidget);
    expect(find.text('Vytvořit jídlo'), findsOneWidget);
    final customFoodPill = tester.widget<AppCompactActionPill>(
      find.ancestor(
        of: find.text('Vytvořit jídlo'),
        matching: find.byType(AppCompactActionPill),
      ),
    );
    expect(customFoodPill.backgroundColor, AppColors.customFoodSoftRose);
    expect(
      customFoodPill.borderColor,
      AppColors.macroProtein.withValues(alpha: 0.45),
    );
    expect(find.text('±'), findsNothing);
    expect(find.text('Zapsat aktivitu'), findsNothing);
    expect(find.text('Zapsat aktivity'), findsNothing);
    expect(find.text('Snídaně'), findsOneWidget);
    expect(find.text('Jablko'), findsOneWidget);
    expect(find.text('Běh'), findsNothing);

    // Macro progress bars use the redesigned macro colors.
    final macroBars = tester
        .widgetList<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        )
        .toList();
    expect(macroBars, hasLength(3));
    expect(
      (macroBars[0].valueColor! as AlwaysStoppedAnimation<Color>).value,
      AppColors.macroProtein,
    );
    expect(
      (macroBars[1].valueColor! as AlwaysStoppedAnimation<Color>).value,
      AppColors.macroCarbs,
    );
    expect(
      (macroBars[2].valueColor! as AlwaysStoppedAnimation<Color>).value,
      AppColors.macroFat,
    );

    // Scrolling the entry list keeps top summary pinned and pins sticky section header.
    final cardTopBeforeScroll =
        tester.getTopLeft(find.byType(DailySummaryCard)).dy;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byType(DailySummaryCard)).dy,
      cardTopBeforeScroll,
    );
    expect(find.text('Oběd'), findsOneWidget);

    // Swipe summary card to Expenditure view (Activities); card height and pill position stay aligned.
    final intakeCardHeight = tester.getSize(find.byType(DailySummaryCard)).height;
    final intakePillTop =
        tester.getTopLeft(find.byType(AppCompactActionPill).first).dy;

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.byType(ExpenditureRingWidget), findsOneWidget);
    expect(find.text('Zapsat aktivitu'), findsOneWidget);
    expect(find.text('Zapsat aktivity'), findsNothing);
    expect(find.text('Pitný režim'), findsNothing);
    expect(find.text('Zapsat jídlo'), findsNothing);
    expect(find.text('Vytvořit jídlo'), findsNothing);
    expect(tester.getSize(find.byType(DailySummaryCard)).height, intakeCardHeight);
    expect(
      tester.getTopLeft(find.byType(AppCompactActionPill).first).dy,
      intakePillTop,
    );
    expect(find.text('Aktivity'), findsAtLeastNWidgets(1));
    expect(find.text('Běh'), findsOneWidget);
    expect(find.text('30 min · 5 km'), findsOneWidget);
    expect(find.text('Jablko'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('diary_activities_section')),
        matching: find.byIcon(Icons.directions_run),
      ),
      findsNothing,
    );

    // Basal metabolism explanation is hidden behind the (i) icon and opens on tap.
    const basalExplanation =
        'Bazální metabolismus je počítán podle hmotnosti, výšky, '
        'pohlaví a věku. Tyto metriky můžete změnit v profilu.';
    expect(find.text(basalExplanation), findsNothing);
    await tester.tap(find.byKey(const ValueKey('basal_metabolism_info_button')));
    await tester.pumpAndSettle();
    expect(find.text(basalExplanation), findsOneWidget);
    await tester.tap(find.text('Rozumím'));
    await tester.pumpAndSettle();
    expect(find.text(basalExplanation), findsNothing);

    // Switch to a day with no entries -> activity empty state is shown at the same vertical offset across views.
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Žádné záznamy aktivit'), findsOneWidget);
    final emptyActivityTop =
        tester.getTopLeft(find.byType(DiaryEmptyStateCard)).dy;

    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Žádné záznamy jídla'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byType(DiaryEmptyStateCard)).dy,
      emptyActivityTop,
    );
  });

  testWidgets(
      'Adding water, food, and activities from DiaryMainScreen targets selected past date and shows selected date in header pill',
      (tester) async {
    setPhoneSurface(tester);
    final pastDate = DateTime(2026, 10, 28);

    await tester.pumpWidget(createDiaryApp(initialDate: pastDate));
    await tester.pumpAndSettle();

    expect(find.text('St 28. října'), findsOneWidget);

    // 1. Add water (250 ml) for 2026-10-28.
    await tester.tap(find.text('Pitný režim'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_preset_250')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('water_add_button')));
    await tester.pumpAndSettle();

    expect(fakeDb.pureWaterByDate['2026-10-28'], 250.0);
    expect(fakeDb.pureWaterByDate['2026-10-29'], isNull);
    expect(find.text('voda 250 ml'), findsOneWidget);

    // 2. Add food -> verify header date pill in FoodDetailScreen -> saves to 2026-10-28.
    await tester.tap(find.text('Zapsat jídlo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Jablko');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jablko').last);
    await tester.pumpAndSettle();

    // FoodDetailScreen date pill must display 28. říj 2026 (NOT today).
    expect(find.text('Zápis jídla'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Jídlo bylo zapsáno do deníku.'), findsNothing);
    expect(find.text('St 28. října'), findsOneWidget);
    expect(fakeDb.diaryEntries.length, 1);
    expect(fakeDb.diaryEntries.first.date, '2026-10-28');
    expect(find.text('Jablko'), findsOneWidget);

    // 3. Switch to Activities card, add catalog activity via "Zapsat aktivitu" pill -> verify date pill -> saves to 2026-10-28.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Zapsat aktivitu'));
    await tester.pumpAndSettle();

    // CatalogActivityScreen opens with 28. říj 2026 date pill.
    expect(find.text('Vyhledat aktivitu'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Běh');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Běh').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Aktivita byla zapsána do deníku.'), findsNothing);
    expect(fakeDb.activityLogs.length, 1);
    expect(fakeDb.activityLogs.first.date, '2026-10-28');
    expect(find.text('Běh'), findsOneWidget);

    // 4. Custom activity tab date pill also shows 28. říj 2026.
    await tester.tap(find.text('Zapsat aktivitu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vlastní aktivita'));
    await tester.pumpAndSettle();
    expect(find.text('Název aktivity'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);

    // Back from CustomActivityScreen returns to DiaryMainScreen on 28. října.
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('St 28. října'), findsOneWidget);

    // 5. Opening FoodDetailScreen and tapping back (<) returns one page back
    // to FoodSearchScreen, and back from Search returns to DiaryMainScreen on 28. října.
    await tester.drag(find.byType(PageView), const Offset(300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapsat jídlo'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Jablko');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Jablko').last);
    await tester.pumpAndSettle();
    expect(find.text('28. říj 2026'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('Hledat jídlo'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('St 28. října'), findsOneWidget);

    // 6. Tapping "Vytvořit jídlo" opens CustomItemsScreen and returns cleanly on back.
    await tester.tap(find.text('Vytvořit jídlo'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomItemsScreen), findsOneWidget);
    expect(find.text('Vlastní potravina'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('St 28. října'), findsOneWidget);
  });

  testWidgets('Bottom navigation switches cleanly between TodayScreen and DiaryMainScreen',
      (tester) async {
    setPhoneSurface(tester);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TodayScreen(
          userDatabase: fakeDb,
          selectedDate: fixedToday,
          foodSearchService: fakeSearch,
          diaryEntryService: fakeDiaryService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.byType(DiaryMainScreen), findsNothing);

    await tester.tap(find.text('Deník'));
    await tester.pumpAndSettle();

    expect(find.byType(DiaryMainScreen), findsOneWidget);
    expect(find.byType(TodayScreen), findsNothing);

    await tester.tap(find.text('Dnes'));
    await tester.pumpAndSettle();

    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.byType(DiaryMainScreen), findsNothing);
  });

  testWidgets(
      'DiaryMainScreen and calendar picker scale cleanly on 320x568 with 1.4x font scale',
      (tester) async {
    setPhoneSurface(tester, size: const Size(320, 568));

    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 1,
        foodId: 0,
        foodName: 'Kuřecí miska s quinoou a avokádem',
        amount: 250,
        kcal: 528,
        proteinG: 32,
        carbsG: 54,
        fatG: 19,
        mealType: DiaryEntry.afternoonSnack,
        date: '2026-10-29',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: DiaryMainScreen(
            userDatabase: fakeDb,
            foodDatabase: fakeFoodDb,
            foodSearchService: fakeSearch,
            diaryEntryService: fakeDiaryService,
            currentDateProvider: () => fixedToday,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open calendar picker at 320x568 with 1.4x font scale.
    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();
    expect(find.text('Vybrat den'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar_close_button')));
    await tester.pumpAndSettle();

    // Scroll down to verify the meal header and wrapped long food name scale without overflow.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(find.text('Odpolední svačina'), findsOneWidget);
    expect(find.text('Kuřecí miska s quinoou a avokádem'), findsOneWidget);

    // Ensure the summary card is in view on a short 568px screen, then switch to Expenditure view.
    await tester.ensureVisible(find.byType(PageView));
    await tester.pumpAndSettle();
    final scaledIntakeHeight =
        tester.getSize(find.byType(DailySummaryCard)).height;
    final scaledIntakePillTop =
        tester.getTopLeft(find.byType(AppCompactActionPill).first).dy;

    await tester.drag(find.byType(PageView), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Můj denní výdej'), findsOneWidget);
    expect(
      tester.getSize(find.byType(DailySummaryCard)).height,
      scaledIntakeHeight,
    );
    expect(
      tester.getTopLeft(find.byType(AppCompactActionPill).first).dy,
      scaledIntakePillTop,
    );
  });

  test('UserDatabase.getDatesWithEntriesInMonth returns unique dates across foods, activities, and water',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('diary_month_dots_test_');
    await databaseFactory.setDatabasesPath(tempDir.path);
    addTearDown(() async {
      await UserDatabase.instance.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    await UserDatabase.instance.close();
    final dbFile = File(p.join(tempDir.path, 'app.db'));
    if (await dbFile.exists()) await dbFile.delete();

    final db = UserDatabase.instance;

    await db.insertDiaryEntry(
      DiaryEntry(
        foodId: 0,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-06',
      ),
    );
    await db.insertActivityLog(
      ActivityLog(
        activityName: 'Běh',
        durationMinutes: 30,
        burnedKcal: 250,
        date: '2026-10-14',
      ),
    );
    await db.adjustPureWater(date: '2026-10-20', deltaMl: 250);
    // Zero water row or previous month entry must NOT appear for 2026-10.
    await db.insertWaterLog(WaterLog(amountMl: 0, date: '2026-10-21'));
    await db.insertActivityLog(
      ActivityLog(
        activityName: 'Chůze',
        durationMinutes: 20,
        burnedKcal: 80,
        date: '2026-09-30',
      ),
    );

    final octDates = await db.getDatesWithEntriesInMonth(2026, 10);
    expect(octDates, {'2026-10-06', '2026-10-14', '2026-10-20'});

    final octIntakeDates = await db.getDatesWithEntriesInMonth(
      2026,
      10,
      filter: DiaryMonthEntryFilter.intake,
    );
    expect(octIntakeDates, {'2026-10-06', '2026-10-20'});

    final octExpenditureDates = await db.getDatesWithEntriesInMonth(
      2026,
      10,
      filter: DiaryMonthEntryFilter.expenditure,
    );
    expect(octExpenditureDates, {'2026-10-14'});

    final sepDates = await db.getDatesWithEntriesInMonth(2026, 9);
    expect(sepDates, {'2026-09-30'});
  });

  testWidgets(
      'Calendar dots reflect Intake (food/water) vs Expenditure (activity) tab',
      (tester) async {
    setPhoneSurface(tester);

    // Day 26: food + water only (no activity).
    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 1,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-26',
      ),
    );
    // Day 27: water only (no activity).
    fakeDb.pureWaterByDate['2026-10-27'] = 500;
    // Day 28: activity only (no food/water).
    fakeDb.activityLogs.add(
      ActivityLog(
        id: 1,
        activityId: 1,
        activityName: 'Běh',
        durationMinutes: 30,
        burnedKcal: 250,
        date: '2026-10-28',
      ),
    );

    Finder greenDotOnDay(int day) => find.descendant(
          of: find.byKey(ValueKey('calendar_day_$day')),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).shape == BoxShape.circle &&
                (w.decoration! as BoxDecoration).color == AppColors.green &&
                w.constraints?.maxWidth == 4,
          ),
        );

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Open calendar from Můj denní příjem -> dots on days 26 & 27, not 28.
    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();
    expect(greenDotOnDay(26), findsOneWidget);
    expect(greenDotOnDay(27), findsOneWidget);
    expect(greenDotOnDay(28), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    // Switch to Můj denní výdej and open calendar -> dot on day 28 only.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Můj denní výdej'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();
    expect(greenDotOnDay(26), findsNothing);
    expect(greenDotOnDay(27), findsNothing);
    expect(greenDotOnDay(28), findsOneWidget);
  });

  testWidgets(
      'Partial swipe (< 55%), right swipe, and vertical scroll snap back without deleting; full swipe left deletes food, fluid entry, and activity and recalculates totals',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.addAll([
      DiaryEntry(
        id: 10,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 11,
        foodId: 2,
        foodName: 'Polotučné mléko',
        amount: 250,
        kcal: 118,
        proteinG: 8.3,
        carbsG: 12.0,
        fatG: 3.8,
        isFluidIntake: true,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-29',
      ),
    ]);
    fakeDb.activityLogs.add(
      ActivityLog(
        id: 20,
        activityId: 1,
        activityName: 'Běh',
        durationMinutes: 30,
        distanceKm: 5.0,
        burnedKcal: 300,
        date: '2026-10-29',
      ),
    );

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Initial totals: 52 + 118 = 170 kcal, ostatní 250 ml.
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('170 / 1950 kcal'),
      ),
      findsOneWidget,
    );
    expect(find.text('ostatní 250 ml'), findsOneWidget);

    // Fluid-counted entry renders with fluidEntryBg and droplet icon while solid food uses foodCardBg.
    final appleMaterial = tester.widget<Material>(
      find
          .descendant(
            of: find.byKey(const ValueKey('diary_food_item_10')),
            matching: find.byType(Material),
          )
          .first,
    );
    final milkMaterial = tester.widget<Material>(
      find
          .descendant(
            of: find.byKey(const ValueKey('diary_food_item_11')),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(appleMaterial.color, AppColors.foodCardBg);
    expect(milkMaterial.color, AppColors.fluidEntryBg);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('diary_food_item_11')),
        matching: find.byIcon(Icons.water_drop),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('diary_food_item_10')),
        matching: find.byIcon(Icons.water_drop),
      ),
      findsNothing,
    );
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('diary_food_item_10')),
        matching: find.byIcon(Icons.edit_outlined),
      ),
      findsNothing,
    );

    // 1. Short/partial swipe left (< 55% of ~372px width -> ~-120px) and right swipe must NOT delete.
    final appleDismissible =
        find.byKey(const ValueKey('diary_food_item_10'));
    await tester.ensureVisible(appleDismissible);
    await tester.pumpAndSettle();
    await tester.drag(appleDismissible, const Offset(-120, 0));
    await tester.pumpAndSettle();
    expect(find.text('Jablko'), findsOneWidget);
    expect(fakeDb.diaryEntries.length, 2);

    await tester.drag(appleDismissible, const Offset(300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Jablko'), findsOneWidget);
    expect(fakeDb.diaryEntries.length, 2);

    // 2. Vertical scroll gesture over the entry must NOT delete.
    await tester.drag(appleDismissible, const Offset(0, -180));
    await tester.pumpAndSettle();
    expect(find.text('Jablko'), findsOneWidget);
    expect(fakeDb.diaryEntries.length, 2);

    // 3. Full swipe left (> 55% width) on fluid-checked milk deletes it and updates calories + ostatní fluids.
    final milkDismissible =
        find.byKey(const ValueKey('diary_food_item_11'));
    await tester.ensureVisible(milkDismissible);
    await tester.pumpAndSettle();
    await tester.drag(milkDismissible, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Polotučné mléko'), findsNothing);
    expect(fakeDb.diaryEntries.map((e) => e.id).toList(), [10]);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('52 / 1950 kcal'),
      ),
      findsOneWidget,
    );
    expect(find.text('ostatní 0 ml'), findsOneWidget);

    // 4. Full swipe left on the last remaining food shows empty state and 0 kcal.
    await tester.ensureVisible(appleDismissible);
    await tester.pumpAndSettle();
    await tester.drag(appleDismissible, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Jablko'), findsNothing);
    expect(fakeDb.diaryEntries, isEmpty);
    expect(find.text('Žádné záznamy jídla'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is RichText && w.text.toPlainText().contains('0 / 1950 kcal'),
      ),
      findsOneWidget,
    );

    // 5. Switch to Expenditure view and swipe left on activity -> deletes it and updates burned kcal.
    await tester.ensureVisible(find.byType(PageView));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Běh'), findsOneWidget);
    expect(find.text('300 kcal'), findsAtLeastNWidgets(2));

    final activityDismissible =
        find.byKey(const ValueKey('diary_activity_item_20'));
    await tester.ensureVisible(activityDismissible);
    await tester.pumpAndSettle();
    await tester.drag(activityDismissible, const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.text('Běh'), findsNothing);
    expect(fakeDb.activityLogs, isEmpty);
    expect(find.text('Žádné záznamy aktivit'), findsOneWidget);
    expect(find.text('0 kcal'), findsAtLeastNWidgets(2));
  });

  testWidgets(
      'Swiping left permanently deletes food, linked fluid WaterLog, and activity from real app.db',
      (tester) async {
    setPhoneSurface(tester);

    late Directory tempDir;
    late int milkId;
    late int runId;
    const dateKey = '2026-10-29';

    Future<void> flushRealDbAndAnimations({
      Finder? waitFor,
      Finder? waitUntilAbsent,
    }) async {
      await tester.pump();
      for (int i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
        if (waitFor != null && waitFor.evaluate().isNotEmpty) break;
        if (waitUntilAbsent != null && waitUntilAbsent.evaluate().isEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();
    }

    await tester.runAsync(() async {
      tempDir =
          await Directory.systemTemp.createTemp('diary_real_db_delete_test_');
      await databaseFactory.setDatabasesPath(tempDir.path);
      await FoodDatabase.instance.close();
      await UserDatabase.instance.close();
      final userDbFile = File(p.join(tempDir.path, 'app.db'));
      final foodDbFile = File(p.join(tempDir.path, 'food.db'));
      if (await userDbFile.exists()) await userDbFile.delete();
      if (await foodDbFile.exists()) await foodDbFile.delete();

      final db = UserDatabase.instance;

      // Seed pure water (250 ml), a fluid-checked DiaryEntry (250 ml), and an ActivityLog in app.db.
      await db.adjustPureWater(date: dateKey, deltaMl: 250);
      milkId = await db.insertDiaryEntry(
        DiaryEntry(
          foodId: 0,
          foodName: 'Polotučné mléko',
          amount: 250,
          kcal: 118,
          proteinG: 8.3,
          carbsG: 12.0,
          fatG: 3.8,
          isFluidIntake: true,
          mealType: DiaryEntry.breakfast,
          date: dateKey,
        ),
      );
      runId = await db.insertActivityLog(
        ActivityLog(
          activityName: 'Běh',
          durationMinutes: 30,
          distanceKm: 5.0,
          burnedKcal: 260,
          date: dateKey,
        ),
      );

      expect(await db.getWaterLogByDiaryEntryId(milkId), isNotNull);
    });

    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: DiaryMainScreen(
            currentDateProvider: () => fixedToday,
          ),
        ),
      );
      await flushRealDbAndAnimations(waitFor: find.text('Polotučné mléko'));

      expect(find.text('Polotučné mléko'), findsOneWidget);
      expect(find.text('ostatní 250 ml'), findsOneWidget);

      // Swipe left on Polotučné mléko -> deleted from real app.db + cascades linked WaterLog.
      final milkFinder = find.byKey(ValueKey('diary_food_item_$milkId'));
      await tester.ensureVisible(milkFinder);
      await tester.pumpAndSettle();
      await tester.drag(milkFinder, const Offset(-300, 0));
      await flushRealDbAndAnimations(
        waitUntilAbsent: find.text('Polotučné mléko'),
      );

      expect(find.text('Polotučné mléko'), findsNothing);
      await tester.runAsync(() async {
        final db = UserDatabase.instance;
        expect(await db.getDiaryEntriesByDate(dateKey), isEmpty);
        expect(await db.getWaterLogByDiaryEntryId(milkId), isNull);
        final hydration = await db.getHydrationSummaryByDate(dateKey);
        expect(hydration.pureWaterMl, 250.0);
        expect(hydration.otherDrinksMl, 0.0);
      });

      // Switch to Expenditure view and swipe left on Běh -> deleted from real app.db.
      await tester.ensureVisible(find.byType(PageView));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(PageView), const Offset(-300, 0));
      await tester.pumpAndSettle();

      final runFinder = find.byKey(ValueKey('diary_activity_item_$runId'));
      await tester.ensureVisible(runFinder);
      await tester.pumpAndSettle();
      await tester.drag(runFinder, const Offset(-300, 0));
      await flushRealDbAndAnimations(
        waitUntilAbsent: find.text('Běh'),
      );

      expect(find.text('Běh'), findsNothing);

      // Close and reopen app.db to confirm deletions are persisted on disk.
      await tester.runAsync(() async {
        await UserDatabase.instance.close();
        expect(
          await UserDatabase.instance.getDiaryEntriesByDate(dateKey),
          isEmpty,
        );
        expect(
          await UserDatabase.instance.getActivityLogsByDate(dateKey),
          isEmpty,
        );
        final persistedHydration =
            await UserDatabase.instance.getHydrationSummaryByDate(dateKey);
        expect(persistedHydration.pureWaterMl, 250.0);
        expect(persistedHydration.otherDrinksMl, 0.0);
      });
    } finally {
      await tester.runAsync(() async {
        await FoodDatabase.instance.close();
        await UserDatabase.instance.close();
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    }
  });

  testWidgets(
      'Tapping food and activity entries opens pre-filled edit screens and updates existing records without duplicating',
      (tester) async {
    setPhoneSurface(tester);
    final targetDate = DateTime(2026, 10, 28);

    // Seed an unchecked liquid DiaryEntry (unit: ml, isFluidIntake: false),
    // one catalog ActivityLog, and one custom ActivityLog.
    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 101,
        foodId: 2,
        foodName: 'Polotučné mléko',
        amount: 200,
        unit: 'ml',
        kcal: 94,
        proteinG: 6.6,
        carbsG: 9.6,
        fatG: 3.0,
        isFluidIntake: false,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-28',
      ),
    );
    fakeDb.activityLogs.addAll([
      ActivityLog(
        id: 201,
        activityId: 1,
        activityName: 'Běh',
        durationMinutes: 30,
        distanceKm: 5.0,
        burnedKcal: 300,
        date: '2026-10-28',
      ),
      ActivityLog(
        id: 202,
        activityId: null,
        activityName: 'Plavání (hodinky)',
        durationMinutes: 40,
        burnedKcal: 250,
        date: '2026-10-28',
      ),
    ]);

    await tester.pumpWidget(createDiaryApp(initialDate: targetDate));
    await tester.pumpAndSettle();

    // 1. Tap food row -> opens FoodDetailScreen pre-filled with 200 ml, unchecked fluid, Snídaně, Uložit změny.
    final milkTile = find.text('Polotučné mléko');
    await tester.ensureVisible(milkTile);
    await tester.pumpAndSettle();
    await tester.tap(milkTile);
    await tester.pumpAndSettle();

    expect(find.text('Zápis jídla'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);
    expect(find.text('Uložit změny'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      '200',
    );
    expect(find.text('Započítat do tekutin'), findsOneWidget);
    expect(find.text('Snídaně'), findsOneWidget);

    // Saving unchanged entry returns without notification.
    await tester.tap(find.text('Uložit změny'));
    await tester.pumpAndSettle();
    expect(find.text('Změny byly uloženy.'), findsNothing);
    await tester.ensureVisible(milkTile);
    await tester.pumpAndSettle();
    await tester.tap(milkTile);
    await tester.pumpAndSettle();

    // Edit amount to 400 ml, enable fluid intake, move to Oběd, and save.
    await tester.enterText(find.byType(TextField), '400');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Započítat do tekutin'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Snídaně'));
    await tester.tap(find.text('Snídaně'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oběd'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uložit změny'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Změny byly uloženy.'), findsNothing);
    expect(fakeDb.diaryEntries.length, 1);
    expect(fakeDb.diaryEntries.first.id, 101);
    expect(fakeDb.diaryEntries.first.amount, 400);
    expect(fakeDb.diaryEntries.first.unit, 'ml');
    expect(fakeDb.diaryEntries.first.kcal, closeTo(188, 0.01));
    expect(fakeDb.diaryEntries.first.isFluidIntake, isTrue);
    expect(fakeDb.diaryEntries.first.mealType, DiaryEntry.lunch);
    expect(find.text('Oběd'), findsOneWidget);
    expect(find.text('Snídaně'), findsNothing);
    expect(find.text('400 ml'), findsOneWidget);
    expect(find.text('ostatní 400 ml'), findsOneWidget);

    // 2. Switch to Activities view and edit catalog activity (Běh).
    await tester.ensureVisible(find.byType(PageView));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    final runTile = find.text('Běh');
    await tester.ensureVisible(runTile);
    await tester.pumpAndSettle();
    await tester.tap(runTile);
    await tester.pumpAndSettle();

    expect(find.text('Zápis aktivity'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);
    expect(find.text('Uložit změny'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
      '30',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text,
      '5',
    );

    await tester.enterText(find.byType(TextField).at(0), '60');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uložit změny'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Změny byly uloženy.'), findsNothing);
    expect(fakeDb.activityLogs.length, 2);
    expect(fakeDb.activityLogs.first.id, 201);
    expect(fakeDb.activityLogs.first.durationMinutes, 60);
    expect(find.text('60 min · 5 km'), findsOneWidget);

    // 3. Tap custom activity (Plavání (hodinky)) -> opens CustomActivityScreen pre-filled.
    final customTile = find.text('Plavání (hodinky)');
    await tester.ensureVisible(customTile);
    await tester.pumpAndSettle();
    await tester.tap(customTile);
    await tester.pumpAndSettle();

    expect(find.text('Uložit změny'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
      'Plavání (hodinky)',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text,
      '250',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).at(2)).controller?.text,
      '40',
    );

    // Saving unchanged custom activity returns without notification.
    await tester.tap(find.text('Uložit změny'));
    await tester.pumpAndSettle();
    expect(find.text('Změny byly uloženy.'), findsNothing);
    await tester.ensureVisible(customTile);
    await tester.pumpAndSettle();
    await tester.tap(customTile);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(1), '320');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uložit změny'));
    await tester.pumpAndSettle();

    expect(fakeDb.activityLogs.length, 2);
    expect(fakeDb.activityLogs[1].id, 202);
    expect(fakeDb.activityLogs[1].burnedKcal, 320);
  });

  testWidgets(
      'Tapping food, catalog activity, or custom activity lets user delete entry from edit screen',
      (tester) async {
    setPhoneSurface(tester);
    final targetDate = DateTime(2026, 10, 28);

    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 101,
        foodId: 2,
        foodName: 'Polotučné mléko',
        amount: 200,
        unit: 'ml',
        kcal: 94,
        proteinG: 6.6,
        carbsG: 9.6,
        fatG: 3.0,
        isFluidIntake: true,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-28',
      ),
    );
    fakeDb.activityLogs.addAll([
      ActivityLog(
        id: 201,
        activityId: 1,
        activityName: 'Běh',
        durationMinutes: 30,
        distanceKm: 5.0,
        burnedKcal: 300,
        date: '2026-10-28',
      ),
      ActivityLog(
        id: 202,
        activityId: null,
        activityName: 'Plavání (hodinky)',
        durationMinutes: 40,
        burnedKcal: 250,
        date: '2026-10-28',
      ),
    ]);

    await tester.pumpWidget(createDiaryApp(initialDate: targetDate));
    await tester.pumpAndSettle();

    // 1. Delete food entry via FoodDetailScreen (cancel first, then confirm).
    await tester.ensureVisible(find.text('Polotučné mléko'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Polotučné mléko'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('food_detail_delete_entry_button')));
    await tester.pumpAndSettle();
    expect(find.text('Smazat záznam?'), findsOneWidget);
    await tester.tap(find.text('Zrušit'));
    await tester.pumpAndSettle();
    expect(fakeDb.diaryEntries, hasLength(1));

    await tester.tap(find.byKey(const Key('food_detail_delete_entry_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Smazat'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Záznam byl smazán.'), findsNothing);
    expect(fakeDb.diaryEntries, isEmpty);
    expect(find.text('Polotučné mléko'), findsNothing);

    // 2. Switch to Activities card and delete catalog activity (Běh).
    await tester.ensureVisible(find.byType(PageView));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Běh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Běh'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('catalog_activity_delete_button')));
    await tester.pumpAndSettle();
    expect(find.text('Smazat záznam?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Smazat'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Záznam byl smazán.'), findsNothing);
    expect(fakeDb.activityLogs.map((l) => l.id), [202]);
    expect(find.text('Běh'), findsNothing);

    // 3. Delete custom activity (Plavání (hodinky)).
    await tester.ensureVisible(find.text('Plavání (hodinky)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plavání (hodinky)'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('custom_activity_delete_button')));
    await tester.pumpAndSettle();
    expect(find.text('Smazat záznam?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Smazat'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Záznam byl smazán.'), findsNothing);
    expect(fakeDb.activityLogs, isEmpty);
    expect(find.text('Plavání (hodinky)'), findsNothing);
  });

  test('DiaryEntry stores unit, DiaryEntryService.updateEntry updates existing row & WaterLog, and v4 -> v5 migration adds unit',
      () async {
    final tempDir =
        await Directory.systemTemp.createTemp('diary_v5_unit_edit_test_');
    await databaseFactory.setDatabasesPath(tempDir.path);
    addTearDown(() async {
      await FoodDatabase.instance.close();
      await UserDatabase.instance.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    await FoodDatabase.instance.close();
    await UserDatabase.instance.close();
    final dbPath = p.join(tempDir.path, 'app.db');
    final foodPath = p.join(tempDir.path, 'food.db');
    if (await File(dbPath).exists()) await File(dbPath).delete();
    if (await File(foodPath).exists()) await File(foodPath).delete();

    // Create a v4 app.db without the unit column and insert a fluid + solid DiaryEntry.
    final rawDb = await openDatabase(
      dbPath,
      version: 4,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE UserProfile (
            id INTEGER PRIMARY KEY AUTOINCREMENT, server_user_id INTEGER,
            email TEXT, name TEXT NOT NULL, weight_kg REAL NOT NULL,
            height_cm REAL NOT NULL, age INTEGER NOT NULL, gender TEXT NOT NULL,
            daily_kcal_goal REAL NOT NULL, daily_protein_goal REAL NOT NULL,
            daily_carbs_goal REAL NOT NULL, daily_fat_goal REAL NOT NULL,
            daily_water_goal_ml REAL NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE CustomFood (
            id INTEGER PRIMARY KEY AUTOINCREMENT, ean TEXT NOT NULL DEFAULT '',
            name TEXT NOT NULL, unit TEXT NOT NULL DEFAULT 'g',
            kcal_per_100 REAL NOT NULL, protein_g REAL NOT NULL,
            carbs_g REAL NOT NULL, sugars_g REAL NOT NULL DEFAULT 0,
            fat_g REAL NOT NULL, saturated_fat_g REAL NOT NULL DEFAULT 0,
            fibers_g REAL NOT NULL DEFAULT 0, salt_g REAL NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE CustomMeal (
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            total_portions INTEGER NOT NULL DEFAULT 1
          )
        ''');
        await db.execute('''
          CREATE TABLE CustomMealIngredient (
            id INTEGER PRIMARY KEY AUTOINCREMENT, meal_id INTEGER NOT NULL,
            food_id INTEGER, custom_food_id INTEGER, food_name TEXT NOT NULL,
            amount_grams REAL NOT NULL, kcal REAL NOT NULL,
            protein_g REAL NOT NULL, carbs_g REAL NOT NULL, fat_g REAL NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE DiaryEntry (
            id INTEGER PRIMARY KEY AUTOINCREMENT, food_id INTEGER NOT NULL,
            custom_food_id INTEGER, meal_id INTEGER, food_name TEXT NOT NULL,
            amount REAL NOT NULL, kcal REAL NOT NULL, protein_g REAL NOT NULL,
            carbs_g REAL NOT NULL, sugars_g REAL NOT NULL DEFAULT 0,
            fat_g REAL NOT NULL, saturated_fat_g REAL NOT NULL DEFAULT 0,
            fibers_g REAL NOT NULL DEFAULT 0, salt_g REAL NOT NULL DEFAULT 0,
            is_fluid_intake INTEGER NOT NULL DEFAULT 0,
            meal_type TEXT NOT NULL, date TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE Activity (
            id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
            kcal_per_hour_per_kg REAL NOT NULL, has_distance INTEGER NOT NULL DEFAULT 0
          )
        ''');
        await db.execute('''
          CREATE TABLE ActivityLog (
            id INTEGER PRIMARY KEY AUTOINCREMENT, activity_id INTEGER,
            activity_name TEXT NOT NULL, duration_minutes INTEGER NOT NULL,
            distance_km REAL, burned_kcal REAL NOT NULL, date TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE BodyMeasurement (
            id INTEGER PRIMARY KEY AUTOINCREMENT, date TEXT NOT NULL,
            weight_kg REAL NOT NULL, body_fat_percent REAL, muscle_mass_kg REAL
          )
        ''');
        await db.execute('''
          CREATE TABLE WaterLog (
            id INTEGER PRIMARY KEY AUTOINCREMENT, amount_ml REAL NOT NULL,
            date TEXT NOT NULL, is_pure_water INTEGER NOT NULL DEFAULT 1,
            diary_entry_id INTEGER
          )
        ''');
      },
    );
    await rawDb.insert('DiaryEntry', {
      'food_id': 1,
      'food_name': 'Mléko',
      'amount': 250.0,
      'kcal': 117.5,
      'protein_g': 8.25,
      'carbs_g': 12.0,
      'fat_g': 3.75,
      'is_fluid_intake': 1,
      'meal_type': DiaryEntry.breakfast,
      'date': '2026-10-28',
    });
    await rawDb.close();

    // Reopen via UserDatabase (triggers v4 -> v5 migration).
    final db = UserDatabase.instance;
    final migratedEntries = await db.getDiaryEntriesByDate('2026-10-28');
    expect(migratedEntries.length, 1);
    expect(migratedEntries.first.unit, 'ml');

    // Save an unchecked liquid entry -> unit 'ml' is persisted.
    final service = DiaryEntryService();
    const juice = FoodSearchResult(
      id: 99,
      name: 'Džus',
      source: FoodSource.catalog,
      kcalPer100: 45,
      proteinPer100: 0.5,
      carbsPer100: 10.0,
      fatPer100: 0.1,
      unit: 'ml',
    );
    final saved = await service.saveEntry(
      selectedFood: juice,
      amountText: '200',
      mealType: DiaryEntry.morningSnack,
      date: '2026-10-29',
      isFluidIntake: false,
    );
    expect(saved.isValid, isTrue);
    expect(saved.entry!.unit, 'ml');

    // Update that entry -> same row ID, updated amount, kcal, and synced WaterLog.
    final updated = await service.updateEntry(
      existingEntry: saved.entry!,
      selectedFood: saved.entry!.toFoodSearchResult(),
      amountText: '350',
      mealType: DiaryEntry.lunch,
      isFluidIntake: true,
    );
    expect(updated.isValid, isTrue);
    expect(updated.entry!.id, saved.entry!.id);
    expect(updated.entry!.unit, 'ml');
    expect(updated.entry!.kcal, closeTo(157.5, 0.01));

    final entriesOn29 = await db.getDiaryEntriesByDate('2026-10-29');
    expect(entriesOn29.length, 1);
    expect(entriesOn29.first.amount, 350);
    expect(entriesOn29.first.mealType, DiaryEntry.lunch);
    expect(await db.getOtherDrinksMlByDate('2026-10-29'), 350.0);
  });

  testWidgets(
      'DiaryCollapsibleSectionCard activity row with leadingIcon matches single-line food row height',
      (tester) async {
    setPhoneSurface(tester);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              DiaryCollapsibleSectionCard(
                title: 'Snídaně',
                totalKcalText: '50',
                accentColor: AppColors.green,
                items: [
                  DiaryEntryItemData(
                    dismissKey: const ValueKey('row_food'),
                    title: 'A',
                    subtitle: '1 g',
                    kcalText: '5',
                    kcalColor: AppColors.green,
                    onDismissed: () {},
                  ),
                ],
              ),
              DiaryCollapsibleSectionCard(
                title: 'Aktivity',
                totalKcalText: '50',
                accentColor: AppColors.activityAmber,
                items: [
                  DiaryEntryItemData(
                    dismissKey: const ValueKey('row_activity'),
                    title: 'B',
                    subtitle: '1 m',
                    kcalText: '5',
                    kcalColor: AppColors.activityAmber,
                    leadingIcon: Icons.directions_run,
                    onDismissed: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    final foodHeight = tester.getSize(find.byKey(const ValueKey('row_food'))).height;
    final activityHeight =
        tester.getSize(find.byKey(const ValueKey('row_activity'))).height;
    expect(activityHeight, foodHeight);

    final iconFinder = find.descendant(
      of: find.byKey(const ValueKey('row_activity')),
      matching: find.byIcon(Icons.directions_run),
    );
    final circleContainer = tester.widget<Container>(
      find.ancestor(of: iconFinder, matching: find.byType(Container)).first,
    );
    expect(circleContainer.constraints?.maxWidth, 21);
    expect(circleContainer.constraints?.maxHeight, 21);

    final sectionChevrons =
        tester.widgetList<Icon>(find.byIcon(Icons.keyboard_arrow_down)).toList();
    expect(sectionChevrons, hasLength(2));
    for (final chevron in sectionChevrons) {
      expect(chevron.color, AppColors.green);
      expect(chevron.size, 22);
    }
  });

  testWidgets(
      'Logging custom food from DiaryMainScreen returns to DiaryMainScreen keeping selected date; standalone CustomFoodScreen redirects to DiaryMainScreen on today',
      (tester) async {
    setPhoneSurface(tester);

    // 1. Started from DiaryMainScreen on a past date -> keeps 28. října after saving.
    await tester.pumpWidget(createDiaryApp(initialDate: DateTime(2026, 10, 28)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Vytvořit jídlo'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('custom_food_name_field')),
      'Domácí kaše',
    );
    await tester.enterText(
      find.byKey(const Key('custom_food_kcal_field')),
      '150',
    );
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
    await tester.tap(find.byKey(const Key('custom_food_save_and_log_button')));
    await tester.pumpAndSettle();

    expect(find.text('Zápis jídla'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.byType(DiaryMainScreen), findsOneWidget);
    expect(find.text('St 28. října'), findsOneWidget);
    expect(find.text('Domácí kaše'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Jídlo bylo zapsáno do deníku.'), findsNothing);

    // 2. Started standalone (neither TodayScreen nor DiaryMainScreen) -> redirects to DiaryMainScreen on today.
    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('standalone_custom_food_app'),
        theme: AppTheme.light(),
        home: CustomFoodScreen(
          userDatabase: fakeDb,
          diaryEntryService: fakeDiaryService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('custom_food_name_field')),
      'Domácí jogurt',
    );
    await tester.enterText(
      find.byKey(const Key('custom_food_kcal_field')),
      '90',
    );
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
    await tester.tap(find.byKey(const Key('custom_food_save_and_log_button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '100');
    await tester.pump();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    final todayNow = DateTime.now();
    expect(find.byType(DiaryMainScreen), findsOneWidget);
    expect(find.text('${todayNow.year}'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Jídlo bylo zapsáno do deníku.'), findsNothing);
  });

  testWidgets(
      'Diary entries omit edit pencils, left-align food names, align kcal right edge with category total, and keep basal (i) icon next to label',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 50,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-29',
      ),
    );
    fakeDb.activityLogs.add(
      ActivityLog(
        id: 60,
        activityId: 1,
        activityName: 'Běh',
        durationMinutes: 30,
        distanceKm: 5,
        burnedKcal: 350,
        date: '2026-10-29',
      ),
    );

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Food section: no edit pencil, title left-aligns with section card padding/header,
    // and entry kcal right edge aligns with category kcal right edge.
    final foodRowFinder = find.byKey(const ValueKey('diary_food_item_50'));
    final foodRowRect = tester.getRect(foodRowFinder);
    expect(
      find.descendant(
        of: foodRowFinder,
        matching: find.byIcon(Icons.edit_outlined),
      ),
      findsNothing,
    );

    final foodTitleRect = tester.getRect(find.text('Jablko'));
    expect(foodTitleRect.left - foodRowRect.left, closeTo(10.0, 0.5));

    final breakfastTotalKcalRect = tester.getRect(
      find.descendant(
        of: find.byKey(const ValueKey('diary_food_section_Snídaně')),
        matching: find.byWidgetPredicate((w) => w is Text && w.data == '52 kcal'),
      ),
    );
    final foodEntryKcalRect = tester.getRect(
      find.descendant(
        of: foodRowFinder,
        matching: find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText() == '52 kcal',
        ),
      ),
    );
    expect(foodEntryKcalRect.left, greaterThan(foodTitleRect.right));
    expect(
      foodEntryKcalRect.right,
      closeTo(breakfastTotalKcalRect.right, 1.0),
    );

    // Switch to Expenditure / Activities tab.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    final basalLabelRect = tester.getRect(find.text('Bazální metabolismus'));
    final basalInfoRect = tester.getRect(
      find.byKey(const ValueKey('basal_metabolism_info_button')),
    );
    expect(basalInfoRect.left - basalLabelRect.right, inInclusiveRange(0.0, 6.0));

    final activityRowFinder =
        find.byKey(const ValueKey('diary_activity_item_60'));
    expect(
      find.descendant(
        of: activityRowFinder,
        matching: find.byIcon(Icons.edit_outlined),
      ),
      findsNothing,
    );

    final activityTitleRect = tester.getRect(find.text('Běh'));

    final activitiesTotalKcalRect = tester.getRect(
      find.descendant(
        of: find.byKey(const ValueKey('diary_activities_section')),
        matching: find.byWidgetPredicate((w) => w is Text && w.data == '350 kcal'),
      ),
    );
    final activityEntryKcalRect = tester.getRect(
      find.descendant(
        of: activityRowFinder,
        matching: find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText() == '350 kcal',
        ),
      ),
    );
    expect(activityEntryKcalRect.left, greaterThan(activityTitleRect.right));
    expect(
      activityEntryKcalRect.right,
      closeTo(activitiesTotalKcalRect.right, 1.0),
    );
  });

  testWidgets(
      'DiaryMainScreen hides year when selected year matches current year and shows year in two-line format for previous years',
      (tester) async {
    setPhoneSurface(tester);

    // Selected date in a different year (2025-12-31) -> shows "St 31. prosince" and "2025".
    await tester.pumpWidget(createDiaryApp(initialDate: DateTime(2025, 12, 31)));
    await tester.pumpAndSettle();

    expect(find.text('St 31. prosince'), findsOneWidget);
    expect(find.text('2025'), findsOneWidget);
    final dateButtonRectWithYear =
        tester.getRect(find.byKey(const ValueKey('diary_calendar_button')));
    final yearTextRect = tester.getRect(find.text('2025'));
    expect(yearTextRect.top, greaterThan(dateButtonRectWithYear.bottom - 1.0));

    // Navigating forward 1 day into 2026-01-01 hides the year and centers the date between arrows.
    await tester.tap(find.byKey(const ValueKey('diary_next_day_button')));
    await tester.pumpAndSettle();

    expect(find.text('Čt 1. ledna'), findsOneWidget);
    expect(find.text('2025'), findsNothing);
    expect(find.text('2026'), findsNothing);
    final prevCenterY =
        tester.getCenter(find.byKey(const ValueKey('diary_prev_day_button'))).dy;
    final nextCenterY =
        tester.getCenter(find.byKey(const ValueKey('diary_next_day_button'))).dy;
    final dateCenterY =
        tester.getCenter(find.byKey(const ValueKey('diary_calendar_button'))).dy;
    expect(dateCenterY, closeTo(prevCenterY, 0.5));
    expect(dateCenterY, closeTo(nextCenterY, 0.5));
  });

  testWidgets(
      'Calendar picker keeps constant size and arrow positions across 4-week, 5-week, and 6-week months',
      (tester) async {
    setPhoneSurface(tester);

    // Oct 2026 has 5 calendar weeks; Aug 2026 has 6 weeks; Sep 2026 has 5 weeks;
    // Feb 2021 has 4 weeks (Mon Feb 1 .. Sun Feb 28).
    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();

    final prevBtn = find.byKey(const ValueKey('calendar_prev_month_button'));
    final nextBtn = find.byKey(const ValueKey('calendar_next_month_button'));
    final dialogFinder = find.byType(Dialog);

    final octSize = tester.getSize(dialogFinder);
    final octPrevRect = tester.getRect(prevBtn);
    final octNextRect = tester.getRect(nextBtn);

    // Navigate to Sep 2026 (5 weeks) -> Aug 2026 (6 weeks).
    await tester.tap(prevBtn);
    await tester.pumpAndSettle();
    expect(find.text('Září 2026'), findsOneWidget);
    expect(tester.getSize(dialogFinder), octSize);
    expect(tester.getRect(prevBtn), octPrevRect);
    expect(tester.getRect(nextBtn), octNextRect);

    await tester.tap(prevBtn);
    await tester.pumpAndSettle();
    expect(find.text('Srpen 2026'), findsOneWidget);
    expect(tester.getSize(dialogFinder), octSize);
    expect(tester.getRect(prevBtn), octPrevRect);
    expect(tester.getRect(nextBtn), octNextRect);

    // Also open directly on Feb 2021 (4-week month: 28 days starting Monday)
    // and verify identical size & arrow positions.
    await tester.tap(find.byKey(const ValueKey('calendar_close_button')));
    await tester.pumpAndSettle();

    await tester.pumpWidget(
      MaterialApp(
        key: const ValueKey('feb_2021_app'),
        theme: AppTheme.light(),
        home: DiaryMainScreen(
          userDatabase: fakeDb,
          foodDatabase: fakeFoodDb,
          foodSearchService: fakeSearch,
          diaryEntryService: fakeDiaryService,
          initialDate: DateTime(2021, 2, 15),
          currentDateProvider: () => fixedToday,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();
    expect(find.text('Únor 2021'), findsOneWidget);
    expect(tester.getSize(dialogFinder), octSize);
    expect(tester.getRect(prevBtn), octPrevRect);
    expect(tester.getRect(nextBtn), octNextRect);
  });

  testWidgets(
      'Tapping Deník in bottom navbar preserves browsed date and Můj denní výdej card across tab switches',
      (tester) async {
    setPhoneSurface(tester);

    await tester.pumpWidget(createDiaryApp());
    await tester.pumpAndSettle();

    // Switch diary to yesterday (St 28. října) and swipe to Můj denní výdej.
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('St 28. října'), findsOneWidget);
    expect(find.text('Můj denní výdej'), findsOneWidget);

    // Tapping Deník while already on Deník redirects to today (Čt 29. října) and Můj denní příjem.
    await tester.tap(find.text('Deník'));
    await tester.pumpAndSettle();
    expect(find.text('Čt 29. října'), findsOneWidget);
    expect(find.text('Můj denní příjem'), findsOneWidget);

    // Browse back to yesterday (St 28. října) & Můj denní výdej, leave to Dnes, then return -> restores St 28. října & Můj denní výdej.
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('St 28. října'), findsOneWidget);
    expect(find.text('Můj denní výdej'), findsOneWidget);

    await tester.tap(find.text('Dnes'));
    await tester.pumpAndSettle();
    expect(find.byType(TodayScreen), findsOneWidget);

    await tester.tap(find.text('Deník'));
    await tester.pumpAndSettle();
    expect(find.byType(DiaryMainScreen), findsOneWidget);
    expect(find.text('St 28. října'), findsOneWidget);
    expect(find.text('Můj denní výdej'), findsOneWidget);
  });

  testWidgets(
      'Diary and TodayScreen auto-update <= 7 day food entries across CustomFood, CustomMeal, and catalog Food without warning icons, and never warn on activities',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.profile = UserProfile(
      name: 'Test',
      age: 30,
      gender: 'M',
      weightKg: 75,
      heightCm: 175,
      dailyKcalGoal: 2000,
      dailyKcalExpenditureGoal: 2500,
      dailyProteinGoal: 100,
      dailyCarbsGoal: 250,
      dailyFatGoal: 70,
      dailyWaterGoalMl: 2000,
    );

    // Seed updated sources (changed since logged).
    fakeDb.customFoods[50] = const CustomFood(
      id: 50,
      name: 'Aktualizovaný jogurt',
      unit: 'g',
      kcalPer100: 200,
      proteinG: 10,
      carbsG: 15,
      sugarsG: 8,
      fatG: 10,
      saturatedFatG: 5,
      fibersG: 0,
      saltG: 0.1,
    );
    fakeDb.customMeals[60] = const CustomMeal(
      id: 60,
      name: 'Nová směs',
      unit: 'g',
      kcalPer100: 300,
      proteinG: 20,
      carbsG: 30,
      sugarsG: 4,
      fatG: 10,
      saturatedFatG: 2,
      fibersG: 3,
      saltG: 0.5,
    );
    fakeFoodDb.foods[1] = Food(
      id: 1,
      name: 'Červené jablko',
      unit: 'g',
      kcalPer100: 100,
      proteinG: 0.5,
      carbsG: 24,
      sugarsG: 20,
      fatG: 0.3,
      saturatedFatG: 0,
      fibersG: 3,
      saltG: 0,
    );

    // Log 7-day-old entries (2026-10-22 relative to fixedToday 2026-10-29) and today's entry (2026-10-29).
    fakeDb.diaryEntries.addAll([
      DiaryEntry(
        id: 501,
        foodId: 0,
        customFoodId: 50,
        foodName: 'Starý tekutý jogurt',
        amount: 200,
        unit: 'ml',
        kcal: 120,
        proteinG: 6,
        carbsG: 12,
        fatG: 4,
        isFluidIntake: true,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-22',
      ),
      DiaryEntry(
        id: 502,
        foodId: 0,
        mealId: 60,
        foodName: 'Stará směs',
        amount: 100,
        unit: 'g',
        kcal: 150,
        proteinG: 10,
        carbsG: 15,
        fatG: 5,
        mealType: DiaryEntry.lunch,
        date: '2026-10-29',
      ),
      DiaryEntry(
        id: 503,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.afternoonSnack,
        date: '2026-10-29',
      ),
    ]);
    fakeDb.activityLogs.add(
      ActivityLog(
        id: 601,
        activityId: 99,
        activityName: 'Běh',
        durationMinutes: 30,
        burnedKcal: 350,
        date: '2026-10-21',
      ),
    );

    // 1. Open DiaryMainScreen on exact 7-day boundary (2026-10-22): ml->g custom food auto-updates.
    await tester.pumpWidget(createDiaryApp(initialDate: DateTime(2026, 10, 22)));
    await tester.pumpAndSettle();

    expect(find.text('Aktualizovaný jogurt'), findsOneWidget);
    expect(find.text('Starý tekutý jogurt'), findsNothing);
    expect(find.text('200 g'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
    expect(fakeDb.diaryEntries.firstWhere((e) => e.id == 501).isFluidIntake, isFalse);

    // 2. Switch to today on TodayScreen and verify recipe + catalog Food auto-update there too.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TodayScreen(
          userDatabase: fakeDb,
          foodDatabase: fakeFoodDb,
          selectedDate: DateTime(2026, 10, 29),
          currentDateProvider: () => fixedToday,
          foodSearchService: fakeSearch,
          diaryEntryService: fakeDiaryService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final todayMeal = fakeDb.diaryEntries.firstWhere((e) => e.id == 502);
    final todayCatalog = fakeDb.diaryEntries.firstWhere((e) => e.id == 503);
    expect(todayMeal.foodName, 'Nová směs');
    expect(todayMeal.kcal, closeTo(300, 0.1));
    expect(todayCatalog.foodName, 'Červené jablko');
    expect(todayCatalog.kcal, closeTo(100, 0.1));
    final todaySummaryCard = tester.widget<DailySummaryCard>(
      find.byType(DailySummaryCard),
    );
    expect(todaySummaryCard.eatenKcal, closeTo(400, 0.1));

    // 3. Activities on >7 day date never show warning icons.
    await tester.pumpWidget(
      createDiaryApp(initialDate: DateTime(2026, 10, 21), ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Běh'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsNothing);
  });

  testWidgets(
      'Diary shows warning icons on > 7 day changed/deleted foods and recipes, updates on Aktualizovat, and preserves on Ponechat',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.customFoods[51] = const CustomFood(
      id: 51,
      name: 'Nová tyčinka',
      unit: 'g',
      kcalPer100: 400,
      proteinG: 25,
      carbsG: 35,
      fatG: 15,
    );
    fakeDb.customMeals[61] = const CustomMeal(
      id: 61,
      name: 'Nový salát',
      unit: 'g',
      kcalPer100: 250,
      proteinG: 15,
      carbsG: 20,
      fatG: 12,
    );
    fakeFoodDb.foods[1] = Food(
      id: 1,
      name: 'Zelené jablko',
      unit: 'g',
      kcalPer100: 80,
      proteinG: 0.4,
      carbsG: 19,
      sugarsG: 14,
      fatG: 0.2,
      saturatedFatG: 0,
      fibersG: 2.4,
      saltG: 0,
    );
    fakeFoodDb.foods[3] = Food(
      id: 3,
      name: 'Archivní máslo',
      unit: 'g',
      kcalPer100: 740,
      proteinG: 0.7,
      carbsG: 0.6,
      sugarsG: 0.6,
      fatG: 82,
      saturatedFatG: 50,
      fibersG: 0,
      saltG: 0.1,
      isActive: false,
    );

    const oldDate = '2026-10-21'; // 8 days before fixedToday (2026-10-29).
    fakeDb.diaryEntries.addAll([
      DiaryEntry(
        id: 701,
        foodId: 0,
        customFoodId: 51,
        foodName: 'Stará tyčinka',
        amount: 50,
        unit: 'g',
        kcal: 100,
        proteinG: 5,
        carbsG: 10,
        fatG: 4,
        mealType: DiaryEntry.breakfast,
        date: oldDate,
      ),
      DiaryEntry(
        id: 702,
        foodId: 0,
        mealId: 61,
        foodName: 'Starý salát',
        amount: 200,
        unit: 'g',
        kcal: 200,
        proteinG: 10,
        carbsG: 20,
        fatG: 8,
        mealType: DiaryEntry.lunch,
        date: oldDate,
      ),
      DiaryEntry(
        id: 703,
        foodId: 1,
        foodName: 'Jablko',
        amount: 100,
        unit: 'g',
        kcal: 52,
        proteinG: 0.3,
        carbsG: 13.8,
        fatG: 0.2,
        mealType: DiaryEntry.dinner,
        date: oldDate,
      ),
      DiaryEntry(
        id: 704,
        foodId: 0,
        customFoodId: 999, // Deleted custom food
        foodName: 'Smazaná sušenka',
        amount: 40,
        unit: 'g',
        kcal: 180,
        proteinG: 2,
        carbsG: 25,
        fatG: 8,
        mealType: DiaryEntry.afternoonSnack,
        date: oldDate,
      ),
      DiaryEntry(
        id: 705,
        foodId: 0,
        mealId: 888, // Deleted custom meal
        foodName: 'Smazaný koláč',
        amount: 100,
        unit: 'g',
        kcal: 320,
        proteinG: 5,
        carbsG: 45,
        fatG: 12,
        mealType: DiaryEntry.afternoonSnack,
        date: oldDate,
      ),
      DiaryEntry(
        id: 706,
        foodId: 3, // Soft-deleted catalog food (isActive == false)
        foodName: 'Archivní máslo',
        amount: 20,
        unit: 'g',
        kcal: 148,
        proteinG: 0.1,
        carbsG: 0.1,
        fatG: 16.4,
        mealType: DiaryEntry.afternoonSnack,
        date: oldDate,
      ),
    ]);

    await tester.pumpWidget(createDiaryApp(initialDate: DateTime(2026, 10, 21)));
    await tester.pumpAndSettle();

    // All 6 outdated/deleted rows keep historical values initially.
    expect(find.text('Stará tyčinka'), findsOneWidget);
    expect(find.byKey(const Key('diary_food_changed_warning_701')), findsOneWidget);

    // 1. Tap changed CustomFood warning -> Ponechat preserves values and warning.
    await tester.tap(find.byKey(const Key('diary_food_changed_warning_701')));
    await tester.pumpAndSettle();
    expect(find.text('Změněná potravina'), findsOneWidget);
    expect(find.textContaining('V deníku: 200 kcal / 100 g'), findsOneWidget);
    expect(
      find.textContaining('Aktuálně (Nová tyčinka): 400 kcal / 100 g'),
      findsOneWidget,
    );
    await tester.tap(find.text('Ponechat'));
    await tester.pumpAndSettle();
    expect(find.text('Stará tyčinka'), findsOneWidget);
    expect(find.byKey(const Key('diary_food_changed_warning_701')), findsOneWidget);

    // 2. Tap again -> Aktualizovat updates DB, UI, and clears (!).
    await tester.tap(find.byKey(const Key('diary_food_changed_warning_701')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aktualizovat'));
    await tester.pumpAndSettle();
    expect(find.text('Nová tyčinka'), findsOneWidget);
    expect(find.text('Stará tyčinka'), findsNothing);
    expect(find.byKey(const Key('diary_food_changed_warning_701')), findsNothing);
    expect(fakeDb.diaryEntries.firstWhere((e) => e.id == 701).kcal, closeTo(200, 0.1));

    final entryScrollable = find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );

    // 3. Scroll and test changed CustomMeal popup ("Změněný recept") -> Aktualizovat.
    final mealWarning = find.byKey(const Key('diary_food_changed_warning_702'));
    await tester.scrollUntilVisible(
      mealWarning,
      150,
      scrollable: entryScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(mealWarning);
    await tester.pumpAndSettle();
    expect(find.text('Změněný recept'), findsOneWidget);
    expect(
      find.textContaining('Recept „Starý salát“ byl od přidání do deníku upraven.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Aktualizovat'));
    await tester.pumpAndSettle();
    expect(find.text('Nový salát'), findsOneWidget);
    expect(mealWarning, findsNothing);

    // 4. Scroll to deleted CustomMeal ("Smazaný recept") & deleted CustomFood & deactivated Food.
    final deletedFoodWarning = find.byKey(const Key('diary_food_changed_warning_704'));
    await tester.scrollUntilVisible(
      deletedFoodWarning,
      150,
      scrollable: entryScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(deletedFoodWarning);
    await tester.pumpAndSettle();
    expect(find.text('Smazaná potravina'), findsOneWidget);
    await tester.tap(find.text('Zavřít'));
    await tester.pumpAndSettle();
    expect(deletedFoodWarning, findsOneWidget);

    final deletedMealWarning = find.byKey(const Key('diary_food_changed_warning_705'));
    await tester.scrollUntilVisible(
      deletedMealWarning,
      150,
      scrollable: entryScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(deletedMealWarning);
    await tester.pumpAndSettle();
    expect(find.text('Smazaný recept'), findsOneWidget);
    await tester.tap(find.text('Zavřít'));
    await tester.pumpAndSettle();
    expect(deletedMealWarning, findsOneWidget);

    final deactivatedCatalogWarning =
        find.byKey(const Key('diary_food_changed_warning_706'));
    await tester.scrollUntilVisible(
      deactivatedCatalogWarning,
      150,
      scrollable: entryScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(deactivatedCatalogWarning);
    await tester.pumpAndSettle();
    expect(find.text('Smazaná potravina'), findsOneWidget);
    await tester.tap(find.text('Zavřít'));
    await tester.pumpAndSettle();

    // 5. Scroll to changed catalog Food -> Aktualizovat.
    final catalogWarning = find.byKey(const Key('diary_food_changed_warning_703'));
    await tester.scrollUntilVisible(
      catalogWarning,
      150,
      scrollable: entryScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(catalogWarning);
    await tester.pumpAndSettle();
    expect(find.text('Změněná potravina'), findsOneWidget);
    await tester.tap(find.text('Aktualizovat'));
    await tester.pumpAndSettle();
    expect(find.text('Zelené jablko'), findsOneWidget);
    expect(catalogWarning, findsNothing);
  });

  testWidgets(
      'Switching from TodayScreen to Deník renders cached food entries and settled DailySummaryCard height on frame 1 without blinking',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 801,
        foodId: 0,
        foodName: 'Ovesná kaše',
        amount: 200,
        unit: 'g',
        kcal: 300,
        proteinG: 10,
        carbsG: 50,
        fatG: 5,
        mealType: DiaryEntry.breakfast,
        date: '2026-10-29',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: TodayScreen(
          userDatabase: fakeDb,
          foodDatabase: fakeFoodDb,
          selectedDate: fixedToday,
          currentDateProvider: () => fixedToday,
          foodSearchService: fakeSearch,
          diaryEntryService: fakeDiaryService,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap "Deník" in bottom navigation and advance a single transition frame.
    await tester.tap(find.text('Deník'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(DiaryMainScreen), findsOneWidget);
    expect(find.text('Ovesná kaše'), findsOneWidget);
    expect(find.text('Žádné záznamy jídla'), findsNothing);
    final frame1CardHeight =
        tester.getSize(find.byType(DailySummaryCard)).height;

    await tester.pumpAndSettle();
    final settledCardHeight =
        tester.getSize(find.byType(DailySummaryCard)).height;
    expect(frame1CardHeight, closeTo(settledCardHeight, 0.1));
  });

  testWidgets(
      'DiaryDateHeader keeps calendar button, icons, and unscaled date text height constant across short and long dates',
      (tester) async {
    setPhoneSurface(tester);

    // 1. On 412x915, calendar button and icons remain exact constant size across all dates & years.
    await tester.pumpWidget(createDiaryApp(initialDate: DateTime(2025, 11, 30)));
    await tester.pumpAndSettle();

    final calendarButton = find.byKey(const ValueKey('diary_calendar_button'));
    final calendarIcon = find.descendant(
      of: calendarButton,
      matching: find.byIcon(Icons.calendar_month_outlined),
    );
    final chevronIcon = find.descendant(
      of: calendarButton,
      matching: find.byIcon(Icons.keyboard_arrow_down),
    );

    // Icons must never sit inside a FittedBox that scales them with date width.
    expect(
      find.ancestor(of: calendarIcon, matching: find.byType(FittedBox)),
      findsNothing,
    );
    expect(
      find.ancestor(of: chevronIcon, matching: find.byType(FittedBox)),
      findsNothing,
    );

    final novButtonSize = tester.getSize(calendarButton);
    final novCalendarRect = tester.getRect(calendarIcon);
    final novChevronRect = tester.getRect(chevronIcon);
    expect(novCalendarRect.size, const Size(20, 20));
    expect(novChevronRect.size, const Size(20, 20));

    for (final (keyName, date, expectedText) in [
      ('hdr_jan', DateTime(2026, 1, 1), 'Čt 1. ledna'),
      ('hdr_dec', DateTime(2025, 12, 31), 'St 31. prosince'),
      ('hdr_oct', DateTime(2026, 10, 25), 'Ne 25. října'),
      ('hdr_nov_short', DateTime(2025, 11, 1), 'So 1. listopadu'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(keyName),
          theme: AppTheme.light(),
          home: DiaryMainScreen(
            userDatabase: fakeDb,
            foodDatabase: fakeFoodDb,
            foodSearchService: fakeSearch,
            diaryEntryService: fakeDiaryService,
            initialDate: date,
            currentDateProvider: () => fixedToday,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(expectedText), findsOneWidget);
      expect(tester.getSize(calendarButton), novButtonSize);
      expect(tester.getRect(calendarIcon).size, novCalendarRect.size);
      expect(tester.getRect(chevronIcon).size, novChevronRect.size);
    }

    // 2. When text fits without hitting Ahem monospace overflow (wide enough to match Roboto width),
    // rendered text height stays completely identical across short & long Czech dates.
    setPhoneSurface(tester, size: const Size(520, 915));
    double? baselineTextHeight;
    for (final (keyName, date, expectedText) in [
      ('wide_nov_long', DateTime(2025, 11, 30), 'Ne 30. listopadu'),
      ('wide_jan', DateTime(2026, 1, 1), 'Čt 1. ledna'),
      ('wide_dec', DateTime(2025, 12, 31), 'St 31. prosince'),
      ('wide_oct', DateTime(2026, 10, 25), 'Ne 25. října'),
      ('wide_nov_short', DateTime(2025, 11, 1), 'So 1. listopadu'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(keyName),
          theme: AppTheme.light(),
          home: DiaryMainScreen(
            userDatabase: fakeDb,
            foodDatabase: fakeFoodDb,
            foodSearchService: fakeSearch,
            diaryEntryService: fakeDiaryService,
            initialDate: date,
            currentDateProvider: () => fixedToday,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final textHeight = tester.getRect(find.text(expectedText)).height;
      baselineTextHeight ??= textHeight;
      expect(textHeight, closeTo(baselineTextHeight, 0.1));
    }
  });
}
