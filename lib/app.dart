import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/presentation/auth_gate.dart';
import 'l10n/generated/app_strings.dart';

/// The root widget.
///
/// Holds three things and nothing else: the two themes, the localization
/// delegates, and [AuthGate] as home. All routing below this point is local to
/// a feature.
class RaceLineApp extends ConsumerWidget {
  const RaceLineApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      onGenerateTitle: (BuildContext context) => AppStrings.of(context).appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      localizationsDelegates: AppStrings.localizationsDelegates,
      supportedLocales: AppStrings.supportedLocales,
      home: const AuthGate(),
    );
  }
}
