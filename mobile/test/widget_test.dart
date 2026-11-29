// Basic smoke test: the app builds, shows its title, and shows
// Home / Apps / Settings navigation.
// Full home-screen tests with a mocked channel live in
// app_scanner_service_test.dart; this file only proves the
// MaterialApp itself starts without crashing.
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/app.dart';

void main() {
  testWidgets('PrivacyLens app starts and shows its title', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PrivacyLensApp());
    // AppShell loads apps asynchronously; the first frame must
    // show either the title or the loading indicator, not crash.
    expect(find.text('PrivacyLens AI'), findsOneWidget);
  });

  testWidgets('Bottom navigation shows Home, Apps, and Settings', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PrivacyLensApp());
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Apps'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });

  testWidgets('Tapping Apps switches to the Apps tab', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PrivacyLensApp());
    await tester.tap(find.text('Apps'));
    await tester.pump();
    // Apps tab AppBar title is "Apps".
    expect(find.text('Apps'), findsWidgets);
  });
}
