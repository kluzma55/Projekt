import 'package:flutter/material.dart';

import '../database/food_database.dart';
import '../database/user_database.dart';
import '../models/tables/activity_log.dart';
import '../models/tables/diary_entry.dart';
import '../screens/catalog_activity_screen.dart';
import '../screens/custom_activity_screen.dart';
import '../screens/custom_food_screen.dart';
import '../screens/diary_main_screen.dart';
import '../screens/food_search_screen.dart';
import '../screens/today_screen.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import 'action_row_button.dart';
import 'app_colors.dart';
import 'drink_intake_bottom_sheet.dart';

/// Shared quick-logging action helpers and buttons used across [TodayScreen]
/// and [DiaryMainScreen] so adding water, food, or activities behaves
/// identically for any selected date.
abstract class DiaryActionFlows {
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
    FoodSearchService? foodSearchService,
    DiaryEntryService? diaryEntryService,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodSearchScreen(
          selectedDate: date,
          foodSearchService: foodSearchService,
          diaryEntryService: diaryEntryService,
        ),
      ),
    );
  }

  /// Opens [CustomFoodScreen] targeting [date].
  static Future<void> addCustomFood({
    required BuildContext context,
    required DateTime date,
  }) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    return Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CustomFoodScreen(selectedDate: date),
      ),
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

  /// Builds the "Vlastní potravina" action button matching the diary mockup.
  static Widget customFoodButton({required VoidCallback? onTap}) {
    return AppActionRowButton(
      icon: Icons.soup_kitchen,
      iconBgColor: AppColors.activitySoftAmber,
      accentColor: AppColors.activityAmber,
      label: 'Vlastní potravina',
      onTap: onTap,
    );
  }

  /// Builds the "Zapsat aktivity" action button matching [TodayScreen].
  static Widget activityButton({required VoidCallback? onTap}) {
    return AppActionRowButton(
      icon: Icons.fitness_center,
      iconBgColor: AppColors.activitySoftAmber,
      accentColor: AppColors.activityAmber,
      label: 'Zapsat aktivity',
      onTap: onTap,
    );
  }

  /// Handles top-level [AppBottomNavigation] tab switches cleanly across
  /// [TodayScreen] (index 0) and [DiaryMainScreen] (index 1).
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
    if (targetIndex == currentIndex) return;

    if (targetIndex == 0 || targetIndex == 1) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => targetIndex == 0
              ? TodayScreen(
                  userDatabase: userDatabase,
                  foodSearchService: foodSearchService,
                  diaryEntryService: diaryEntryService,
                )
              : DiaryMainScreen(
                  userDatabase: userDatabase,
                  foodDatabase: foodDatabase,
                  foodSearchService: foodSearchService,
                  diaryEntryService: diaryEntryService,
                  initialDate: todayDate,
                ),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
      return;
    }

    final label = targetIndex == 2 ? 'Přehled' : 'Profil';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Obrazovka $label zatím není implementována.'),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}
