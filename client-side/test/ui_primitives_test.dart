import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/in_memory/food_search_result.dart';
import 'package:calculate/models/tables/activity.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/screens/catalog_activity_screen.dart';
import 'package:calculate/screens/custom_activity_screen.dart';
import 'package:calculate/screens/food_detail_screen.dart';
import 'package:calculate/screens/food_search_screen.dart';
import 'package:calculate/services/food_search_service.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_screen_header.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/app_tokens.dart';
import 'package:calculate/widgets/bottom_navigation.dart';
import 'package:calculate/widgets/primitives/app_card.dart';
import 'package:calculate/widgets/primitives/app_controls.dart';
import 'package:calculate/widgets/primitives/app_equal_row.dart';
import 'package:calculate/widgets/primitives/app_form_scaffold.dart';
import 'package:calculate/widgets/primitives/app_labeled_input_row.dart';
import 'package:calculate/widgets/primitives/app_search_bar.dart';
import 'package:calculate/widgets/primitives/app_segmented_tabs.dart';
import 'package:calculate/widgets/primitives/app_selectable_button.dart';
import 'package:calculate/widgets/primitives/app_text_field.dart';
import 'package:calculate/widgets/save_entry_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyFoodSearchService extends FoodSearchService {
  @override
  Future<List<FoodSearchResult>> searchByName(String query, {int? limit}) async =>
      const [];
}

class _FixedFoodSearchService extends FoodSearchService {
  final List<FoodSearchResult> results;

  _FixedFoodSearchService(this.results);

  @override
  Future<List<FoodSearchResult>> searchByName(String query, {int? limit}) async =>
      results;
}

class _FakeActivityDatabase implements UserDatabase {
  final List<Activity> activities;

  _FakeActivityDatabase(this.activities);

  @override
  Future<List<Activity>> getAllActivities() async => activities;

  @override
  Future<UserProfile?> getUserProfile() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  void setNarrowHighScaleSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  testWidgets('AppFormScaffold supports header, content, and optional footer variants',
      (tester) async {
    // 1. Header + body + SaveEntryButton footer
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: AppFormScaffold(
          header: const AppScreenHeader(title: 'Test', showDates: false),
          body: const Text('Obsah'),
          footer: SaveEntryButton(onPressed: () {}),
        ),
      ),
    );
    expect(find.text('Test'), findsOneWidget);
    expect(find.text('Obsah'), findsOneWidget);
    expect(find.text('Zapsat do deníku'), findsOneWidget);

