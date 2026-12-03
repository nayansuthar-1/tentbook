import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_app/core/database/app_database.dart';
import 'package:tentbook_app/core/localization/locale_controller.dart';
import 'package:tentbook_app/main.dart';

class _MemoryLocaleStore implements LocaleStore {
  String? code;

  @override
  Future<String?> readCode() async => code;

  @override
  Future<void> writeCode(String code) async => this.code = code;
}

void main() {
  test('local schema opens and creates catalog table', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    expect(await database.select(database.localItems).get(), isEmpty);
  });

  test(
    'language preference falls back to English and persists Hindi',
    () async {
      final store = _MemoryLocaleStore()..code = 'unsupported';
      expect(await loadInitialLanguage(store), 'en');
      await store.writeCode('hi');
      expect(await loadInitialLanguage(store), 'hi');
    },
  );

  testWidgets('bilingual shell fits phone and desktop', (tester) async {
    final store = _MemoryLocaleStore();
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          localeStoreProvider.overrideWithValue(store),
          initialLanguageProvider.overrideWithValue('en'),
        ],
        child: const TentBookApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('More').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी').first);
    await tester.pumpAndSettle();
    expect(store.code, 'hi');
    expect(find.text('होम'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('होम').first);
    await tester.pumpAndSettle();
    expect(find.text('आज भेजना है'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('और').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('लाइसेंस चालू करें').first);
    await tester.pumpAndSettle();
    expect(find.text('TentBook शुरू करें'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.tap(find.text('होम').first);
    await tester.pumpAndSettle();
    expect(find.text('आज भेजना है'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
