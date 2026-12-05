import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'features/dashboard/dashboard_screen.dart';

void main() {
  runApp(
    const ProviderScope(
      child: FinTrackApp(),
    ),
  );
}

/// Root widget for FinTrack's offline-first INR wealth ledger.
class FinTrackApp extends StatelessWidget {
  const FinTrackApp({super.key, this.themeMode = ThemeMode.system});

  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FinTrack',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: const DashboardScreen(),
    );
  }
}
