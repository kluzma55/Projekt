import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_segmented_tabs.dart';
import 'custom_food_screen.dart';
import 'custom_meal_screen.dart';

enum CustomItemTab {
  food,
  meal,
}

class CustomItemsScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final UserDatabase? userDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final CustomItemTab initialTab;
  final bool returnEntryOnSave;

  const CustomItemsScreen({
    super.key,
    this.selectedDate,
    this.userDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.initialTab = CustomItemTab.food,
    this.returnEntryOnSave = false,
  });

  @override
  State<CustomItemsScreen> createState() => _CustomItemsScreenState();
}

class _CustomItemsScreenState extends State<CustomItemsScreen> {
  late CustomItemTab _selectedTab;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            AppScreenHeader(
              title: 'Vlastní',
              showDates: false,
              onBack: () => Navigator.maybePop(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal,
                AppSpacing.pageVertical,
                AppSpacing.pageHorizontal,
                AppSpacing.sectionGap,
              ),
              child: AppSegmentedTabs(
                key: const Key('custom_items_tab_switcher'),
                tabs: const ['Vlastní potravina', 'Vlastní recept'],
                selectedIndex: _selectedTab.index,
                onChanged: (index) {
                  setState(() {
                    _selectedTab = CustomItemTab.values[index];
                  });
                },
              ),
            ),
            Expanded(
              child: _selectedTab == CustomItemTab.food
                  ? CustomFoodScreen(
                      embedded: true,
                      selectedDate: widget.selectedDate,
                      userDatabase: widget.userDatabase,
                      foodSearchService: widget.foodSearchService,
                      diaryEntryService: widget.diaryEntryService,
                      returnEntryOnSave: widget.returnEntryOnSave,
                    )
                  : CustomMealScreen(
                      embedded: true,
                      userDatabase: widget.userDatabase,
                      foodSearchService: widget.foodSearchService,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}