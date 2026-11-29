// Basic smoke test: the app builds and shows its title.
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
    // HomeScreen loads apps asynchronously; the first frame must
    // show either the title or the loading indicator, not crash.
    expect(find.text('PrivacyLens AI'), findsOneWidget);
  });
}
