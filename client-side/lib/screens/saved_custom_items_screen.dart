import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/tables/custom_food.dart';
import '../models/tables/custom_meal.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../services/search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/food_nutrition_overview_card.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_search_bar.dart';
import '../widgets/primitives/app_search_states.dart';
import '../widgets/saved_notification.dart';
import 'custom_food_screen.dart';
import 'custom_meal_screen.dart';
import 'ean_scanner_screen.dart';

enum SavedCustomItemsFilter {
  all,
  foods,
  meals,
}

class _SavedItemEntry {
  final int id;
  final String name;
  final double kcalPer100;
  final String unit;
  final CustomFood? food;
  final CustomMeal? meal;

  const _SavedItemEntry({
    required this.id,
    required this.name,
    required this.kcalPer100,
    required this.unit,
    this.food,
    this.meal,
  });

  bool get isMeal => meal != null;
}

/// Screen listing saved custom foods and recipes (`Uložené`).
///
/// Supports searching, filtering by type (`Vše`, `Potraviny`, `Recepty`),
/// capping results to 50 items unless the `Ukázat vše` checkbox is checked,
/// and opening any item in its dedicated edit screen.
class SavedCustomItemsScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final UserDatabase? userDatabase;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final SavedCustomItemsFilter initialFilter;

  const SavedCustomItemsScreen({
    super.key,
    this.selectedDate,
    this.userDatabase,
    this.foodSearchService,
    this.diaryEntryService,
    this.initialFilter = SavedCustomItemsFilter.all,
  });

  @override
  State<SavedCustomItemsScreen> createState() => _SavedCustomItemsScreenState();
}

class _SavedCustomItemsScreenState extends State<SavedCustomItemsScreen> {
  static const int _defaultVisibleLimit = 50;

  UserDatabase get _db => widget.userDatabase ?? UserDatabase.instance;

  final TextEditingController _searchController = TextEditingController();
  SavedCustomItemsFilter _filter = SavedCustomItemsFilter.all;
  bool _showAll = false;
  bool _loading = true;
  List<_SavedItemEntry> _allItems = const [];

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
    _loadItems();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadItems() async {
    setState(() => _loading = true);
    try {
      final foods = await _db.getAllCustomFoods();
      final meals = await _db.getAllCustomMeals();

      final entries = <_SavedItemEntry>[
        for (final food in foods)
          _SavedItemEntry(
            id: food.id ?? 0,
            name: food.name,
            kcalPer100: food.kcalPer100,
            unit: food.unit,
            food: food,
          ),
        for (final meal in meals)
          _SavedItemEntry(
            id: meal.id ?? 0,
            name: meal.name,
            kcalPer100: meal.kcalPer100,
            unit: meal.unit,
            meal: meal,
          ),
      ]..sort((a, b) {
          final idCmp = b.id.compareTo(a.id);
          if (idCmp != 0) return idCmp;
          return a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });

      if (!mounted) return;
      setState(() {
        _allItems = entries;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  List<_SavedItemEntry> get _filteredItems {
    final query = _searchController.text.trim();
    final typeFiltered = _allItems.where((item) {
      if (_filter == SavedCustomItemsFilter.foods && item.isMeal) return false;
      if (_filter == SavedCustomItemsFilter.meals && !item.isMeal) return false;
      return true;
    }).toList();

    if (query.isEmpty) return typeFiltered;

    final ranked = <({_SavedItemEntry item, int rank, int index})>[];
    for (int i = 0; i < typeFiltered.length; i++) {
      final item = typeFiltered[i];
      final candidates = <String>[
        item.name,
        if (item.food != null && item.food!.ean.isNotEmpty) item.food!.ean,
      ];
      final rank = SearchService.matchRank(candidates, query);
      if (rank >= 0) {
        ranked.add((item: item, rank: rank, index: i));
      }
    }
    ranked.sort((a, b) {
      final rankCmp = a.rank.compareTo(b.rank);
      return rankCmp != 0 ? rankCmp : a.index.compareTo(b.index);
    });
    return ranked.map((entry) => entry.item).toList();
  }

  Future<void> _onScanEanPressed() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final scanned = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const EanScannerScreen(returnEanOnly: true),
      ),
    );
    if (scanned != null && scanned.trim().isNotEmpty && mounted) {
      setState(() {
        _searchController.text = scanned.trim();
      });
    }
  }

  Future<void> _openEditor(_SavedItemEntry entry) async {
    FocusManager.instance.primaryFocus?.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => entry.isMeal
            ? CustomMealScreen(
                selectedDate: widget.selectedDate,
                editingMeal: entry.meal,
                userDatabase: widget.userDatabase,
                foodSearchService: widget.foodSearchService,
                diaryEntryService: widget.diaryEntryService,
                openedFromSaved: true,
              )
            : CustomFoodScreen(
                selectedDate: widget.selectedDate,
                editingFood: entry.food,
                userDatabase: widget.userDatabase,
                foodSearchService: widget.foodSearchService,
                diaryEntryService: widget.diaryEntryService,
                openedFromSaved: true,
              ),
      ),
    );

