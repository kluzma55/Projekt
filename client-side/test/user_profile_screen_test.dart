import 'dart:io';

import 'package:calculate/database/food_database.dart';
import 'package:calculate/database/user_database.dart';
import 'package:calculate/models/tables/user_profile.dart';
import 'package:calculate/preview_user_profile.dart' as preview;
import 'package:calculate/screens/catalog_activity_screen.dart';
import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/screens/user_profile_screen.dart';
import 'package:calculate/widgets/app_colors.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/bottom_navigation.dart';
import 'package:calculate/widgets/daily_summary_card.dart';
import 'package:calculate/widgets/primitives/app_labeled_input_row.dart';
import 'package:calculate/widgets/primitives/app_search_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Finder _field(String label) => find.byKey(ValueKey(label));

String? _value(WidgetTester tester, String label) =>
    tester.widget<TextFormField>(_field(label)).controller?.text;

InputDecoration? _decoration(WidgetTester tester, String label) => tester
    .widget<TextField>(
      find.descendant(of: _field(label), matching: find.byType(TextField)),
    )
    .decoration;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) => _tap(tester, find.text('Upravit'));

Future<void> _expectNavigationBlocked(WidgetTester tester) async {
  final navigation = find.byType(AppBottomNavigation);
  expect(tester.widget<AppBottomNavigation>(navigation).onTap, isNull);
  final bounds = tester.getRect(navigation);
  for (final label in ['Dnes', 'Deník', 'Přehled', 'Profil']) {
    final tab = find.descendant(of: navigation, matching: find.text(label));
    expect(tab, findsOneWidget);
    await tester.tapAt(Offset(tester.getCenter(tab).dx, bounds.bottom - 2));
    await tester.pumpAndSettle();
    expect(find.text('Upravit cíle'), findsOneWidget);
    expect(tester.widget<AppBottomNavigation>(navigation).onTap, isNull);
  }
}

void _expectNavigationEnabled(WidgetTester tester) {
  final navigation = find.byType(AppBottomNavigation);
  expect(tester.widget<AppBottomNavigation>(navigation).onTap, isNotNull);
}

Future<void> _enter(WidgetTester tester, String label, String value) async {
  await tester.ensureVisible(_field(label));
  await tester.enterText(_field(label), value);
  await tester.pumpAndSettle();
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (finder.evaluate().isNotEmpty) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
  }
  expect(finder, findsOneWidget);
}

Future<void> _openStoredProfile(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: TodayScreen(selectedDate: DateTime(2026, 1, 1)),
    ),
  );
  await tester.pump();
  await _openProfileTab(tester);
}

Future<void> _openProfileTab(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AppBottomNavigation),
      matching: find.text('Profil'),
    ),
  );
  await _waitFor(tester, find.text('Uložit údaje'));
  expect(find.byType(UserProfileScreen), findsOneWidget);
  expect(
    tester
        .widget<AppBottomNavigation>(find.byType(AppBottomNavigation))
        .selectedIndex,
    3,
  );
}

