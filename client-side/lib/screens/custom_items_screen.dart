import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<CustomItemTab>(
                  key: const Key('custom_items_tab_switcher'),
                  segments: const [
                    ButtonSegment<CustomItemTab>(
                      value: CustomItemTab.food,
                      icon: Icon(Icons.inventory_2_outlined, size: 18),
                      label: Text('Vlastní produkt'),
                    ),
                    ButtonSegment<CustomItemTab>(
                      value: CustomItemTab.meal,
                      icon: Icon(Icons.soup_kitchen_outlined, size: 18),
                      label: Text('Vlastní recept'),
                    ),
                  ],
                  selected: {_selectedTab},
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.darkGreen,
                    selectedBackgroundColor: AppColors.foodSoftGreen,
                    selectedForegroundColor: AppColors.green,
                    side: BorderSide(color: Colors.grey.shade300),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onSelectionChanged: (selection) {
                    FocusScope.of(context).unfocus();
                    setState(() {
                      _selectedTab = selection.first;
                    });
                  },
                ),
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