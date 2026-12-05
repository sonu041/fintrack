import 'dart:math' as math;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:fintrack/core/theme/app_theme.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

double _relativeLuminance(Color c) {
  double linearize(double channel) {
    return channel <= 0.03928
        ? channel / 12.92
        : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }

  final r = linearize(c.r);
  final g = linearize(c.g);
  final b = linearize(c.b);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

Future<void> _teardownDb(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(Duration.zero);
  await db.close();
}

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  testWidgets('launches Dashboard with 4 starter categories and INR tabular display', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const FinTrackApp(themeMode: ThemeMode.light),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FinTrack'), findsOneWidget);
    expect(find.text('Manage'), findsOneWidget);
    expect(find.text('Fixed Deposit'), findsOneWidget);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('₹0'), findsWidgets);

    final heroWorthText = tester.widget<Text>(find.text('₹0').first);
    expect(
      heroWorthText.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );

    final manageSize = tester.getSize(find.widgetWithText(TextButton, 'Manage'));
    expect(manageSize.height, greaterThanOrEqualTo(48));

    await tester.scrollUntilVisible(find.text('PPF'), 200);
    await tester.pumpAndSettle();

    expect(find.text('Mutual Fund'), findsOneWidget);
    expect(find.text('PPF'), findsOneWidget);
    expect(find.text('Locked'), findsOneWidget);

    await _teardownDb(tester, db);
  });

  testWidgets('Category Manager supports create, duplicate guard, edit, archive, and unarchive collision', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const FinTrackApp(themeMode: ThemeMode.light),
      ),
    );
    await tester.pumpAndSettle();

    // Open Category Manager.
    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(find.text('Category Manager'), findsOneWidget);

    // Tap target >= 48x48 on Add button and Edit/Archive icon buttons.
    final addSize = tester.getSize(find.widgetWithText(TextButton, 'Add'));
    expect(addSize.height, greaterThanOrEqualTo(48));
    final editButton = find.byTooltip('Edit Stock');
    expect(tester.getSize(editButton).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(editButton).height, greaterThanOrEqualTo(48));

    // Create "Sovereign Gold" (Locked).
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '  Sovereign Gold  ');
    await tester.tap(find.text('Locked').last);
    await tester.tap(find.text('Create Category'));
    await tester.pumpAndSettle();

    expect(find.text('Sovereign Gold'), findsOneWidget);

    // Duplicate active name is blocked inline.
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, ' fixed deposit ');
    await tester.tap(find.text('Create Category'));
    await tester.pumpAndSettle();

    expect(
      find.text('An active category named "fixed deposit" already exists.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();

    // Edit "PPF" -> "PPF Account".
    await tester.tap(find.byTooltip('Edit PPF'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'PPF Account');
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('PPF Account'), findsOneWidget);

    // Inline Archive prompt: Cancel preserves category, Archive moves it.
    await tester.tap(find.byTooltip('Archive Stock'));
    await tester.pumpAndSettle();
    expect(
      find.text('Archive removes it from Dashboard; history stays safe.'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(
      find.text('Archive removes it from Dashboard; history stays safe.'),
      findsNothing,
    );

    await tester.tap(find.byTooltip('Archive Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Edit Stock'), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Unarchive'), findsOneWidget);

    // Create active "Stock" to trigger unarchive collision, then rename & restore.
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Stock');
    await tester.tap(find.text('Create Category'));
    await tester.pumpAndSettle();

    final listScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.widgetWithText(OutlinedButton, 'Unarchive'),
      200,
      scrollable: listScrollable,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Unarchive'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.widgetWithText(FilledButton, 'Rename & Unarchive'),
      200,
      scrollable: listScrollable,
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'An active category named "Stock" already exists. Rename to unarchive.',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).last, 'Old Stock');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename & Unarchive'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Old Stock'),
      -200,
      scrollable: listScrollable,
    );
    await tester.pumpAndSettle();
    expect(find.text('Old Stock'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Unarchive'), findsNothing);

    await _teardownDb(tester, db);
  });

  testWidgets('Dark mode renders Dashboard and Category Manager cleanly', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const FinTrackApp(themeMode: ThemeMode.dark),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FinTrack'), findsOneWidget);
    expect(find.text('Fixed Deposit'), findsOneWidget);

    await tester.tap(find.text('Manage'));
    await tester.pumpAndSettle();
    expect(find.text('Category Manager'), findsOneWidget);

    await _teardownDb(tester, db);
  });

  test('Light and Dark theme tokens satisfy WCAG AA contrast', () {
    for (final tokens in [FinTrackColors.light, FinTrackColors.dark]) {
      expect(
        _contrastRatio(tokens.inkPrimary, tokens.surfaceBase),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.inkPrimary, tokens.surfaceRaised),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.inkSecondary, tokens.surfaceRaised),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(tokens.accentPrimaryInk, tokens.accentPrimary),
        greaterThanOrEqualTo(4.5),
      );
    }
  });
}
