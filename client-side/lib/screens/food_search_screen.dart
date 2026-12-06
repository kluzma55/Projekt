import 'dart:async';

import 'package:flutter/material.dart';

import '../models/tables/diary_entry.dart';
import '../models/in_memory/food_search_result.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/diary_action_flows.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_search_bar.dart';
import '../widgets/primitives/app_search_states.dart';
import 'food_detail_screen.dart';
import 'ean_scanner_screen.dart';

/// Search screen for finding catalog and custom foods to log into the diary.
///
/// Uses [AppScreenHeader] with [AppScreenHeader.showDates] set to `false`
/// pinned at the top, a fixed search bar + results count below it, and a
/// scrollable results list in the middle.
class FoodSearchScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final String initialMealType;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;

  const FoodSearchScreen({
    super.key,
    this.selectedDate,
    this.initialMealType = DiaryEntry.breakfast,
    this.foodSearchService,
    this.diaryEntryService,
  });

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  static const int _searchLimit = 50;

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  Timer? _debounce;
  int _searchToken = 0;
  bool _loading = false;
  String? _error;
  List<FoodSearchResult> _results = const [];

  FoodSearchService get _searchService =>
      widget.foodSearchService ?? FoodSearchService();

  @override
  void dispose() {
    _debounce?.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _searchToken++;
      setState(() {
        _loading = false;
        _error = null;
        _results = const [];
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 120), () {
      _runSearch(value);
    });
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _searchToken++;
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = null;
        _results = const [];
      });
      return;
    }

    final token = ++_searchToken;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final items = await _searchService.searchByName(
        trimmed,
        limit: _searchLimit,
      );
      if (!mounted || token != _searchToken) return;
      setState(() {
        _results = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token != _searchToken) return;
      setState(() {
        _loading = false;
        _error = 'Nepodařilo se načíst seznam potravin.';
      });
    }
  }

  void _clearQuery() {
    _searchController.clear();
    _debounce?.cancel();
    _searchToken++;
    setState(() {
      _loading = false;
      _error = null;
      _results = const [];
    });
  }

  void _finishWithSavedEntry(DiaryEntry savedEntry) {
    if (Navigator.canPop(context)) {
      Navigator.pop(context, savedEntry);
      return;
    }
    DiaryActionFlows.redirectToTodayDiaryAfterFoodSave(
      context,
      foodSearchService: widget.foodSearchService,
      diaryEntryService: widget.diaryEntryService,
    );
  }

  Future<void> _onScanEanPressed() async {
    FocusScope.of(context).unfocus();
    final savedEntry = await Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => EanScannerScreen(
          selectedDate: widget.selectedDate,
          initialMealType: widget.initialMealType,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
        ),
      ),
    );

    if (savedEntry != null && mounted) {
      _finishWithSavedEntry(savedEntry);
    }
  }

  Future<void> _openDetail(FoodSearchResult food) async {
    FocusScope.of(context).unfocus();
    final savedEntry = await Navigator.push<DiaryEntry>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodDetailScreen(
          food: food,
          selectedDate: widget.selectedDate,
          initialMealType: widget.initialMealType,
          diaryEntryService: widget.diaryEntryService,
        ),
      ),
    );

    if (savedEntry != null && mounted) {
      _finishWithSavedEntry(savedEntry);
    }
  }

  static String _formatKcal(double kcal) {
    if (kcal == kcal.roundToDouble()) {
      return kcal.toInt().toString();
    }
    return kcal.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    return AppFormScaffold(
      header: const AppScreenHeader(
        title: 'Hledat jídlo',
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
                _buildSearchBar(),
                const SizedBox(height: 18),
                _buildResultsHeader(),
              ],
            ),
          ),
          Expanded(
            child: _buildResultsBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return AppSearchBar(
      controller: _searchController,
      focusNode: _searchFocusNode,
      hintText: 'Hledat potravinu...',
      onChanged: _onQueryChanged,
      onClear: _clearQuery,
      onSubmitted: (val) {
        _debounce?.cancel();
        _runSearch(val);
      },
      trailing: InkWell(
        onTap: _onScanEanPressed,
        borderRadius: const BorderRadius.horizontal(
          right: Radius.circular(AppRadii.pill),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 108),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.qr_code_scanner,
                  size: 20,
                  color: AppColors.darkGreen,
                ),
                SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Skenovat EAN',
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: AppColors.darkGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultsHeader() {
    if (_searchController.text.trim().isEmpty) {
      return const SizedBox.shrink();
    }
    return AppSearchResultsHeader(
      label: 'Nalezená jídla',
      count: _results.length,
    );
  }

  Widget _buildResultsBody() {
    if (_searchController.text.trim().isEmpty) {
      return const AppSearchStatusView(
        icon: Icons.search,
        title: 'Začněte psát název potraviny.',
      );
    }

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.green),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: AppColors.muted),
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return const AppSearchStatusView(
        icon: Icons.search_off,
        title: 'Nebyla nalezena žádná jídla.',
        subtitle: 'Zkuste upravit hledaný výraz.',
        titleColor: AppColors.darkGreen,
        titleWeight: FontWeight.w600,
      );
    }

    return SafeArea(
      top: false,
      child: ListView.separated(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        itemCount: _results.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          thickness: 1,
          color: AppColors.border,
        ),
        itemBuilder: (context, index) {
          final item = _results[index];
          return _buildResultTile(item);
        },
      ),
    );
  }

  Widget _buildResultTile(FoodSearchResult item) {
    return InkWell(
      onTap: () => _openDetail(item),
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
            const SizedBox(width: 12),
            const AppSearchResultChevron(),
          ],
        ),
      ),
    );
  }
}
