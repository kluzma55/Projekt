import 'package:flutter/material.dart';

import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/diary_entry.dart';
import '../screens/catalog_activity_screen.dart';
import '../screens/custom_activity_screen.dart';
import '../screens/custom_items_screen.dart';
import '../screens/diary_main_screen.dart';
import '../screens/food_detail_screen.dart';
import '../screens/food_search_screen.dart';
import '../screens/overview_screen.dart';
import '../screens/today_screen.dart';
import '../screens/user_profile_screen.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import 'action_row_button.dart';
import 'app_colors.dart';
import 'drink_intake_bottom_sheet.dart';

/// Shared quick-logging action helpers and buttons used across [TodayScreen]
/// and [DiaryMainScreen] so adding water, food, or activities behaves
/// identically for any selected date.
abstract class DiaryActionFlows {
  static final Expando<({DateTime selectedDate, int cardPage})>
      _diarySessionByDb = Expando();

  /// Stores the last browsed diary date and summary card page for [userDatabase]
  /// so returning to "Deník" from bottom navigation preserves the user's state.
  static void saveDiarySession({
    UserDatabase? userDatabase,
    required DateTime selectedDate,
    required int cardPage,
  }) {
    _diarySessionByDb[userDatabase ?? UserDatabase.instance] = (
      selectedDate: selectedDate,
      cardPage: cardPage,
    );
  }

  /// Formats [date] as `YYYY-MM-DD` for database queries and persistence.
  static String formatDateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Opens the pure-water bottom sheet and updates [userDb] for [date].
  /// Returns the updated pure water total in liters, or `null` if cancelled.
  static Future<double?> addDrink({
    required BuildContext context,
    required UserDatabase userDb,
    required DateTime date,
  }) async {
    final result = await showDrinkIntakeBottomSheet(context);
    if (result == null) return null;

    final deltaMl = result.isAdd ? result.ml.toDouble() : -result.ml.toDouble();
    final updatedMl = await userDb.adjustPureWater(
      date: formatDateKey(date),
      deltaMl: deltaMl,
    );
    return updatedMl / 1000.0;
  }

