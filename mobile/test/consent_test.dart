import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:privacylens/data/models/installed_app.dart';
import 'package:privacylens/presentation/widgets/consent_dialog.dart';

const _app = InstalledApp(
  packageName: 'com.example.maps',
  appName: 'Example Maps',
  isSystemApp: false,
);

void main() {
  testWidgets('consent dialog shows plain language and the app name', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () async {
                await showScanConsentDialog(context, _app);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Check Example Maps?'), findsOneWidget);
    expect(find.text('Check this app'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);
    // Plain language, not technical jargon.
    expect(find.textContaining('will NOT look at your photos'), findsOneWidget);
  });

  testWidgets('tapping Not now returns false (no scan)', (
    WidgetTester tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () async {
                result = await showScanConsentDialog(context, _app);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('tapping Check this app returns true', (
    WidgetTester tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return ElevatedButton(
              onPressed: () async {
                result = await showScanConsentDialog(context, _app);
              },
              child: const Text('Open'),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Check this app'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });
}