    if (!mounted) return;
    await _loadItems();
    if (!mounted || result == null) return;
    showSavedNotification(context, result);
  }

  static String _formatKcal(double kcal) =>
      FoodNutritionOverviewCard.formatNumber(kcal, decimals: 1);

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredItems;
    final visible = _showAll
        ? filtered
        : filtered.take(_defaultVisibleLimit).toList();

    return AppFormScaffold(
      header: const AppScreenHeader(
        title: 'Vlastní jídla',
        showDates: false,
      ),
      scrollable: false,
      bodyPadding: EdgeInsets.zero,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageHorizontal,
              AppSpacing.pageVertical,
              AppSpacing.pageHorizontal,
              AppSpacing.itemGap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSearchBar(
                  key: const Key('saved_items_search_field'),
                  controller: _searchController,
                  hintText: 'Hledat ve vlastních...',
                  onChanged: (_) => setState(() {}),
                  onClear: () {
                    _searchController.clear();
                    setState(() {});
                  },
                  trailing: AppEanScanButton(
                    onTap: _onScanEanPressed,
                  ),
                ),
                const SizedBox(height: AppSpacing.itemGap),
                _buildFilterBar(),
                const SizedBox(height: AppSpacing.itemGap),
                Row(
                  children: [
                    Expanded(
                      child: AppSearchResultsHeader(
                        label: 'Uložené položky',
                        count: visible.length,
                      ),
                    ),
                    if (!_showAll && filtered.length > _defaultVisibleLimit)
                      Text(
                        'Limit $_defaultVisibleLimit z ${filtered.length}',
                        style: AppTextStyles.caption,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildListBody(visible),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildFilterChip(
                      key: const Key('saved_filter_all'),
                      label: 'Vše',
                      filter: SavedCustomItemsFilter.all,
                    ),
                    const SizedBox(width: 5),
                    _buildFilterChip(
                      key: const Key('saved_filter_foods'),
                      label: 'Potraviny',
                      filter: SavedCustomItemsFilter.foods,
                    ),
                    const SizedBox(width: 5),
                    _buildFilterChip(
                      key: const Key('saved_filter_meals'),
                      label: 'Recepty',
                      filter: SavedCustomItemsFilter.meals,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.44),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: InkWell(
                key: const Key('saved_items_show_all_checkbox'),
                borderRadius: BorderRadius.circular(AppRadii.chip),
                onTap: () => setState(() => _showAll = !_showAll),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Transform.scale(
                          scale: 1.18,
                          child: Checkbox(
                            value: _showAll,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            activeColor: AppColors.green,
                            side: const BorderSide(
                              color: AppColors.border,
                              width: 1.5,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(5),
                            ),
                            onChanged: (val) =>
                                setState(() => _showAll = val ?? false),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'Ukázat vše',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: AppColors.darkGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required Key key,
    required String label,
    required SavedCustomItemsFilter filter,
  }) {
    final selected = _filter == filter;
    return InkWell(
      key: key,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: () => setState(() => _filter = filter),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.green : AppColors.white,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(
            color: selected ? AppColors.green : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: selected ? AppColors.white : AppColors.darkGreen,
          ),
        ),
      ),
    );
  }

  Widget _buildListBody(List<_SavedItemEntry> visible) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.green),
      );
    }

    if (visible.isEmpty) {
      final hasQuery = _searchController.text.trim().isNotEmpty;
      return AppSearchStatusView(
        icon: hasQuery ? Icons.search_off : Icons.inventory_2_outlined,
        title: hasQuery
            ? 'Žádné položky neodpovídají hledání.'
            : 'Zatím nemáte uložené žádné vlastní položky.',
        subtitle: hasQuery ? 'Zkuste upravit hledaný výraz nebo filtr.' : null,
      );
    }

    return SafeArea(
      top: false,
      child: ListView.separated(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.pageHorizontal,
          0,
          AppSpacing.pageHorizontal,
          AppSpacing.pageVertical,
        ),
        itemCount: visible.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          thickness: 1,
          color: AppColors.border,
        ),
        itemBuilder: (context, index) {
          final item = visible[index];
          return _buildItemTile(item);
        },
      ),
    );
  }

  Widget _buildItemTile(_SavedItemEntry item) {
    final editKey = item.isMeal
        ? Key('edit_custom_meal_${item.id}')
        : Key('edit_custom_food_${item.id}');

    return InkWell(
      key: Key(item.isMeal ? 'saved_meal_${item.id}' : 'saved_food_${item.id}'),
      onTap: () => _openEditor(item),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '${_formatKcal(item.kcalPer100)} kcal',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: AppColors.green,
                        ),
                      ),
                      Text(
                        ' / 100 ${item.unit}',
                        style: const TextStyle(
                          fontSize: 14,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.itemGap),
            Container(
              key: editKey,
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: AppColors.lightGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.edit_outlined,
                size: 19,
                color: AppColors.green,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
