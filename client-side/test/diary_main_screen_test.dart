import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/activity.dart';
import 'package:calculate/models/tables/activity_log.dart';
import 'package:calculate/models/tables/custom_food.dart';
import 'package:calculate/models/tables/diary_entry.dart';
import 'package:calculate/models/tables/food.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/models/tables/water_log.dart';
import 'package:calculate/screens/custom_food_screen.dart';
import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/services/diary_entry_service.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/daily_progress_rings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeUserDatabase implements UserDatabase {
  final Map<String, double> pureWaterByDate = {};
  final List<DiaryEntry> diaryEntries = [];
  final List<ActivityLog> activityLogs = [];
  final Map<int, CustomFood> customFoods = {};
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
  Future<int> insertActivityLog(ActivityLog log) async {
    final inserted = log.copyWith(id: activityLogs.length + 1);
    activityLogs.add(inserted);
    return inserted.id!;
  }

  @override
  Future<Set<String>> getDatesWithEntriesInMonth(int year, int month) async {
    final prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    final result = <String>{};
    for (final e in diaryEntries) {
      if (e.date.startsWith(prefix)) result.add(e.date);
    }
    for (final a in activityLogs) {
      if (a.date.startsWith(prefix)) result.add(a.date);
    }
    for (final entry in pureWaterByDate.entries) {
      if (entry.key.startsWith(prefix) && entry.value > 0) {
        result.add(entry.key);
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

  testWidgets(
      'DiaryMainScreen defaults to today, blocks future days, and switches days via arrows and Zpět na dnešek',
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

    // Default date is today (2026-10-29 -> Čtvrtek 29. října).
    expect(find.text('Deník'), findsAtLeastNWidgets(1));
    expect(find.text('Čtvrtek 29. října'), findsOneWidget);
    expect(find.text('2026 · Dnes'), findsOneWidget);
    expect(find.text('Jablko'), findsOneWidget);
    expect(find.text('Polotučné mléko'), findsNothing);

    // Tapping next-day arrow on today must NOT navigate to tomorrow.
    await tester.tap(find.byKey(const ValueKey('diary_next_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Čtvrtek 29. října'), findsOneWidget);

    // Navigate back 1 day -> yesterday (Středa 28. října).
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Středa 28. října'), findsOneWidget);
    expect(find.text('2026 · Včera'), findsOneWidget);
    expect(find.text('Polotučné mléko'), findsOneWidget);
    expect(find.text('250 ml'), findsOneWidget);
    expect(find.text('Jablko'), findsNothing);

    // Navigate back 1 more day -> empty day (Úterý 27. října).
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Úterý 27. října'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    expect(find.text('Žádné záznamy jídla'), findsOneWidget);

    // Next-day arrow goes forward to yesterday.
    await tester.tap(find.byKey(const ValueKey('diary_next_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Středa 28. října'), findsOneWidget);

    // "Zpět na dnešek" jumps back to today.
    await tester.tap(find.byKey(const ValueKey('diary_back_to_today_button')));
    await tester.pumpAndSettle();
    expect(find.text('Čtvrtek 29. října'), findsOneWidget);
    expect(find.text('Jablko'), findsOneWidget);
  });

  testWidgets(
      'Calendar picker shows entry dots, prevents future day selection, and switches to chosen day',
      (tester) async {
    setPhoneSurface(tester);

    fakeDb.diaryEntries.add(
      DiaryEntry(
        id: 1,
        foodId: 1,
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
    expect(find.text('Středa 28. října'), findsOneWidget);
    expect(find.text('Ovesné vločky'), findsOneWidget);
    expect(find.text('Snídaně'), findsOneWidget);
  });

  testWidgets(
      'Switching summary card between Intake and Expenditure switches buttons, records, and empty states; sections collapse and expand',
      (tester) async {
    setPhoneSurface(tester);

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
        date: '2026-10-29',
      ),
    );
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

    // Intake view (Food).
    expect(find.byType(IntakeRingsWidget), findsOneWidget);
    expect(find.text('Pitný režim'), findsOneWidget);
    expect(find.text('Zapsat jídlo'), findsOneWidget);
    expect(find.text('Vlastní potravina'), findsOneWidget);
    expect(find.text('Zapsat aktivity'), findsNothing);
    expect(find.text('Snídaně'), findsOneWidget);
    expect(find.text('Jablko'), findsOneWidget);
    expect(find.text('Běh'), findsNothing);

    // Collapse and re-expand Snídaně section.
    await tester.tap(find.text('Snídaně'));
    await tester.pumpAndSettle();
    expect(find.text('Jablko'), findsNothing);

    await tester.tap(find.text('Snídaně'));
    await tester.pumpAndSettle();
    expect(find.text('Jablko'), findsOneWidget);

    // Swipe summary card to Expenditure view (Activities).
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    expect(find.byType(ExpenditureRingWidget), findsOneWidget);
    expect(find.text('Zapsat aktivity'), findsOneWidget);
    expect(find.text('Pitný režim'), findsNothing);
    expect(find.text('Zapsat jídlo'), findsNothing);
    expect(find.text('Vlastní potravina'), findsNothing);
    expect(find.text('Aktivity'), findsAtLeastNWidgets(1));
    expect(find.text('Běh'), findsOneWidget);
    expect(find.text('30 min · 5 km'), findsOneWidget);
    expect(find.text('Jablko'), findsNothing);

    // Switch to a day with no entries -> activity empty state is shown.
    await tester.tap(find.byKey(const ValueKey('diary_prev_day_button')));
    await tester.pumpAndSettle();
    expect(find.text('Žádné záznamy aktivit'), findsOneWidget);
  });

  testWidgets(
      'Adding water, food, and activities from DiaryMainScreen targets selected past date and shows selected date in header pill',
      (tester) async {
    setPhoneSurface(tester);
    final pastDate = DateTime(2026, 10, 28);

    await tester.pumpWidget(createDiaryApp(initialDate: pastDate));
    await tester.pumpAndSettle();

    expect(find.text('Středa 28. října'), findsOneWidget);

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

    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.text('Zapsáno do deníku'), findsOneWidget);
    expect(find.text('Středa 28. října'), findsOneWidget);
    expect(fakeDb.diaryEntries.length, 1);
    expect(fakeDb.diaryEntries.first.date, '2026-10-28');
    expect(find.text('Jablko'), findsOneWidget);

    // 3. Switch to Activities card, add catalog activity -> verify date pill -> saves to 2026-10-28.
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Zapsat aktivity'));
    await tester.pumpAndSettle();

    // CatalogActivityScreen date pill must display 28. říj 2026.
    expect(find.text('28. říj 2026'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Běh');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Běh').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zapsat do deníku'));
    await tester.pumpAndSettle();

    expect(find.text('Aktivita byla zapsána do deníku.'), findsOneWidget);
    expect(fakeDb.activityLogs.length, 1);
    expect(fakeDb.activityLogs.first.date, '2026-10-28');
    expect(find.text('Běh'), findsOneWidget);

    // 4. Custom activity date pill also shows 28. říj 2026.
    await tester.tap(find.text('Zapsat aktivity'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vlastní aktivita'));
    await tester.pumpAndSettle();
    expect(find.text('28. říj 2026'), findsOneWidget);

    // Back from CustomActivityScreen returns to DiaryMainScreen on 28. října.
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('Středa 28. října'), findsOneWidget);

    // 5. Opening FoodDetailScreen and tapping back (<) returns cleanly to DiaryMainScreen on 28. října.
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
    expect(find.text('Středa 28. října'), findsOneWidget);

    // 6. Tapping "Vlastní potravina" opens CustomFoodScreen with selected date pill.
    await tester.tap(find.text('Vlastní potravina'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomFoodScreen), findsOneWidget);
    expect(find.text('přidej vlastní jídlo'), findsOneWidget);
    expect(find.text('28. říj 2026'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_left));
    await tester.pumpAndSettle();
    expect(find.text('Středa 28. října'), findsOneWidget);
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
        foodId: 1,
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

    expect(find.text('Odpolední svačina'), findsOneWidget);

    // Open calendar picker at 320x568 with 1.4x font scale.
    await tester.tap(find.byKey(const ValueKey('diary_calendar_button')));
    await tester.pumpAndSettle();
    expect(find.text('Vybrat den'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('calendar_close_button')));
    await tester.pumpAndSettle();

    // Ensure the summary card is in view on a short 568px screen, then switch to Expenditure view.
    await tester.ensureVisible(find.byType(PageView));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(PageView), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(find.text('Můj denní výdej'), findsOneWidget);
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

    final sepDates = await db.getDatesWithEntriesInMonth(2026, 9);
    expect(sepDates, {'2026-09-30'});
  });
}