    // 2. Header + non-scrollable body + no footer (like FoodSearchScreen)
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AppFormScaffold(
          header: AppScreenHeader(title: 'Hledat', showDates: false),
          scrollable: false,
          body: Center(child: Text('Seznam')),
        ),
      ),
    );
    expect(find.text('Hledat'), findsOneWidget);
    expect(find.text('Seznam'), findsOneWidget);
    expect(find.text('Zapsat do deníku'), findsNothing);

    // 3. No header + body + navbar footer (like TodayScreen)
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const AppFormScaffold(
          useSafeAreaForBody: true,
          body: Text('Dnes'),
          footer: AppBottomNavigation(selectedIndex: 0),
        ),
      ),
    );
    expect(find.text('Dnes'), findsNWidgets(2)); // body + navbar item
  });

  testWidgets('AppSelectableButton applies configurable active and idle colors',
      (tester) async {
    bool selected = false;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: AppSelectableButton(
                selected: selected,
                backgroundColor: AppColors.white,
                selectedBackgroundColor: AppColors.lightGreen,
                borderColor: AppColors.border,
                selectedBorderColor: AppColors.green,
                onPressed: () => setState(() => selected = !selected),
                child: const Text('100 g'),
              ),
            );
          },
        ),
      ),
    );

    var btn = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(btn.style?.backgroundColor?.resolve({}), AppColors.white);
    expect(btn.style?.side?.resolve({})?.color, AppColors.border);

    await tester.tap(find.text('100 g'));
    await tester.pumpAndSettle();

    btn = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
    expect(btn.style?.backgroundColor?.resolve({}), AppColors.lightGreen);
    expect(btn.style?.side?.resolve({})?.color, AppColors.green);
  });

  testWidgets('AppSegmentedTabs switches active tab and respects enabled flag',
      (tester) async {
    int current = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            return Scaffold(
              body: AppSegmentedTabs(
                tabs: const ['Ze seznamu', 'Vlastní aktivita'],
                selectedIndex: current,
                onChanged: (idx) => setState(() => current = idx),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('Vlastní aktivita'));
    await tester.pumpAndSettle();
    expect(current, 1);

    await tester.tap(find.text('Ze seznamu'));
    await tester.pumpAndSettle();
    expect(current, 0);
  });

  testWidgets(
      'AppLabeledInputRow, CustomActivityScreen, FoodDetailScreen, and FoodSearchScreen scale on 320px width with 1.4x text scale without overflow',
      (tester) async {
    setNarrowHighScaleSurface(tester);

    final controller = TextEditingController();
    addTearDown(controller.dispose);

    // 1. CustomActivityScreen at 320x568 with 1.4x font scaling
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: CustomActivityScreen(onSave: (_) async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppLabeledInputRow), findsNWidgets(3));
    expect(find.text('Vydaná energie'), findsOneWidget);

    // 2. FoodDetailScreen at 320x568 with 1.4x font scaling
    const milk = FoodSearchResult(
      id: 1,
      name: 'Polotučné mléko',
      unit: 'ml',
      source: FoodSource.catalog,
      kcalPer100: 47,
      proteinPer100: 3.3,
      carbsPer100: 4.8,
      fatPer100: 1.5,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: FoodDetailScreen(food: milk),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Zápis jídla'), findsOneWidget);

    // 3. FoodSearchScreen at 320x568 with 1.4x font scaling
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: FoodSearchScreen(foodSearchService: _EmptyFoodSearchService()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hledat jídlo'), findsOneWidget);
  });

  testWidgets(
      'AppSearchBar renders identical height and borderless inner TextField on FoodSearchScreen and CatalogActivityScreen',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FoodSearchScreen(foodSearchService: _EmptyFoodSearchService()),
      ),
    );
    await tester.pumpAndSettle();

    final foodSearchSize = tester.getSize(find.byType(AppSearchBar));
    final foodInnerField = tester.widget<TextField>(find.byType(TextField));
    expect(foodInnerField.decoration?.enabledBorder, InputBorder.none);
    expect(foodInnerField.decoration?.focusedBorder, InputBorder.none);
    expect(foodInnerField.decoration?.filled, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CatalogActivityScreen(onSave: (_) async {}),
      ),
    );
    await tester.pumpAndSettle();

    final activitySearchSize = tester.getSize(find.byType(AppSearchBar));
    final activityInnerField = tester.widget<TextField>(find.byType(TextField));
    expect(activityInnerField.decoration?.enabledBorder, InputBorder.none);
    expect(activityInnerField.decoration?.focusedBorder, InputBorder.none);
    expect(activitySearchSize.height, foodSearchSize.height);
  });

  testWidgets(
      'FoodDetailScreen amount field, fluid check tile, and meal selector share matching height and right-aligned chevron',
      (tester) async {
    const milk = FoodSearchResult(
      id: 1,
      name: 'Polotučné mléko',
      unit: 'ml',
      source: FoodSource.catalog,
      kcalPer100: 47,
      proteinPer100: 3.3,
      carbsPer100: 4.8,
      fatPer100: 1.5,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const FoodDetailScreen(food: milk),
      ),
    );
    await tester.pumpAndSettle();

    final amountSize = tester.getSize(find.byType(AppTextField));
    final checkSize = tester.getSize(find.byType(AppCheckTile));
    final selectorSize = tester.getSize(find.byType(AppSelectorRow));

    expect(amountSize.height, checkSize.height);
    expect(selectorSize.height, checkSize.height);

    // Chevron sits near the right edge of AppSelectorRow rather than floating in the middle.
    final selectorRect = tester.getRect(find.byType(AppSelectorRow));
    final chevronRect =
        tester.getRect(find.byIcon(Icons.keyboard_arrow_down).first);
    expect(selectorRect.right - chevronRect.right, lessThanOrEqualTo(20));

    // Expanded macro values sit flush at the right edge of the nutrition AppCard.
    await tester.ensureVisible(find.text('Zobrazit podrobnosti'));
    await tester.tap(find.text('Zobrazit podrobnosti'));
    await tester.pumpAndSettle();

    final cardRect = tester.getRect(find.byType(AppCard));
    final proteinValueRect = tester.getRect(find.text('3,3 g'));
    expect(cardRect.right - proteinValueRect.right, lessThanOrEqualTo(20));
  });

  testWidgets('AppEqualRow gives all children identical width with gap between them',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: AppEqualRow(
              gap: 10,
              itemHeight: 48,
              children: [
                AppSelectableButton(
                  key: const ValueKey('btn_1'),
                  selected: false,
                  onPressed: () {},
                  child: const Text('100 ml'),
                ),
                AppSelectableButton(
                  key: const ValueKey('btn_2'),
                  selected: false,
                  onPressed: () {},
                  child: const Text('250 ml'),
                ),
                AppSelectableButton(
                  key: const ValueKey('btn_3'),
                  selected: false,
                  onPressed: () {},
                  child: const Text('500 ml'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final r1 = tester.getRect(find.byKey(const ValueKey('btn_1')));
    final r2 = tester.getRect(find.byKey(const ValueKey('btn_2')));
    final r3 = tester.getRect(find.byKey(const ValueKey('btn_3')));

    expect(r1.size, const Size(100, 48));
    expect(r2.size, r1.size);
    expect(r3.size, r1.size);
    expect(r2.left - r1.right, 10);
    expect(r3.left - r2.right, 10);
  });

  testWidgets('CustomActivityScreen aligns all activity unit labels consistently',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CustomActivityScreen(onSave: (_) async {}),
      ),
    );
    await tester.pumpAndSettle();

    final kcalRect = tester.getRect(find.text('kcal'));
    final minRect = tester.getRect(find.text('min'));
    final kmRect = tester.getRect(find.text('km'));

    expect(kmRect.width, greaterThanOrEqualTo(30.0));
    expect(minRect.right, closeTo(kcalRect.right, 1.0));
    expect(kmRect.right, closeTo(kcalRect.right, 1.0));

    final fieldBoxes = find.descendant(
      of: find.byType(AppLabeledInputRow),
      matching: find.byType(AppTextField),
    );
    expect(fieldBoxes, findsNWidgets(3));
    final size0 = tester.getSize(fieldBoxes.at(0));
    final size1 = tester.getSize(fieldBoxes.at(1));
    final size2 = tester.getSize(fieldBoxes.at(2));
    expect(size1, size0);
    expect(size2, size0);
  });

  testWidgets('Text fields open letter/number keyboards appropriately and dismiss on outside tap',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CustomActivityScreen(onSave: (_) async {}),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));

    // Name uses letter keyboard; energy, duration, distance use number keyboards.
    expect(tester.widget<TextField>(fields.at(0)).keyboardType, TextInputType.text);
    expect(
      tester.widget<TextField>(fields.at(1)).keyboardType,
      const TextInputType.numberWithOptions(decimal: true, signed: false),
    );
    expect(
      tester.widget<TextField>(fields.at(2)).keyboardType,
      TextInputType.number,
    );
    expect(
      tester.widget<TextField>(fields.at(3)).keyboardType,
      const TextInputType.numberWithOptions(decimal: true, signed: false),
    );

    // Tapping a field focuses it; tapping another field switches focus cleanly;
    // tapping outside unfocuses; tapping back in re-opens the keyboard.
    final editableTexts = find.byType(EditableText);
    await tester.tap(fields.at(0));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableTexts.at(0)).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(fields.at(1));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableTexts.at(0)).focusNode.hasFocus, isFalse);
    expect(tester.widget<EditableText>(editableTexts.at(1)).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('Aktivita · podrobnosti'));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableTexts.at(1)).focusNode.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(fields.at(1));
    await tester.pumpAndSettle();
    expect(tester.widget<EditableText>(editableTexts.at(1)).focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    // Search bar uses text keyboard and dismisses focus when tapping outside,
    // and re-opens when tapped again.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: FoodSearchScreen(foodSearchService: _EmptyFoodSearchService()),
      ),
    );
    await tester.pumpAndSettle();

    final searchField = find.byType(TextField);
    expect(tester.widget<TextField>(searchField).keyboardType, TextInputType.text);
    await tester.tap(searchField);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(searchField).focusNode?.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('Hledat jídlo'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(searchField).focusNode?.hasFocus, isFalse);
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(searchField);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(searchField).focusNode?.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets(
      'CatalogActivityScreen shows search cues matching FoodSearchScreen and hides search bar after selection',
      (tester) async {
    final fakeDb = _FakeActivityDatabase([
      Activity(
        id: 1,
        name: 'Běh',
        kcalPerHourPerKg: 10.0,
        hasDistance: true,
      ),
      Activity(
        id: 2,
        name: 'Plavání',
        kcalPerHourPerKg: 7.0,
        hasDistance: false,
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: CatalogActivityScreen(
          userDatabase: fakeDb,
          onSave: (_) async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Empty query prompt & pill switcher formatting
    expect(find.byType(AppSearchBar), findsOneWidget);
    expect(find.text('Začněte psát název aktivity.'), findsOneWidget);
    final tabsWidget =
        tester.widget<AppSegmentedTabs>(find.byType(AppSegmentedTabs));
    expect(tabsWidget.trackRadius, AppRadii.pill);
    expect(tabsWidget.tabRadius, AppRadii.banner);
    final tabsRect = tester.getRect(find.byType(AppSegmentedTabs));
    final searchRect = tester.getRect(find.byType(AppSearchBar));

    // 2. Typing non-matching query shows empty results cue
    await tester.enterText(find.byType(TextField), 'xyz');
    await tester.pumpAndSettle();
    expect(find.text('Nalezené aktivity '), findsOneWidget);
    expect(find.text('(0 výsledků)'), findsOneWidget);
    expect(find.text('Nebyla nalezena žádná aktivita.'), findsOneWidget);
    expect(find.text('Zkuste upravit hledaný výraz.'), findsOneWidget);

    // 3. Typing matching query shows formatted count + divider tile with chevron badge & amber kcal
    await tester.enterText(find.byType(TextField), 'Běh');
    await tester.pumpAndSettle();
    expect(find.text('Nalezené aktivity '), findsOneWidget);
    expect(find.text('(1 výsledek)'), findsOneWidget);
    expect(find.text('Běh'), findsAtLeastNWidgets(1));
    final kcalText = tester.widget<Text>(find.textContaining(' kcal').last);
    expect(kcalText.style?.color, AppColors.activityAmber);
    expect(find.text(' / 30 min'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);

    // 4. Selecting activity hides search bar and aligns banner directly below tabs
    await tester.tap(find.text('Běh').last);
    await tester.pumpAndSettle();

    expect(find.byType(AppSearchBar), findsNothing);
    final bannerRect = tester.getRect(find.byType(AppTintedBanner));
    expect(bannerRect.top - tabsRect.bottom, closeTo(searchRect.top - tabsRect.bottom, 1.0));
    expect(find.text('Aktivita · podrobnosti'), findsOneWidget);
  });

  testWidgets(
      'AppScreenHeader height stays consistent and search/detail rows scale without overflow at 320px width with 1.8x font scale',
      (tester) async {
    // 1. AppScreenHeader(showDates: true) vs (showDates: false) height match at 1.4x scale on standard phone width.
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.4)),
          child: Scaffold(
            body: Column(
              children: [
                AppScreenHeader(
                  key: const ValueKey('header_with_date'),
                  title: 'Jídlo',
                  createdAt: DateTime(2026, 11, 1),
                  showDates: true,
                ),
                const AppScreenHeader(
                  key: ValueKey('header_no_date'),
                  title: 'Jídlo',
                  showDates: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final withDateHeight =
        tester.getSize(find.byKey(const ValueKey('header_with_date'))).height;
    final noDateHeight =
        tester.getSize(find.byKey(const ValueKey('header_no_date'))).height;
    expect(noDateHeight, closeTo(withDateHeight, 0.5));

    setNarrowHighScaleSurface(tester);

    // 2. AppScreenHeader renders cleanly at 320px with 1.8x text scale without overflow.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: Scaffold(
            body: Column(
              children: [
                AppScreenHeader(
                  title: 'Zápis jídla',
                  createdAt: DateTime(2026, 11, 1),
                  showDates: true,
                ),
                const AppScreenHeader(
                  title: 'Hledat jídlo',
                  showDates: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 3. FoodDetailScreen with huge kcal and 1.8x text scale renders without overflow.
    const highKcalFood = FoodSearchResult(
      id: 1,
      name: 'Vysokokalorická potravina s dlouhým názvem',
      unit: 'g',
      source: FoodSource.catalog,
      kcalPer100: 9999,
      proteinPer100: 123.4,
      carbsPer100: 567.8,
      fatPer100: 89.1,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: FoodDetailScreen(
            food: highKcalFood,
            initialAmount: 20000,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Energie'), findsOneWidget);
    expect(find.text('Bílkoviny'), findsOneWidget);

    // 3. FoodSearchScreen result tile with long unit & large kcal renders without overflow.
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: FoodSearchScreen(
            foodSearchService: _FixedFoodSearchService(const [highKcalFood]),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Vysoko');
    await tester.pump(const Duration(milliseconds: 160));
    await tester.pumpAndSettle();
    expect(find.text('9999 kcal'), findsOneWidget);

    // 4. CatalogActivityScreen result tile at 1.8x text scale renders without overflow.
    final fakeDb = _FakeActivityDatabase([
      Activity(
        id: 1,
        name: 'Intenzivní vytrvalostní běh',
        kcalPerHourPerKg: 15.0,
        hasDistance: true,
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
          child: CatalogActivityScreen(
            userDatabase: fakeDb,
            onSave: (_) async {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'běh');
    await tester.pumpAndSettle();
    expect(find.text(' / 30 min'), findsOneWidget);
  });
}
