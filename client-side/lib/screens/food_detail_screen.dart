import 'package:flutter/material.dart';

import '../database/user_database.dart';
import '../models/in_memory/food_search_result.dart';
import '../models/tables/diary_entry.dart';
import '../services/diary_entry_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/diary_action_flows.dart';
import '../widgets/food_nutrition_overview_card.dart';
import '../widgets/primitives/app_bottom_sheet.dart';
import '../widgets/primitives/app_card.dart';
import '../widgets/primitives/app_controls.dart';
import '../widgets/primitives/app_form_scaffold.dart';
import '../widgets/primitives/app_text_field.dart';
import '../widgets/save_entry_button.dart';

/// Screen for viewing food details, adjusting amount/meal type,
/// and logging the entry into the food diary.
class FoodDetailScreen extends StatefulWidget {
  final FoodSearchResult food;
  final DateTime? selectedDate;
  final DateTime? createdAt;
  final String initialMealType;
  final double? initialAmount;
  final DiaryEntry? editingEntry;
  final DiaryEntryService? diaryEntryService;
  final UserDatabase? userDatabase;
  final Future<void> Function(DiaryEntry)? onDelete;
  final VoidCallback? onDeleted;

  const FoodDetailScreen({
    super.key,
    required this.food,
    this.selectedDate,
    this.createdAt,
    this.initialMealType = DiaryEntry.breakfast,
    this.initialAmount,
    this.editingEntry,
    this.diaryEntryService,
    this.userDatabase,
    this.onDelete,
    this.onDeleted,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  late final TextEditingController _amountController;
  late final FocusNode _amountFocusNode;
  late bool _isFluidIntake;
  late String _mealType;
  late Map<String, double> _nutrition;

  bool _showDetails = false;
  bool _saving = false;
  String? _amountError;
  String? _error;
  double _dailyGoalKcal = 1950.0;
  double _otherEatenKcal = 0.0;

  DiaryEntryService get _service =>
      widget.diaryEntryService ?? DiaryEntryService();

  UserDatabase get _userDb =>
      widget.userDatabase ??
      widget.diaryEntryService?.userDatabase ??
      UserDatabase.instance;

  bool get _isLiquid => widget.food.unit.trim().toLowerCase() == 'ml';

  int get _displayAmount {
    final text = _amountController.text.trim();
    if (text.isEmpty) return 100;
    final parsed = int.tryParse(text);
    return parsed != null && parsed > 0 ? parsed : 0;
  }

  @override
  void initState() {
    super.initState();
    final editing = widget.editingEntry;
    _isFluidIntake =
        editing != null ? (_isLiquid && editing.isFluidIntake) : _isLiquid;
    final startMealType = editing?.mealType ?? widget.initialMealType;
    _mealType = DiaryEntry.allowedMealTypes.contains(startMealType)
        ? startMealType
        : DiaryEntry.breakfast;
    final startAmount = editing?.amount ?? widget.initialAmount;
    _amountController = TextEditingController(
      text: startAmount != null ? _formatInputAmount(startAmount) : '',
    );
    _amountFocusNode = FocusNode();
    _nutrition = widget.food.nutritionFor(startAmount ?? 100);
    _amountController.addListener(_onAmountChanged);
    _loadDailyGoalContext();
  }

  @override
  void didUpdateWidget(covariant FoodDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDate != widget.selectedDate ||
        oldWidget.editingEntry?.id != widget.editingEntry?.id ||
        oldWidget.userDatabase != widget.userDatabase ||
        oldWidget.diaryEntryService != widget.diaryEntryService) {
      _loadDailyGoalContext();
    }
  }

  Future<void> _loadDailyGoalContext() async {
    final editing = widget.editingEntry;
    final targetDate =
        (editing != null ? DateTime.tryParse(editing.date) : null) ??
            widget.selectedDate ??
            DateTime.now();
    final dateKey = DiaryActionFlows.formatDateKey(targetDate);

    try {
      final profile = await _userDb.getUserProfile();
      final entries = await _userDb.getDiaryEntriesByDate(dateKey);
      final otherKcal = entries
          .where((e) => editing?.id == null || e.id != editing!.id)
          .fold<double>(0.0, (sum, e) => sum + e.kcal);
      if (!mounted) return;
      setState(() {
        _dailyGoalKcal = profile?.dailyKcalGoal ?? 1950.0;
        _otherEatenKcal = otherKcal;
      });
    } catch (_) {
      // Keep default daily goal and zero eaten calories in isolated tests.
    }
  }

  @override
  void dispose() {
    _amountFocusNode.dispose();
    _amountController.removeListener(_onAmountChanged);
    _amountController.dispose();
    super.dispose();
  }

  static String _formatInputAmount(double value) {
    if (value <= 0) return '';
    return value.round().toString();
  }

  /// Formats a number with Czech decimal comma, trimming trailing zeros.
  static String _formatNumber(double? value, {int decimals = 1}) =>
      FoodNutritionOverviewCard.formatNumber(value, decimals: decimals);

  void _onAmountChanged() {
    final text = _amountController.text.trim();
    setState(() {
      _amountError = null;
      _error = null;
      if (text.isEmpty) {
        _nutrition = widget.food.nutritionFor(100);
      } else {
        final parsed = int.tryParse(text);
        if (parsed != null && parsed > 0) {
          _nutrition = widget.food.nutritionFor(parsed.toDouble());
        } else {
          _nutrition = widget.food.nutritionFor(0);
        }
      }
    });
  }

  Future<void> _pickMealType() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final chosen = await showAppBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.white,
      builder: (sheetContext) {
        return AppBottomSheet(
          showHandle: true,
          title: 'Zařadit do jídla',
          titleSpacing: AppSpacing.itemGap,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageHorizontal,
            10,
            AppSpacing.pageHorizontal,
            AppSpacing.pageVertical,
          ),
          trailing: InkWell(
            onTap: () => Navigator.pop(sheetContext),
            borderRadius: BorderRadius.circular(18),
            child: Container(
              width: 34,
              height: 34,
              decoration: const BoxDecoration(
                color: AppColors.foodCardBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.close,
                size: 18,
                color: AppColors.darkGreen,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < DiaryEntry.allowedMealTypes.length; i++) ...[
                if (i > 0 &&
                    DiaryEntry.allowedMealTypes[i] != _mealType &&
                    DiaryEntry.allowedMealTypes[i - 1] != _mealType)
                  const Divider(height: 1, color: AppColors.border),
                _mealOptionTile(
                  sheetContext,
                  DiaryEntry.allowedMealTypes[i],
                ),
              ],
            ],
          ),
        );
      },
    );

    if (chosen != null && mounted) {
      setState(() {
        _mealType = chosen;
      });
    }
  }

  Widget _mealOptionTile(BuildContext sheetContext, String meal) {
    final isSelected = meal == _mealType;
    return InkWell(
      onTap: () => Navigator.pop(sheetContext, meal),
      borderRadius: BorderRadius.circular(AppRadii.button),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.lightGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                meal,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
            if (isSelected)
              const Icon(Icons.check, size: 20, color: AppColors.green),
          ],
        ),
      ),
    );
  }

  String? _formatAmountError(List<DiaryEntryError> errors) {
    if (errors.contains(DiaryEntryError.invalidAmount)) {
      return 'Minimální množství je 1 ${widget.food.unit}.';
    }
    if (errors.contains(DiaryEntryError.amountTooLarge)) {
      return 'Maximální množství je 20000 ${widget.food.unit}.';
    }
    if (errors.contains(DiaryEntryError.invalidAmountFormat)) {
      return 'Zadejte prosím platné množství.';
    }
    return null;
  }

  String? _formatGeneralError(List<DiaryEntryError> errors) {
    if (errors.contains(DiaryEntryError.foodInactive)) {
      return 'Tuto potravinu již nelze zapsat do deníku.';
    }
    if (errors.contains(DiaryEntryError.invalidDate)) {
      return 'Neplatné datum záznamu.';
    }
    if (errors.contains(DiaryEntryError.invalidMealType)) {
      return 'Vyberte platný typ jídla.';
    }
    if (errors.contains(DiaryEntryError.noFoodSelected)) {
      return 'Záznam se nepodařilo uložit.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    final editing = widget.editingEntry;
    final parsedAmount = int.tryParse(_amountController.text.trim());
    final effectiveFluid = _isLiquid ? _isFluidIntake : false;
    if (editing != null &&
        parsedAmount != null &&
        parsedAmount >= DiaryEntryService.minAmount &&
        parsedAmount <= DiaryEntryService.maxAmount &&
        parsedAmount.toDouble() == editing.amount &&
        _mealType == editing.mealType &&
        effectiveFluid == editing.isFluidIntake) {
      await Navigator.maybePop(context);
      return;
    }

    setState(() {
      _saving = true;
      _amountError = null;
      _error = null;
    });

    final d = widget.selectedDate ?? DateTime.now();
    final dateStr =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    try {
      final result = editing != null
          ? await _service.updateEntry(
              existingEntry: editing,
              selectedFood: widget.food,
              amountText: _amountController.text,
              mealType: _mealType,
              isFluidIntake: effectiveFluid,
            )
          : await _service.saveEntry(
              selectedFood: widget.food,
              amountText: _amountController.text,
              mealType: _mealType,
              date: dateStr,
              isFluidIntake: effectiveFluid,
            );

      if (!mounted) return;

      if (result.isValid) {
        final popped = await Navigator.maybePop(context, result.entry);
        if (!popped && mounted) {
          DiaryActionFlows.redirectToTodayDiaryAfterFoodSave(
            context,
            diaryEntryService: widget.diaryEntryService,
          );
        }
      } else {
        final amountError = _formatAmountError(result.errors);
        final generalError = _formatGeneralError(result.errors);
        setState(() {
          _saving = false;
          _amountError = amountError;
          _error = generalError ??
              (amountError == null ? 'Záznam se nepodařilo uložit.' : null);
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Záznam se nepodařilo uložit do deníku.';
      });
    }
  }

  Future<void> _confirmAndDelete() async {
    final editing = widget.editingEntry;
    if (_saving || editing == null) return;
    FocusScope.of(context).unfocus();

    final confirmed = await showDeleteConfirmDialog(
      context,
      title: 'Smazat záznam?',
      message: 'Opravdu chcete odstranit záznam „${editing.foodName}“ z deníku?',
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.onDelete != null) {
        await widget.onDelete!(editing);
      } else {
        final id = editing.id;
        if (id == null) {
          throw StateError('Missing diary entry id');
        }
        final deletedRows = await _userDb.deleteDiaryEntry(id);
        if (deletedRows <= 0) {
          throw StateError('Diary entry no longer exists');
        }
      }
      if (!mounted) return;
      widget.onDeleted?.call();
      await Navigator.maybePop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Záznam se nepodařilo smazat.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.editingEntry;
    final headerDate = widget.createdAt ??
        (editing != null ? DateTime.tryParse(editing.date) : null) ??
        widget.selectedDate;

    return AppFormScaffold(
      header: AppScreenHeader(
        title: 'Zápis jídla',
        createdAt: headerDate,
        onBack: () {
          if (!_saving) Navigator.maybePop(context);
        },
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFoodCard(),
          const SizedBox(height: AppSpacing.sectionGap),
          _buildAmountField(),
          if (_isLiquid) ...[
            const SizedBox(height: 14),
            AppCheckTile(
              label: 'Započítat do tekutin',
              checked: _isFluidIntake,
              enabled: !_saving,
              onTap: () => setState(() => _isFluidIntake = !_isFluidIntake),
            ),
          ],
          const SizedBox(height: AppSpacing.itemGap),
          AppSelectorRow(
            label: 'Zařadit do: ',
            value: _mealType,
            enabled: !_saving,
            onTap: _pickMealType,
          ),
          const SizedBox(height: 14),
          _buildNutritionCard(),
        ],
      ),
      footer: editing != null
          ? AppActionFooter(
              secondaryButtonKey: const Key('food_detail_delete_entry_button'),
              secondaryLabel: 'Smazat záznam',
              secondaryDestructive: true,
              onSecondaryPressed: _confirmAndDelete,
              primaryButtonKey: const Key('food_detail_save_button'),
              primaryLabel: 'Uložit změny',
              onPrimaryPressed: _save,
              loading: _saving,
              errorMessage: _error,
            )
          : SaveEntryButton(
              onPressed: _save,
              loading: _saving,
              errorMessage: _error,
              label: 'Zapsat do deníku',
            ),
    );
  }

  Widget _buildFoodCard() {
    return AppTintedBanner(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.food.name,
            style: AppTextStyles.cardTitle,
          ),
          const SizedBox(height: 4),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text:
                      '${_formatNumber(widget.food.kcalPer100, decimals: 0)} kcal',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.green,
                  ),
                ),
                TextSpan(
                  text: ' / 100 ${widget.food.unit}',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAmountField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Množství', style: AppTextStyles.fieldLabel),
        const SizedBox(height: 6),
        AppTextField(
          controller: _amountController,
          focusNode: _amountFocusNode,
          enabled: !_saving,
          keyboardType: TextInputType.number,
          inputFormatters: [PositiveIntegerInputFormatter()],
          textInputAction: TextInputAction.done,
          hintText: '100',
          suffixText: widget.food.unit,
          textAlign: TextAlign.left,
          numericUnitStyle: true,
          errorText: _amountError,
          focusedErrorBorderColor: Theme.of(context).colorScheme.error,
          contentPadding: const EdgeInsets.fromLTRB(
            AppSpacing.inputHorizontal,
            AppSpacing.inputVertical,
            4,
            AppSpacing.inputVertical,
          ),
        ),
      ],
    );
  }

  Widget _buildNutritionCard() {
    return FoodNutritionOverviewCard(
      amount: _displayAmount,
      unit: widget.food.unit,
      kcal: _nutrition['kcal'],
      proteinG: _nutrition['protein_g'],
      carbsG: _nutrition['carbs_g'],
      sugarsG: _nutrition['sugars_g'],
      fatG: _nutrition['fat_g'],
      saturatedFatG: _nutrition['saturated_fat_g'],
      fibersG: _nutrition['fibers_g'],
      saltG: _nutrition['salt_g'],
      dailyGoalKcal: _dailyGoalKcal,
      otherEatenKcal: _otherEatenKcal,
      showDetails: _showDetails,
      onToggleDetails: () => setState(() => _showDetails = !_showDetails),
    );
  }
}
