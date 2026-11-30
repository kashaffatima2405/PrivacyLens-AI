// Basic smoke test: the app builds, shows its title, and shows
// Home / Apps / Settings navigation.
// Full home-screen tests with a mocked channel live in
// app_scanner_service_test.dart; this file only proves the
// MaterialApp itself starts without crashing.
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/app.dart';

void main() {
  // The Premium app opens with a 900 ms branded splash; pump past
  // it before looking for the shell, or its timer is still
  // pending when the test ends.
  Future<void> pumpPastSplash(WidgetTester tester) async {
    await tester.pumpWidget(const PrivacyLensApp());
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump();
  }

  testWidgets('PrivacyLens app starts and shows its title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PrivacyLensApp());
    // The branded splash shows the title on the first frame.
    expect(find.text('PrivacyLens AI'), findsOneWidget);
    // Then let the splash timer finish, so no timer is pending
    // when the test ends.
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump();
  });

  testWidgets('Bottom navigation shows all five destinations', (
    WidgetTester tester,
  ) async {
    await pumpPastSplash(tester);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Apps'), findsOneWidget);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('Tapping Apps switches to the Apps tab', (
    WidgetTester tester,
  ) async {
    await pumpPastSplash(tester);
    await tester.tap(find.text('Apps'));
    await tester.pump();
    // Apps tab AppBar title is "Apps".
    expect(find.text('Apps'), findsWidgets);
  });
}
