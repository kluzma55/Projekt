import 'package:flutter/material.dart';

import '../models/in_memory/food_search_result.dart';
import '../models/tables/diary_entry.dart';
import '../services/diary_entry_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import '../widgets/app_tokens.dart';
import '../widgets/diary_action_flows.dart';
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
  final double initialAmount;
  final DiaryEntry? editingEntry;
  final DiaryEntryService? diaryEntryService;

  const FoodDetailScreen({
    super.key,
    required this.food,
    this.selectedDate,
    this.createdAt,
    this.initialMealType = DiaryEntry.breakfast,
    this.initialAmount = 100,
    this.editingEntry,
    this.diaryEntryService,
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
  String? _error;

  DiaryEntryService get _service =>
      widget.diaryEntryService ?? DiaryEntryService();

  bool get _isLiquid => widget.food.unit.trim().toLowerCase() == 'ml';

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
      text: _formatInputAmount(startAmount),
    );
    _amountFocusNode = FocusNode();
    _nutrition = widget.food.nutritionFor(startAmount);
    _amountController.addListener(_onAmountChanged);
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
  static String _formatNumber(double? value, {int decimals = 1}) {
    if (value == null) return '-';
    final fixed = value.toStringAsFixed(decimals);
    final trimmed = fixed.contains('.')
        ? fixed.replaceFirst(RegExp(r'\.?0+$'), '')
        : fixed;
    return trimmed.replaceAll('.', ',');
  }

  void _onAmountChanged() {
    final parsed = int.tryParse(_amountController.text.trim());
    setState(() {
      _error = null;
      if (parsed != null && parsed > 0) {
        _nutrition = widget.food.nutritionFor(parsed.toDouble());
      } else {
        _nutrition = widget.food.nutritionFor(0);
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

  String? get _inlineAmountWarning {
    final text = _amountController.text.trim();
    if (text.isEmpty) return null;
    final parsed = int.tryParse(text);
    if (parsed != null && parsed < DiaryEntryService.minAmount) {
      return 'Minimální množství je 1 ${widget.food.unit}.';
    }
    if (parsed != null && parsed > DiaryEntryService.maxAmount) {
      return 'Maximální množství je 20000 ${widget.food.unit}.';
    }
    return null;
  }

  String _formatErrors(List<DiaryEntryError> errors) {
    if (errors.contains(DiaryEntryError.foodInactive)) {
      return 'Tuto potravinu již nelze zapsat do deníku.';
    }
    if (errors.contains(DiaryEntryError.invalidAmount)) {
      return 'Minimální množství je 1 ${widget.food.unit}.';
    }
    if (errors.contains(DiaryEntryError.amountTooLarge)) {
      return 'Maximální množství je 20000 ${widget.food.unit}.';
    }
    if (errors.contains(DiaryEntryError.invalidAmountFormat)) {
      return 'Zadejte prosím platné množství.';
    }
    if (errors.contains(DiaryEntryError.invalidDate)) {
      return 'Neplatné datum záznamu.';
    }
    if (errors.contains(DiaryEntryError.invalidMealType)) {
      return 'Vyberte platný typ jídla.';
    }
    return 'Záznam se nepodařilo uložit.';
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _saving = true;
      _error = null;
    });

    final d = widget.selectedDate ?? DateTime.now();
    final dateStr =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    try {
      final editing = widget.editingEntry;
      final result = editing != null
          ? await _service.updateEntry(
              existingEntry: editing,
              selectedFood: widget.food,
              amountText: _amountController.text,
              mealType: _mealType,
              isFluidIntake: _isLiquid ? _isFluidIntake : false,
            )
          : await _service.saveEntry(
              selectedFood: widget.food,
              amountText: _amountController.text,
              mealType: _mealType,
              date: dateStr,
              isFluidIntake: _isLiquid ? _isFluidIntake : false,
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
        setState(() {
          _saving = false;
          _error = _formatErrors(result.errors);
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
          if (editing != null) {
            Navigator.maybePop(context);
          } else {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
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
      footer: SaveEntryButton(
        onPressed: _save,
        loading: _saving,
        errorMessage: _error,
        label: editing != null ? 'Uložit změny' : 'Zapsat do deníku',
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
          hintStyle: AppTextStyles.inputHint,
          suffixText: widget.food.unit,
        ),
        if (_inlineAmountWarning != null) ...[
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Text(
              _inlineAmountWarning!,
              style: const TextStyle(
                color: AppColors.errorRed,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildNutritionCard() {
    return AppCard(
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * 0.5,
                    ),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Energie',
                        maxLines: 1,
                        style: AppTextStyles.cardTitle,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _formatNumber(_nutrition['kcal'], decimals: 0),
                            style: AppTextStyles.cardTitle,
                          ),
                          const Text(
                            ' kcal',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: AppColors.darkGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          const Divider(color: AppColors.border, height: 20),
          if (!_showDetails)
            IntrinsicHeight(
              child: Row(
                children: [
                  _macroColumn(
                    'Bílkoviny',
                    _nutrition['protein_g'],
                    labelColor: AppColors.macroProteinOver,
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.border,
                    indent: 6,
                    endIndent: 2,
                  ),
                  _macroColumn(
                    'Sacharidy',
                    _nutrition['carbs_g'],
                    labelColor: AppColors.macroCarbsOver,
                  ),
                  const VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: AppColors.border,
                    indent: 6,
                    endIndent: 2,
                  ),
                  _macroColumn(
                    'Tuky',
                    _nutrition['fat_g'],
                    labelColor: AppColors.macroFatOver,
                  ),
                ],
              ),
            )
          else ...[
            _detailRow(
              'Bílkoviny',
              _nutrition['protein_g'],
              labelColor: AppColors.macroProteinOver,
            ),
            const Divider(color: AppColors.border, height: 14),
            _detailRow(
              'Sacharidy',
              _nutrition['carbs_g'],
              labelColor: AppColors.macroCarbsOver,
            ),
            const SizedBox(height: 4),
            _detailRow('z toho cukry', _nutrition['sugars_g'], indented: true),
            const Divider(color: AppColors.border, height: 14),
            _detailRow(
              'Tuky',
              _nutrition['fat_g'],
              labelColor: AppColors.macroFatOver,
            ),
            const SizedBox(height: 4),
            _detailRow(
              'z toho nasycené mastné kyseliny',
              _nutrition['saturated_fat_g'],
              indented: true,
            ),
            const Divider(color: AppColors.border, height: 14),
            _detailRow('Vláknina', _nutrition['fibers_g']),
            const Divider(color: AppColors.border, height: 14),
            _detailRow('Sůl', _nutrition['salt_g'], decimals: 2),
          ],
          const SizedBox(height: 14),
          InkWell(
            onTap: () => setState(() => _showDetails = !_showDetails),
            borderRadius: BorderRadius.circular(AppRadii.banner),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.lightGreen,
                borderRadius: BorderRadius.circular(AppRadii.banner),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _showDetails ? 'Skrýt podrobnosti' : 'Zobrazit podrobnosti',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 18,
                    color: AppColors.border,
                  ),
                  const SizedBox(width: AppSpacing.smallGap),
                  Icon(
                    _showDetails
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: AppColors.green,
                    size: 22,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroColumn(String label, double? value, {Color? labelColor}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight:
                      labelColor != null ? FontWeight.w600 : FontWeight.w400,
                  color: labelColor ?? AppColors.muted,
                ),
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '${_formatNumber(value)} g',
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkGreen,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(
    String label,
    double? value, {
    bool indented = false,
    int decimals = 1,
    Color? labelColor,
  }) {
    final text =
        value == null ? '- g' : '${_formatNumber(value, decimals: decimals)} g';
    return AppKeyValueRow(
      label: label,
      value: text,
      indented: indented,
      labelStyle: labelColor != null
          ? TextStyle(
              fontSize: 15,
              color: labelColor,
              fontWeight: FontWeight.w600,
            )
          : null,
    );
  }
}
