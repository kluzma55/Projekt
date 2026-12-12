import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/tables/custom_food.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/primitives/app_segmented_tabs.dart';
import 'custom_food_screen.dart';
import 'custom_meal_screen.dart';
import 'saved_custom_items_screen.dart';

enum CustomItemTab {
  food,
  meal,
}

/// Host screen switching between creating a custom food (`Potravina`) and
/// creating a custom recipe (`Recept`), with access to saved items (`Uložené`).
class CustomItemsScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final UserDatabase? userDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final CustomItemTab initialTab;
  final bool returnEntryOnSave;
  final String? initialEan;
  final ValueChanged<CustomFood>? onFoodSaved;

  const CustomItemsScreen({
    super.key,
    this.selectedDate,
    this.userDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.initialTab = CustomItemTab.food,
    this.returnEntryOnSave = false,
    this.initialEan,
    this.onFoodSaved,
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

  Future<void> _openSavedItems() async {
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SavedCustomItemsScreen(
          selectedDate: widget.selectedDate,
          userDatabase: widget.userDatabase,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFoodTab = _selectedTab == CustomItemTab.food;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        top: false,
        bottom: false,
        child: Column(
          children: [
            AppScreenHeader(
              title: isFoodTab ? 'Vlastní potravina' : 'Vlastní recept',
              showDates: false,
              onBack: () => Navigator.maybePop(context),
              trailing: AppHeaderActionPill(
                key: const Key('custom_items_saved_button'),
                label: 'Vlastní jídla',
                icon: Icons.format_list_bulleted,
                onTap: _openSavedItems,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.pageHorizontal,
                AppSpacing.smallGap,
                AppSpacing.pageHorizontal,
                AppSpacing.smallGap,
              ),
              child: AppSegmentedTabs(
                key: const Key('custom_items_tab_switcher'),
                tabs: const ['Potravina', 'Recept'],
                selectedIndex: _selectedTab.index,
                trackRadius: AppRadii.pill,
                tabRadius: AppRadii.banner,
                tabPadding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                onChanged: (index) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  setState(() {
                    _selectedTab = CustomItemTab.values[index];
                  });
                },
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: isFoodTab ? 0 : 1,
                children: [
                  CustomFoodScreen(
                    embedded: true,
                    selectedDate: widget.selectedDate,
                    userDatabase: widget.userDatabase,
                    foodSearchService: widget.foodSearchService,
                    diaryEntryService: widget.diaryEntryService,
                    returnEntryOnSave: widget.returnEntryOnSave,
                    initialEan: widget.initialEan,
                    onFoodSaved: widget.onFoodSaved,
                  ),
                  CustomMealScreen(
                    embedded: true,
                    selectedDate: widget.selectedDate,
                    userDatabase: widget.userDatabase,
                    foodSearchService: widget.foodSearchService,
                    diaryEntryService: widget.diaryEntryService,
                    returnEntryOnSave: widget.returnEntryOnSave,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
