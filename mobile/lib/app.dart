import 'package:flutter/material.dart';

import 'core/l10n/app_language.dart';
import 'core/theme/app_theme.dart';
import 'data/repositories/app_repository.dart';
import 'presentation/app_shell.dart';
import 'presentation/widgets/brand_painters.dart';

/// Root widget. Premium Edition:
/// - Branded splash transition (logo + pulse, ~900 ms) on launch.
/// - Dark (default) and light lavender themes, switchable in
///   Settings; the choice is persisted and applied here.
/// - Right-to-left layout when the app language is Urdu.
/// - The repository is created once here and shared by all tabs.
class PrivacyLensApp extends StatefulWidget {
  const PrivacyLensApp({super.key, AppRepository? repository})
    : _repository = repository;

  final AppRepository? _repository;

  @override
  State<PrivacyLensApp> createState() => _PrivacyLensAppState();
}

class _PrivacyLensAppState extends State<PrivacyLensApp> {
  bool _showSplash = true;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _showSplash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        appThemeModeNotifier,
        appLanguageNotifier,
      ]),
      builder: (context, _) {
        return MaterialApp(
          title: 'PrivacyLens AI',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: appThemeModeNotifier.value,
          home:
              _showSplash
                  ? const _SplashScreen()
                  : AppShell(repository: widget._repository ?? AppRepository()),
          builder: (context, child) {
            return Directionality(
              textDirection: appLanguageNotifier.value.textDirection,
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const ShieldHero(size: 180, monitoringOn: true),
            const SizedBox(height: 24),
            const Text(
              'PrivacyLens AI',
              style: TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'See the Risk. Hear the Truth. Stay in Control.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
