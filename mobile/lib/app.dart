import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'data/repositories/app_repository.dart';
import 'presentation/app_shell.dart';

/// Root widget. Phase 2 adds bottom navigation (Home / Apps /
/// Settings) via [AppShell]. The repository is created once here
/// and shared by all tabs, so the app list is loaded once and
/// cached — tabs do not re-query PackageManager on every switch.
class PrivacyLensApp extends StatelessWidget {
  const PrivacyLensApp({super.key, AppRepository? repository})
    : _repository = repository;

  final AppRepository? _repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PrivacyLens AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: AppShell(repository: _repository ?? AppRepository()),
    );
  }
}
