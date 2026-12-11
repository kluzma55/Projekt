import 'package:calculate/screens/diary_main_screen.dart';
import 'package:calculate/screens/overview_screen.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:calculate/screens/user_profile_screen.dart';
import 'package:calculate/widgets/app_theme.dart';
import 'package:calculate/widgets/bottom_navigation.dart';
import 'package:calculate/widgets/overview_activity_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _previous = find.byTooltip('Předchozí období');
final _next = find.byTooltip('Následující období');

Future<void> _pumpOverview(WidgetTester tester, DateTime today) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: OverviewScreen(currentDateProvider: () => today),
      ),
    );

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void _expectNextDisabled(WidgetTester tester) {
  expect(
    tester
        .widget<IconButton>(
          find.byWidgetPredicate(
            (widget) =>
                widget is IconButton && widget.tooltip == 'Následující období',
          ),
        )
        .onPressed,
    isNull,
  );
}

void main() {
  testWidgets('Week runs Monday to Sunday across New Year', (tester) async {
    await _pumpOverview(tester, DateTime(2026, 1, 1));
    expect(find.text('29. prosince 2025 – 4. ledna 2026'), findsOneWidget);
    _expectNextDisabled(tester);

    await _tap(tester, _previous);
    expect(find.text('22. – 28. prosince 2025'), findsOneWidget);
    await _tap(tester, _next);
    expect(find.text('29. prosince 2025 – 4. ledna 2026'), findsOneWidget);
    _expectNextDisabled(tester);
  });

  testWidgets('Period tabs and arrows use calendar months and years', (
    tester,
  ) async {
    await _pumpOverview(tester, DateTime(2024, 3, 31));
    await _tap(tester, find.text('Měsíc'));
    expect(find.text('Březen 2024'), findsOneWidget);
    _expectNextDisabled(tester);
    await _tap(tester, _previous);
    final february = tester.widget<Text>(find.text('Únor 2024'));
    expect(february.semanticsLabel, '1. – 29. února 2024');
    await _tap(tester, _previous);
    await _tap(tester, _previous);
    expect(find.text('Prosinec 2023'), findsOneWidget);
    await _tap(tester, _next);
    expect(find.text('Leden 2024'), findsOneWidget);

    await _tap(tester, find.text('Rok'));
    expect(find.text('2024'), findsOneWidget);
    _expectNextDisabled(tester);
    await _tap(tester, _previous);
    expect(
      tester.widget<Text>(find.text('2023')).semanticsLabel,
      '1. ledna – 31. prosince 2023',
    );
    await _tap(tester, _next);
    expect(find.text('2024'), findsOneWidget);
    _expectNextDisabled(tester);
    await _tap(tester, find.text('Týden'));
    expect(find.text('25. – 31. března 2024'), findsOneWidget);
  });

  testWidgets('All sections start collapsed and expand independently', (
    tester,
  ) async {
    await _pumpOverview(tester, DateTime(2026, 12, 10));
    final sections = [
      'Kalorický příjem a výdej',
      'Makroživiny',
      'Pitný režim',
      'Aktivity',
    ];

    for (final label in sections) {
      final title = find.text(label);
      await tester.ensureVisible(title);
      await _tap(tester, title);
    }

    for (final label in sections.reversed) {
      final title = find.text(label);
      await tester.ensureVisible(title);
      await _tap(tester, title);
    }
    expect(find.text('Hmotnost'), findsOneWidget);
  });

  testWidgets('Small screens can scroll with doubled text size', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: OverviewScreen(currentDateProvider: () => DateTime(2026, 1, 1)),
      ),
    );
    final activities = find.text('Aktivity');
    await tester.ensureVisible(activities);
    await _tap(tester, activities);
    expect(
      tester
          .widget<ExpansionTile>(
            find.descendant(
              of: find.byType(OverviewActivitySection),
              matching: find.byType(ExpansionTile),
            ),
          )
          .enabled,
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Overview connects to all three other tabs in both directions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light(), home: const TodayScreen()),
    );
    await tester.pumpAndSettle();

    Finder tab(String label) => find.descendant(
      of: find.byType(AppBottomNavigation),
      matching: find.text(label),
    );

    for (final (label, screen, index) in [
      ('Deník', DiaryMainScreen, 1),
      ('Profil', UserProfileScreen, 3),
      ('Dnes', TodayScreen, 0),
    ]) {
      await _tap(tester, tab('Přehled'));
      expect(find.byType(OverviewScreen), findsOneWidget);
      expect(
        tester
            .widget<AppBottomNavigation>(find.byType(AppBottomNavigation))
            .selectedIndex,
        2,
      );
      await _tap(tester, tab(label));
      expect(find.byType(screen), findsOneWidget);
      expect(
        tester
            .widget<AppBottomNavigation>(find.byType(AppBottomNavigation))
            .selectedIndex,
        index,
      );
    }
  });
}
