import 'package:drift/native.dart';
import 'package:fintrack/data/db/app_database.dart';
import 'package:fintrack/data/repositories/category_repository.dart';
import 'package:fintrack/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('FinTrackApp renders initial Dashboard offline', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
        ],
        child: const FinTrackApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('FinTrack'), findsOneWidget);
    expect(find.text('Total Net Worth'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await db.close();
  });
}
