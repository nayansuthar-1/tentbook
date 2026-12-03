import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tentbook_admin/data/admin_api.dart';
import 'package:tentbook_admin/main.dart';

class FakeAdminRepository implements AdminRepository {
  final shops = <Shop>[
    const Shop(
      id: 'shop-1',
      shopName: 'Amber Tents',
      ownerName: 'Asha',
      phone: '9876543210',
      town: 'Amber',
      district: 'Jaipur',
    ),
  ];
  final notes = <ShopNote>[];

  @override
  Future<AdminUser> login(String email, String password) async =>
      AdminUser(id: 'admin-1', email: email, role: 'super_admin');
  @override
  Future<void> logout() async {}
  @override
  Future<ShopPage> listShops({
    String query = '',
    String district = '',
    int page = 1,
  }) async {
    final found = shops
        .where(
          (shop) =>
              '${shop.shopName} ${shop.ownerName} ${shop.phone}'
                  .toLowerCase()
                  .contains(query.toLowerCase()) &&
              (district.isEmpty ||
                  shop.district?.toLowerCase() == district.toLowerCase()),
        )
        .toList();
    return ShopPage(shops: found, total: found.length, page: page);
  }

  @override
  Future<Shop> createShop(Map<String, dynamic> fields) async {
    final shop = Shop(
      id: 'shop-2',
      shopName: fields['shopName'] as String,
      ownerName: fields['ownerName'] as String,
      phone: fields['phone'] as String,
    );
    shops.add(shop);
    return shop;
  }

  @override
  Future<Shop> updateShop(String id, Map<String, dynamic> fields) async {
    final shop = Shop(
      id: id,
      shopName: fields['shopName'] as String,
      ownerName: fields['ownerName'] as String,
      phone: fields['phone'] as String,
      town: fields['town'] as String?,
      district: fields['district'] as String?,
    );
    shops[shops.indexWhere((item) => item.id == id)] = shop;
    return shop;
  }

  @override
  Future<List<ShopNote>> listNotes(String shopId) async => List.of(notes);
  @override
  Future<ShopNote> addNote(
    String shopId,
    String note,
    String ticketStatus,
  ) async {
    final created = ShopNote(
      id: 'note-1',
      note: note,
      ticketStatus: ticketStatus,
      authorEmail: 'admin@example.com',
      createdAt: DateTime.utc(2026, 12, 3),
    );
    notes.add(created);
    return created;
  }
}

void main() {
  testWidgets('admin signs in and manages customers on phone and desktop', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final repository = FakeAdminRepository();
    await tester.pumpWidget(TentBookAdminApp(repository: repository));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Amber Tents'), findsOneWidget);
    await tester.tap(find.text('Amber Tents'));
    await tester.pumpAndSettle();
    expect(find.text('Customer profile'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Seller notes'),
      400,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('shop-editor-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('Seller notes'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'New note'),
      'Call before renewal',
    );
    await tester.ensureVisible(find.text('Add note'));
    await tester.tap(find.text('Add note'));
    await tester.pumpAndSettle();
    expect(repository.notes.single.note, 'Call before renewal');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Amber Tents'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
