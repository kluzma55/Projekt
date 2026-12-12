import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/in_memory/food_search_result.dart';
import '../models/tables/diary_entry.dart';
import '../services/diary_entry_service.dart';
import '../services/food_search_service.dart';
import '../widgets/app_colors.dart';
import '../widgets/app_screen_header.dart';
import 'food_detail_screen.dart';
import 'custom_items_screen.dart';
import '../models/tables/custom_food.dart';

class EanScannerScreen extends StatefulWidget {
  final DateTime? selectedDate;
  final String initialMealType;
  final FoodSearchService? foodSearchService;
  final DiaryEntryService? diaryEntryService;
  final bool returnEanOnly;
  
  const EanScannerScreen({
    super.key,
    this.selectedDate,
    this.initialMealType = DiaryEntry.breakfast,
    this.foodSearchService,
    this.diaryEntryService,
    this.returnEanOnly = false,
  });

  @override
  State<EanScannerScreen> createState() => _EanScannerScreenState();
}

class _EanScannerScreenState extends State<EanScannerScreen> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    formats: const [BarcodeFormat.ean13, BarcodeFormat.ean8],
  );

  bool _isProcessing = false;

  FoodSearchService get _searchService =>
      widget.foodSearchService ?? FoodSearchService();

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  /// Ověří délku (8 nebo 13 číslic) a kontrolní číslici (modulo 10),
  /// aby se nenaskenoval vadný nebo neúplný čárový kód.
  bool _isValidEan(String code) {
    final trimmed = code.trim();
    if (!RegExp(r'^\d{8}$|^\d{13}$').hasMatch(trimmed)) {
      return false;
    }

    int sum = 0;
    final length = trimmed.length;
    for (int i = 0; i < length - 1; i++) {
      final digit = int.parse(trimmed[i]);
      final weight = ((length - 1 - i) % 2 == 1) ? 3 : 1;
      sum += digit * weight;
    }

    final expectedCheckDigit = (10 - (sum % 10)) % 10;
    final actualCheckDigit = int.parse(trimmed[length - 1]);
    return expectedCheckDigit == actualCheckDigit;
  }

  Future<void> _onBarcodeDetected(BarcodeCapture capture) async {
    if (_isProcessing) return;

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue?.trim();
      if (rawValue == null || !_isValidEan(rawValue)) {
        continue;
      }

      await _handleValidEan(rawValue);
      break;
    }
  }

Future<void> _handleValidEan(String ean) async {
    setState(() => _isProcessing = true);
    await _scannerController.stop();

    if (widget.returnEanOnly) {
      if (mounted) Navigator.pop(context, ean);
      return;
    }

    try {
      final matches = await _searchService.searchByEan(ean);
      if (!mounted) return;

      if (matches.isNotEmpty) {
        await _openFoodDetail(matches.first);
      } else {
        await _showNotFoundDialog(ean);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chyba při vyhledávání EAN kódu v databázi.'),
          duration: Duration(milliseconds: 2500),
        ),
      );
      await _resumeScanning();
    }
  }

  Future<void> _resumeScanning() async {
    if (!mounted) return;
    setState(() => _isProcessing = false);
    await _scannerController.start();
  }

  Future<void> _openFoodDetail(FoodSearchResult food) async {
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

    if (!mounted) return;
    if (savedEntry != null) {
      Navigator.pop(context, savedEntry);
    } else {
      await _resumeScanning();
    }
  }

  Future<void> _showNotFoundDialog(String ean) async {
    final createCustom = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Produkt nenalezen',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.darkGreen,
          ),
        ),
        content: Text(
          'Produkt s EAN kódem $ean nebyl v databázi nalezen. Chcete si vytvořit vlastní produkt s předvyplněným EAN kódem?',
          style: const TextStyle(color: AppColors.darkGreen),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Zpět na skenování',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.green,
              foregroundColor: AppColors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Vytvořit produkt'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (createCustom == true) {
      await _openCreateCustomFood(ean);
    } else {
      await _resumeScanning();
    }
  }

Future<void> _openCreateCustomFood(String prefilledEan) async {
    final createdFood = await Navigator.push<CustomFood>(
      context,
      MaterialPageRoute(
        builder: (screenContext) => CustomItemsScreen(
          selectedDate: widget.selectedDate,
          foodSearchService: widget.foodSearchService,
          diaryEntryService: widget.diaryEntryService,
          initialTab: CustomItemTab.food,
          initialEan: prefilledEan,
          onFoodSaved: (savedFood) {
            Navigator.pop(screenContext, savedFood);
          },
        ),
      ),
    );

    if (!mounted) return;

    if (createdFood != null && createdFood.id != null) {
      final searchResult = FoodSearchResult(
        id: createdFood.id!,
        name: createdFood.name,
        source: FoodSource.custom,
        kcalPer100: createdFood.kcalPer100,
        proteinPer100: createdFood.proteinG,
        carbsPer100: createdFood.carbsG,
        fatPer100: createdFood.fatG,
        sugarsPer100: createdFood.sugarsG,
        saturatedFatPer100: createdFood.saturatedFatG,
        fibersPer100: createdFood.fibersG,
        saltPer100: createdFood.saltG,
        unit: createdFood.unit,
        ean: createdFood.ean,
      );
      await _openFoodDetail(searchResult);
    } else {
      await _resumeScanning();
    }
  }

  Future<void> _openManualEanSheet() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    await _scannerController.stop();

    if (!mounted) return;

    final controller = TextEditingController();
    String? validationError;

    final manualEan = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Ruční zadání EAN kódu',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(13),
                    ],
                    decoration: InputDecoration(
                      hintText: 'Zadejte 8 nebo 13 číslic EAN',
                      errorText: validationError,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          child: const Text('Zpět'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.green,
                            foregroundColor: AppColors.white,
                          ),
                          onPressed: () {
                            final input = controller.text.trim();
                            if (!_isValidEan(input)) {
                              setSheetState(() {
                                validationError =
                                    'Neplatný EAN kód (zkontrolujte délku a číslice).';
                              });
                              return;
                            }
                            Navigator.pop(sheetContext, input);
                          },
                          child: const Text('Vyhledat'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (!mounted) return;

    if (manualEan != null) {
      await _handleValidEan(manualEan);
    } else {
      await _resumeScanning();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          const AppScreenHeader(
            title: 'Skenovat EAN',
            showDates: false,
          ),
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(
                  controller: _scannerController,
                  onDetect: _onBarcodeDetected,
                ),
                Container(
                  width: 260,
                  height: 150,
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.green, width: 3),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                Positioned(
                  bottom: 20,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Namiřte kameru na čárový kód produktu',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ),
                ),
                if (_isProcessing)
                  Container(
                    color: Colors.black45,
                    child: const Center(
                      child: CircularProgressIndicator(color: AppColors.green),
                    ),
                  ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isProcessing ? null : _openManualEanSheet,
                  icon: const Icon(Icons.keyboard_alt_outlined),
                  label: const Text('Zadat EAN ručně'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.green,
                    foregroundColor: AppColors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}