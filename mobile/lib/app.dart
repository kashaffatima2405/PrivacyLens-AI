import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'presentation/screens/home_screen.dart';

/// Root widget. Phase 1 has a single flow:
/// Home (installed apps) -> consent -> permission detail.
/// No routing package is used in Phase 1.
class PrivacyLensApp extends StatelessWidget {
  const PrivacyLensApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PrivacyLens AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const HomeScreen(),
    );
  }
}