Future<void> _expectUpdatedSummary(WidgetTester tester, int tab) async {
  final summary = find.byWidgetPredicate(
    (widget) => widget is DailySummaryCard && widget.goalIntakeKcal == 2200,
  );
  await _waitFor(tester, summary);
  final card = tester.widget<DailySummaryCard>(summary);
  expect(card.proteinGoal, 130.5);
  expect(card.carbsGoal, 205);
  expect(card.fatGoal, 65.5);
  expect(card.goalExpenditureKcal, 2850);
  expect(card.basalKcal, 1619);
  expect(
    tester
        .widget<AppBottomNavigation>(find.byType(AppBottomNavigation))
        .selectedIndex,
    tab,
  );
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('Předvyplní cíle a uloží hodnoty s čárkou i tečkou', (
    tester,
  ) async {
    preview.main();
    await tester.pumpAndSettle();
    await _open(tester);

    expect(_value(tester, 'Aktuální váha'), '70');
    expect(_value(tester, 'Cílová váha'), '65');
    expect(_value(tester, 'Výška'), '170');
    expect(_value(tester, 'Denní příjem'), '1950');
    expect(_value(tester, 'Denní výdej'), '2500');
    expect(find.text('Zaměření'), findsNothing);
    expect(_value(tester, 'Bílkoviny'), '120');
    expect(_value(tester, 'Sacharidy'), '225');
    expect(_value(tester, 'Tuky'), '65');

    await _enter(tester, 'Aktuální váha', '68,5');
    await _enter(tester, 'Cílová váha', '72.25');
    await _enter(tester, 'Denní příjem', '2100');
    await _enter(tester, 'Denní výdej', '2750');
    await _enter(tester, 'Bílkoviny', '125,5');
    await _tap(tester, find.text('Uložit změny'));

    expect(find.text('Upravit cíle'), findsNothing);
    expect(find.text('68,5 kg'), findsOneWidget);
    expect(find.text('72,25 kg'), findsOneWidget);
    expect(find.text('2\u00a0100 kcal', findRichText: true), findsOneWidget);
    expect(find.text('125,5 g'), findsOneWidget);
    expect(find.text('2\u00a0750 kcal'), findsOneWidget);

    await _open(tester);
    expect(_value(tester, 'Cílová váha'), '72,25');
  });

  testWidgets('Neplatné vstupy ani zavření křížkem cíle nezmění', (
    tester,
  ) async {
    preview.main();
    await tester.pumpAndSettle();
    await _open(tester);
    await _enter(tester, 'Aktuální váha', '0');
    await _enter(tester, 'Výška', '29');
    expect(_decoration(tester, 'Aktuální váha')?.errorText, isNull);
    expect(_decoration(tester, 'Výška')?.errorText, isNull);
    await _tap(tester, find.text('Uložit změny'));
    expect(_decoration(tester, 'Aktuální váha')?.errorText, '1–500 kg');
    expect(_decoration(tester, 'Výška')?.errorText, '30–300 cm');
    await _enter(tester, 'Aktuální váha', '69,25');
    expect(_decoration(tester, 'Aktuální váha')?.errorText, isNull);
    expect(_decoration(tester, 'Výška')?.errorText, '30–300 cm');
    expect(find.text('Zrušit'), findsNothing);
    await _tap(tester, find.byTooltip('Zavřít'));
    expect(find.text('70 kg'), findsOneWidget);
    expect(find.text('170 cm'), findsOneWidget);

    await _open(tester);
    await _enter(tester, 'Cílová váha', '75');
    await _tap(tester, find.byTooltip('Zavřít'));
    expect(find.text('65 kg'), findsOneWidget);
  });

  testWidgets('Číselná pole odmítnou neplatné vložené hodnoty jako celek', (
    tester,
  ) async {
    preview.main();
    await tester.pumpAndSettle();
    for (final label in ['Jméno (přezdívka)', 'Věk']) {
      expect(_decoration(tester, label)?.hintText, isNull);
      expect(_value(tester, label), isEmpty);
    }
    await _enter(tester, 'Věk', '121');
    expect(_decoration(tester, 'Věk')?.errorText, isNull);
    await _tap(tester, find.text('Uložit údaje'));
    expect(
      _decoration(tester, 'Věk')?.errorText,
      'Zadejte věk od 1 do 120 let.',
    );
    await _enter(tester, 'Věk', '25');
    expect(_decoration(tester, 'Věk')?.errorText, isNull);
    for (final text in ['-30', '2a5', '25,1', '25.1', '2e1', '2\n8']) {
      await _enter(tester, 'Věk', text);
      expect(_value(tester, 'Věk'), '25');
    }

    await _open(tester);
    await _enter(tester, 'Denní výdej', '20001');
    expect(_decoration(tester, 'Denní výdej')?.errorText, isNull);
    await _tap(tester, find.text('Uložit změny'));
    expect(_decoration(tester, 'Denní výdej')?.errorText, '1–20000 kcal');
    await _enter(tester, 'Denní výdej', '2500');
    expect(_decoration(tester, 'Denní výdej')?.errorText, isNull);
    for (final text in ['-2500', '2500.5', '2500,5']) {
      await _enter(tester, 'Denní výdej', text);
      expect(_value(tester, 'Denní výdej'), '2500');
    }
    for (final text in ['-1950', '1950.5', '1950,5', '2 000']) {
      await _enter(tester, 'Denní příjem', text);
      expect(_value(tester, 'Denní příjem'), '1950');
    }
    for (final text in ['-68', 'abc', '68,123', '68.123', '68,1.2', '6e1']) {
      await _enter(tester, 'Aktuální váha', text);
      expect(_value(tester, 'Aktuální váha'), '70');
    }
    await _enter(tester, 'Aktuální váha', '500');
    await _enter(tester, 'Výška', '30.25');
    await _enter(tester, 'Sacharidy', '0');
    await _enter(tester, 'Tuky', '2000');
    await _enter(tester, 'Denní příjem', '20000');
    await _tap(tester, find.text('Uložit změny'));
    expect(find.text('500 kg'), findsOneWidget);
    expect(find.text('30,25 cm'), findsOneWidget);
    expect(find.text('0 g'), findsOneWidget);
  });

  testWidgets('Dialog lze posunout a uložit při otevřené klávesnici', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    preview.main();
    await tester.pumpAndSettle();
    await _open(tester);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await _enter(tester, 'Tuky', '60');
    final save = find.text('Uložit změny');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    expect(save.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _tap(tester, save);
    expect(find.text('60 g'), findsOneWidget);
  });

  testWidgets('První uložení a následné změny přežijí otevření app.db', (
    tester,
  ) async {
    final db = UserDatabase.instance;
    final temp = await tester.runAsync(() async {
      await FoodDatabase.instance.close();
      await db.close();
      final directory = await Directory.systemTemp.createTemp(
        'profile_sqlite_',
      );
      await databaseFactory.setDatabasesPath(directory.path);
      await db.database;
      return directory;
    });
    addTearDown(
      () => tester.runAsync(() async {
        await FoodDatabase.instance.close();
        await db.close();
        if (await temp!.exists()) {
          await temp.delete(recursive: true);
        }
      }),
    );

    await _openStoredProfile(tester);
    expect(find.text('70 kg'), findsNothing);
    await _enter(tester, 'Věk', '0');
    await _tap(tester, find.text('Uložit údaje'));
    expect(find.text('Zadejte jméno nebo přezdívku.'), findsOneWidget);
    expect(find.text('Zadejte věk od 1 do 120 let.'), findsOneWidget);
    expect(find.text('Vyberte pohlaví.'), findsOneWidget);
    expect(await tester.runAsync(db.getUserProfile), isNull);

    await _enter(tester, 'Jméno (přezdívka)', '  Alex  ');
    await _enter(tester, 'Věk', '27');
    await _tap(tester, find.byType(DropdownButtonFormField<String>));
    await _tap(tester, find.text('Žena').last);
    await _tap(tester, find.text('Uložit údaje'));
    expect(
      find.text('Pro dokončení prvního nastavení vyplňte také své cíle.'),
      findsOneWidget,
    );
    for (final (label, hint) in [
      ('Aktuální váha', '70'),
      ('Cílová váha', '65'),
      ('Výška', '170'),
      ('Denní příjem', '1950'),
      ('Denní výdej', '2500'),
      ('Bílkoviny', '120'),
      ('Sacharidy', '225'),
      ('Tuky', '65'),
    ]) {
      expect(_value(tester, label), isEmpty);
      expect(_decoration(tester, label)?.hintText, hint);
    }
    await _expectNavigationBlocked(tester);
    await _tap(tester, find.byTooltip('Zavřít'));
    _expectNavigationEnabled(tester);
    expect(await tester.runAsync(db.getUserProfile), isNull);
    expect(find.byType(SnackBar), findsNothing);

    await _tap(tester, find.text('Uložit údaje'));
    for (final (label, value) in [
      ('Aktuální váha', '68,5'),
      ('Cílová váha', '65.25'),
      ('Výška', '171'),
      ('Denní příjem', '2100'),
      ('Denní výdej', '2700'),
      ('Bílkoviny', '120'),
      ('Sacharidy', '200'),
      ('Tuky', '70'),
    ]) {
      await _enter(tester, label, value);
    }
    await _tap(tester, find.text('Uložit změny'));
    await _waitFor(
      tester,
      find.text('Osobní údaje byly uloženy.\nCíle byly úspěšně uloženy.'),
    );
    _expectNavigationEnabled(tester);
    expect(
      tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
      AppColors.green,
    );

    final initial = (await tester.runAsync(db.getUserProfile))!;
    expect(initial.name, 'Alex');
    expect(initial.age, 27);
    expect(initial.gender, 'F');
    expect(initial.weightKg, 68.5);
    expect(initial.targetWeightKg, 65.25);
    expect(initial.dailyWaterGoalMl, 2000);

    await tester.runAsync(
      () => db.updateUserProfile(
        UserProfile.fromMap({
          ...initial.toMap(),
          'server_user_id': 123,
          'email': 'alex@example.com',
          'daily_water_goal_ml': 2500.0,
        }),
      ),
    );

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await _enter(tester, 'Jméno (přezdívka)', 'Saša');
    await _enter(tester, 'Věk', '28');
    await _tap(tester, find.byType(DropdownButtonFormField<String>));
    await _tap(tester, find.text('Muž').last);
    await _tap(tester, find.text('Uložit údaje'));
    await _waitFor(tester, find.text('Osobní údaje byly uloženy.'));
    expect(find.text('Upravit cíle'), findsNothing);
    await _open(tester);
    await _enter(tester, 'Cílová váha', '');
    await _enter(tester, 'Denní výdej', '');
    await _tap(tester, find.text('Uložit změny'));
    expect(_decoration(tester, 'Denní výdej')?.errorText, 'Povinný údaj');
    expect(_decoration(tester, 'Cílová váha')?.errorText, 'Povinný údaj');
    await _enter(tester, 'Cílová váha', '66');
    await _enter(tester, 'Denní příjem', '2200');
    await _enter(tester, 'Denní výdej', '2850');
    await _enter(tester, 'Bílkoviny', '130,5');
    await _enter(tester, 'Sacharidy', '205');
    await _enter(tester, 'Tuky', '65,5');
    await _tap(tester, find.text('Uložit změny'));
    await _waitFor(tester, find.text('Cíle byly úspěšně uloženy.'));

    await _tap(tester, find.text('Dnes'));
    expect(find.byType(TodayScreen), findsOneWidget);
    await _expectUpdatedSummary(tester, 0);

    final addActivity = find.text('Zapsat aktivitu');
    await tester.ensureVisible(addActivity);
    await tester.tap(addActivity);
    final search = find.descendant(
      of: find.byType(AppSearchBar),
      matching: find.byType(TextField),
    );
    await _waitFor(tester, find.text('Začněte psát název aktivity.'));
    expect(find.byType(CatalogActivityScreen), findsOneWidget);
    await tester.enterText(search, 'plav');
    await tester.pumpAndSettle();
    expect(find.text('Běh'), findsNothing);
    final swimming = find.byWidgetPredicate(
      (widget) => widget is Text && widget.data == 'Plavání',
    );
    await _waitFor(tester, swimming);
    expect(find.text('236 kcal'), findsOneWidget);
    await _tap(tester, swimming);
    await tester.enterText(
      find.descendant(
        of: find.widgetWithText(AppLabeledInputRow, 'Doba trvání'),
        matching: find.byType(TextFormField),
      ),
      '45',
    );
    await tester.pump();
    // 1619 kcal/den × 7 MET × 0,75 h / 24 h = 354,15625 kcal.
    expect(find.text('354 kcal'), findsOneWidget);
    final saveActivity = find.text('Zapsat do deníku');
    await tester.ensureVisible(saveActivity);
    await tester.tap(saveActivity);
    await _waitFor(tester, find.text('Aktivita byla zapsána do deníku.'));
    final logs = await tester.runAsync(
      () => db.getActivityLogsByDate('2026-01-01'),
    );
    final savedActivity = logs!.single;
    final catalog = await tester.runAsync(db.getAllActivities);
    expect(
      savedActivity.activityId,
      catalog!.singleWhere((activity) => activity.name == 'Plavání').id,
    );
    expect(savedActivity.activityName, 'Plavání');
    expect(savedActivity.durationMinutes, 45);
    expect(savedActivity.burnedKcal, 354);
    expect(savedActivity.date, '2026-01-01');

    await _openProfileTab(tester);
    await _tap(tester, find.text('Deník'));
    expect(find.byType(DiaryMainScreen), findsOneWidget);
    await _expectUpdatedSummary(tester, 1);
    await _openProfileTab(tester);
    expect(_value(tester, 'Jméno (přezdívka)'), 'Saša');
    expect(find.text('65,5 g'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await db.close();
      final reopened = await db.database;
      expect(await reopened.query('UserProfile'), hasLength(1));
      final saved = (await db.getUserProfile())!;
      expect(saved.toMap(), {
        ...initial.toMap(),
        'name': 'Saša',
        'age': 28,
        'gender': 'M',
        'server_user_id': 123,
        'email': 'alex@example.com',
        'daily_water_goal_ml': 2500.0,
        'target_weight_kg': 66.0,
        'daily_kcal_goal': 2200.0,
        'daily_kcal_expenditure_goal': 2850.0,
        'daily_protein_goal': 130.5,
        'daily_carbs_goal': 205.0,
        'daily_fat_goal': 65.5,
      });
    });
    await _openStoredProfile(tester);
    expect(_value(tester, 'Jméno (přezdívka)'), 'Saša');
    expect(_value(tester, 'Věk'), '28');
    expect(find.text('65,5 g'), findsOneWidget);

    await tester.runAsync(() async {
      final sqlite = await db.database;
      await sqlite.execute('''
        CREATE TRIGGER reject_profile_update
        BEFORE UPDATE ON UserProfile
        BEGIN
          SELECT RAISE(ABORT, 'test write failure');
        END
      ''');
    });
    await _enter(tester, 'Jméno (přezdívka)', 'Neuložené jméno');
    await _tap(tester, find.text('Uložit údaje'));
    await _waitFor(tester, find.text('Profil se nepodařilo uložit.'));
    expect(find.text('Osobní údaje byly uloženy.'), findsNothing);
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(
      snackBar.backgroundColor,
      Theme.of(tester.element(find.byType(SnackBar))).colorScheme.error,
    );
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect((await tester.runAsync(db.getUserProfile))?.name, 'Saša');

    await _open(tester);
    await _expectNavigationBlocked(tester);
    await _tap(tester, find.byTooltip('Zavřít'));
    _expectNavigationEnabled(tester);

    await _open(tester);
    final goalEdits = {
      'Aktuální váha': '69,25',
      'Cílová váha': '66.5',
      'Výška': '172',
      'Denní příjem': '2250',
      'Denní výdej': '2900',
      'Bílkoviny': '131',
      'Sacharidy': '210',
      'Tuky': '67,5',
    };
    for (final entry in goalEdits.entries) {
      await _enter(tester, entry.key, entry.value);
    }
    final saveGoals = find.text('Uložit změny');
    await _tap(tester, saveGoals);
    await _waitFor(
      tester,
      find.text('Cíle se nepodařilo uložit. Zkuste to znovu.'),
    );
    expect(find.text('Upravit cíle'), findsOneWidget);
    expect(find.text('Cíle byly úspěšně uloženy.'), findsNothing);
    await _expectNavigationBlocked(tester);
    for (final entry in goalEdits.entries) {
      expect(_value(tester, entry.key), entry.value);
    }
    expect((await tester.runAsync(db.getUserProfile))?.dailyKcalGoal, 2200);

    await tester.runAsync(() async {
      await (await db.database).execute('DROP TRIGGER reject_profile_update');
    });
    await _tap(tester, saveGoals);
    await _waitFor(tester, find.text('Cíle byly úspěšně uloženy.'));
    expect(find.text('Upravit cíle'), findsNothing);
    _expectNavigationEnabled(tester);
    final retried = (await tester.runAsync(db.getUserProfile))!;
    expect(retried.weightKg, 69.25);
    expect(retried.targetWeightKg, 66.5);
    expect(retried.heightCm, 172);
    expect(retried.dailyKcalGoal, 2250);
    expect(retried.dailyKcalExpenditureGoal, 2900);
    expect(retried.dailyProteinGoal, 131);
    expect(retried.dailyCarbsGoal, 210);
    expect(retried.dailyFatGoal, 67.5);
  });

  testWidgets(
    'První uložení cílů bez úprav automaticky uloží předvyplněné hodnoty',
    (tester) async {
      final db = UserDatabase.inMemory();
      addTearDown(() => tester.runAsync(db.close));

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: UserProfileScreen(userDatabase: db),
        ),
      );
      await _waitFor(tester, find.text('Uložit údaje'));

      await _enter(tester, 'Jméno (přezdívka)', 'Karel');
      await _enter(tester, 'Věk', '31');
      await _tap(tester, find.byType(DropdownButtonFormField<String>));
      await _tap(tester, find.text('Muž').last);
      await _tap(tester, find.text('Uložit údaje'));
      expect(find.text('Upravit cíle'), findsOneWidget);

      await _tap(tester, find.text('Uložit změny'));
      await _waitFor(
        tester,
        find.text('Osobní údaje byly uloženy.\nCíle byly úspěšně uloženy.'),
      );

      final saved = (await tester.runAsync(db.getUserProfile))!;
      expect(saved.weightKg, 70);
      expect(saved.targetWeightKg, 65);
      expect(saved.heightCm, 170);
      expect(saved.dailyKcalGoal, 1950);
      expect(saved.dailyKcalExpenditureGoal, 2500);
      expect(saved.dailyProteinGoal, 120);
      expect(saved.dailyCarbsGoal, 225);
      expect(saved.dailyFatGoal, 65);
      expect(saved.dailyWaterGoalMl, 2000);
    },
  );

  testWidgets(
    'Uložení nezměněných osobních údajů ani cílů nezobrazí notifikaci',
    (tester) async {
      final db = UserDatabase.inMemory();
      addTearDown(() => tester.runAsync(db.close));
      await tester.runAsync(
        () => db.saveUserProfile(
          (_) => UserProfile(
            name: 'Alex',
            age: 27,
            gender: 'F',
            weightKg: 68.5,
            targetWeightKg: 65.25,
            heightCm: 171,
            dailyKcalGoal: 2100,
            dailyKcalExpenditureGoal: 2700,
            dailyProteinGoal: 120,
            dailyCarbsGoal: 200,
            dailyFatGoal: 70,
            dailyWaterGoalMl: 2000,
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: UserProfileScreen(userDatabase: db),
        ),
      );
      await _waitFor(tester, find.text('Uložit údaje'));

      await _tap(tester, find.text('Uložit údaje'));
      await tester.pumpAndSettle();
      expect(find.text('Osobní údaje byly uloženy.'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      await _open(tester);
      expect(find.text('Upravit cíle'), findsOneWidget);
      await _tap(tester, find.text('Uložit změny'));
      await tester.pumpAndSettle();
      expect(find.text('Upravit cíle'), findsNothing);
      expect(find.text('Cíle byly úspěšně uloženy.'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    },
  );
}
