import 'package:calculate/main.dart';
import 'package:calculate/screens/today_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App starts on TodayScreen with Zapsat jídlo button',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text('Můj denní příjem'), findsOneWidget);
    expect(find.text('Zapsat jídlo'), findsOneWidget);
  });
}