  /// Opens [FoodSearchScreen] (and [FoodDetailScreen]) targeting [date].
  static Future<DiaryEntry?> addFood({
    required BuildContext context,
    required DateTime date,
    UserDatabase? userDatabase,
    FoodDatabase? foodDatabase,
    FoodSearchService? foodSearchService,
    DiaryEntryService? diaryEntryService,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodSearchScreen(
          selectedDate: date,
          foodSearchService:
              foodSearchService ??
              FoodSearchService(
                userDatabase: userDatabase,
                foodDatabase: foodDatabase,
              ),
          diaryEntryService:
              diaryEntryService ??
              DiaryEntryService(
                userDatabase: userDatabase,
                foodDatabase: foodDatabase,
              ),
        ),
      ),
    );
  }

  /// Opens [FoodDetailScreen] pre-filled with [entry] for editing and saving
  /// updates back to the existing row in `app.db`.
  static Future<DiaryEntry?> editFood({
    required BuildContext context,
    required DiaryEntry entry,
    UserDatabase? userDatabase,
    FoodDatabase? foodDatabase,
    DiaryEntryService? diaryEntryService,
    VoidCallback? onDeleted,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final targetDate = DateTime.tryParse(entry.date);
    final effectiveUserDb = userDatabase ??
        diaryEntryService?.userDatabase ??
        UserDatabase.instance;
    return Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodDetailScreen(
          food: entry.toFoodSearchResult(),
          selectedDate: targetDate,
          editingEntry: entry,
          userDatabase: effectiveUserDb,
          diaryEntryService:
              diaryEntryService ??
              DiaryEntryService(
                userDatabase: effectiveUserDb,
                foodDatabase: foodDatabase,
              ),
          onDelete: (removed) async {
            final id = removed.id;
            if (id == null) {
              throw StateError('Missing diary entry id');
            }
            final rows = await effectiveUserDb.deleteDiaryEntry(id);
            if (rows <= 0) {
              throw StateError('Diary entry no longer exists');
            }
          },
          onDeleted: onDeleted,
        ),
      ),
    );
  }

  /// Opens [CustomItemsScreen] targeting [date] and returns the logged
  /// [DiaryEntry] if a food entry was saved to the diary.
  static Future<DiaryEntry?> addCustomFood({
    required BuildContext context,
    required DateTime date,
    UserDatabase? userDatabase,
    FoodSearchService? foodSearchService,
    DiaryEntryService? diaryEntryService,
    CustomItemTab initialTab = CustomItemTab.food,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomItemsScreen(
          selectedDate: date,
          userDatabase: userDatabase,
          foodSearchService:
              foodSearchService ??
              FoodSearchService(userDatabase: userDatabase),
          diaryEntryService:
              diaryEntryService ??
              DiaryEntryService(userDatabase: userDatabase),
          initialTab: initialTab,
          returnEntryOnSave: true,
        ),
      ),
    );
  }

  /// Replaces the navigation stack with [DiaryMainScreen] set to today after
  /// logging a food entry outside a returning [TodayScreen] or [DiaryMainScreen] flow.
  static void redirectToTodayDiaryAfterFoodSave(
    BuildContext context, {
    UserDatabase? userDatabase,
    FoodSearchService? foodSearchService,
    DiaryEntryService? diaryEntryService,
  }) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => DiaryMainScreen(
          userDatabase: userDatabase,
          foodSearchService: foodSearchService,
          diaryEntryService: diaryEntryService,
          initialDate: DateTime.now(),
        ),
      ),
      (route) => false,
    );
  }

  /// Opens the catalog/custom activity flow targeting [date] and persists
  /// the resulting [ActivityLog] into [userDb].
  static Future<ActivityLog?> addActivity({
    required BuildContext context,
    required UserDatabase userDb,
    required DateTime date,
    UserDatabase? injectedDatabase,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    bool showCatalog = true;
    return Navigator.push<ActivityLog>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setScreenState) {
            if (showCatalog) {
              return CatalogActivityScreen(
                selectedDate: date,
                userDatabase: injectedDatabase,
                onSave: (ActivityLog activity) async {
                  await userDb.insertActivityLog(activity);
                },
                onCustomActivity: () {
                  setScreenState(() => showCatalog = false);
                },
              );
            }
            return CustomActivityScreen(
              selectedDate: date,
              onSave: (ActivityLog activity) async {
                await userDb.insertActivityLog(activity);
              },
              onCatalogActivity: () {
                setScreenState(() => showCatalog = true);
              },
            );
          },
        ),
      ),
    );
  }

  /// Opens [CatalogActivityScreen] or [CustomActivityScreen] pre-filled with
  /// [log] and persists edits back to `app.db` via [UserDatabase.updateActivityLog].
  static Future<ActivityLog?> editActivity({
    required BuildContext context,
    required UserDatabase userDb,
    required ActivityLog log,
    UserDatabase? injectedDatabase,
    VoidCallback? onDeleted,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final targetDate = DateTime.tryParse(log.date);
    Future<void> deleteActivity(ActivityLog removed) async {
      final id = removed.id;
      if (id == null) {
        throw StateError('Missing activity log id');
      }
      final rows = await userDb.deleteActivityLog(id);
      if (rows <= 0) {
        throw StateError('Activity log no longer exists');
      }
    }

    return Navigator.push<ActivityLog>(
      context,
      MaterialPageRoute(
        builder: (_) => log.activityId != null
            ? CatalogActivityScreen(
                selectedDate: targetDate,
                editingLog: log,
                userDatabase: injectedDatabase,
                onSave: (ActivityLog updated) async {
                  await userDb.updateActivityLog(updated);
                },
                onDelete: deleteActivity,
                onDeleted: onDeleted,
              )
            : CustomActivityScreen(
                selectedDate: targetDate,
                editingLog: log,
                onSave: (ActivityLog updated) async {
                  await userDb.updateActivityLog(updated);
                },
                onDelete: deleteActivity,
                onDeleted: onDeleted,
              ),
      ),
    );
  }

  /// Builds the "Pitný režim" action button matching [TodayScreen].
  static Widget drinkButton({required VoidCallback? onTap}) {
    return AppActionRowButton(
      icon: Icons.water_drop_outlined,
      iconBgColor: AppColors.softBlue,
      accentColor: AppColors.waterBlue,
      label: 'Pitný režim',
      onTap: onTap,
    );
  }

  /// Builds the "Zapsat jídlo" action button matching [TodayScreen].
  static Widget foodButton({required VoidCallback? onTap}) {
    return AppActionRowButton(
      icon: Icons.restaurant,
      iconBgColor: AppColors.foodSoftGreen,
      accentColor: AppColors.green,
      label: 'Zapsat jídlo',
      onTap: onTap,
    );
  }

  /// Builds the "Vytvořit vlastní jídlo" action button matching [TodayScreen].
  static Widget customFoodButton({
    required VoidCallback? onTap,
    String label = 'Vytvořit vlastní jídlo',
  }) {
    return AppActionRowButton(
      icon: Icons.soup_kitchen,
      iconBgColor: AppColors.customFoodSoftRose,
      accentColor: AppColors.macroProtein,
      label: label,
      onTap: onTap,
    );
  }

  /// Builds the compact "Pitný režim" pill button for multi-action rows.
  static Widget compactDrinkButton({required VoidCallback? onTap}) {
    return AppCompactActionPill(
      label: 'Pitný režim',
      backgroundColor: AppColors.softBlue,
      borderColor: AppColors.waterBlue.withValues(alpha: 0.45),
      onTap: onTap,
    );
  }

  /// Builds the compact "Zapsat jídlo" pill button for multi-action rows.
  static Widget compactFoodButton({required VoidCallback? onTap}) {
    return AppCompactActionPill(
      label: 'Zapsat jídlo',
      backgroundColor: AppColors.lightGreen,
      borderColor: AppColors.green.withValues(alpha: 0.45),
      onTap: onTap,
    );
  }

  /// Builds the compact "Vytvořit jídlo" pill button for multi-action rows.
  static Widget compactCustomFoodButton({required VoidCallback? onTap}) {
    return AppCompactActionPill(
      label: 'Vytvořit jídlo',
      backgroundColor: AppColors.customFoodSoftRose,
      borderColor: AppColors.macroProtein.withValues(alpha: 0.45),
      onTap: onTap,
    );
  }

  /// Builds the compact "Zapsat aktivitu" pill button for expenditure rows.
  static Widget compactActivityButton({required VoidCallback? onTap}) {
    return AppCompactActionPill(
      label: 'Zapsat aktivitu',
      backgroundColor: AppColors.activitySoftAmber,
      borderColor: AppColors.activityAmber.withValues(alpha: 0.45),
      onTap: onTap,
    );
  }

  /// Builds the "Zapsat aktivitu" action button matching [TodayScreen].
  static Widget activityButton({required VoidCallback? onTap}) {
    return AppActionRowButton(
      icon: Icons.fitness_center,
      iconBgColor: AppColors.activitySoftAmber,
      accentColor: AppColors.activityAmber,
      label: 'Zapsat aktivitu',
      onTap: onTap,
    );
  }

  /// Handles switches between the four main tabs.
  static void handleBottomNavTap({
    required BuildContext context,
    required int currentIndex,
    required int targetIndex,
    UserDatabase? userDatabase,
    FoodDatabase? foodDatabase,
    FoodSearchService? foodSearchService,
    DiaryEntryService? diaryEntryService,
    DateTime? todayDate,
  }) {
    if (targetIndex < 0 || targetIndex > 3 || targetIndex == currentIndex) {
      return;
    }

    void navigateFrom(BuildContext routeContext, int index) =>
        handleBottomNavTap(
          context: routeContext,
          currentIndex: targetIndex,
          targetIndex: index,
          userDatabase: userDatabase,
          foodDatabase: foodDatabase,
          foodSearchService: foodSearchService,
          diaryEntryService: diaryEntryService,
          todayDate: todayDate,
        );

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final savedDiarySession =
        _diarySessionByDb[userDatabase ?? UserDatabase.instance];
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        pageBuilder: (routeContext, _, _) => switch (targetIndex) {
          0 => TodayScreen(
            userDatabase: userDatabase,
            selectedDate: todayDate,
            foodSearchService: foodSearchService,
            diaryEntryService: diaryEntryService,
          ),
          1 => DiaryMainScreen(
            userDatabase: userDatabase,
            foodDatabase: foodDatabase,
            foodSearchService: foodSearchService,
            diaryEntryService: diaryEntryService,
            initialDate: savedDiarySession?.selectedDate ?? todayDate,
            initialCardPage: savedDiarySession?.cardPage ?? 0,
            currentDateProvider: todayDate != null ? () => todayDate : null,
          ),
          2 => OverviewScreen(
            userDatabase: userDatabase,
            onNavigationTap: (index) => navigateFrom(routeContext, index),
          ),
          _ => UserProfileScreen(
            userDatabase: userDatabase,
            onNavigationTap: (index) => navigateFrom(routeContext, index),
          ),
        },
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      ),
    );
  }
}
