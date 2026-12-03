import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/main.dart';

void main() {
  test('local schema opens and creates catalog table', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    expect(await database.select(database.localItems).get(), isEmpty);
  });

  testWidgets('business shell adapts between phone and desktop', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpWidget(const TentBookApp());
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
