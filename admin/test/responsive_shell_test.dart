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

  @override
  Future<List<SellerLicense>> listLicenses(String shopId) async => [];
  @override
  Future<IssuedLicense> issueLicense(
    String shopId,
    Map<String, dynamic> fields,
  ) async => throw UnimplementedError();
  @override
  Future<void> renewLicense(
    String shopId,
    String licenseId,
    Map<String, dynamic> fields,
  ) async => throw UnimplementedError();
  @override
  Future<void> revokeLicense(String shopId, String licenseId) async =>
      throw UnimplementedError();
  @override
  Future<String> regenerateLicense(String shopId, String licenseId) async =>
      throw UnimplementedError();
  @override
  Future<void> unbindDevice(
    String shopId,
    String licenseId,
    String deviceId,
  ) async => throw UnimplementedError();
  @override
  Future<SellerLedger> listPayments(String shopId, {int page = 1}) async =>
      const SellerLedger(
        payments: [],
        total: 0,
        page: 1,
        chargesRupees: 0,
        receiptsRupees: 0,
        refundsRupees: 0,
        balanceRupees: 0,
      );
  @override
  Future<void> recordPayment(
    String shopId,
    Map<String, dynamic> fields,
  ) async => throw UnimplementedError();
}

class BillingFakeRepository extends FakeAdminRepository {
  SellerLicense? license;
  final entries = <SellerPayment>[];

  @override
  Future<List<SellerLicense>> listLicenses(String shopId) async => [?license];

  @override
  Future<IssuedLicense> issueLicense(
    String shopId,
    Map<String, dynamic> fields,
  ) async {
    license = SellerLicense(
      id: 'license-1',
      licenseType: fields['licenseType'] as String,
      status: 'active',
      startsAt: DateTime.parse(fields['startsAt'] as String),
      expiresAt: fields['expiresAt'] == null
          ? null
          : DateTime.parse(fields['expiresAt'] as String),
      graceDays: fields['graceDays'] as int,
      devices: [],
    );
    return IssuedLicense(license!, 'TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD');
  }

  @override
  Future<SellerLedger> listPayments(String shopId, {int page = 1}) async {
    final charges = entries
        .where((item) => item.entryType == 'charge')
        .fold<int>(0, (sum, item) => sum + item.amountRupees);
    return SellerLedger(
      payments: List.of(entries),
      total: entries.length,
      page: page,
      chargesRupees: charges,
      receiptsRupees: 0,
      refundsRupees: 0,
      balanceRupees: charges,
    );
  }

  @override
  Future<void> recordPayment(String shopId, Map<String, dynamic> fields) async {
    entries.add(
      SellerPayment(
        id: 'payment-1',
        entryType: fields['entryType'] as String,
        amountRupees: fields['amountRupees'] as int,
        occurredAt: DateTime.parse(fields['occurredAt'] as String),
        recordedBy: 'admin@example.com',
      ),
    );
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

  testWidgets('seller can issue a license and record a manual charge', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    final repository = BillingFakeRepository();
    await tester.pumpWidget(TentBookAdminApp(repository: repository));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Licenses').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amber Tents').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Issue license').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(repository.license, isNotNull);
    expect(find.text('TB-AAAAAAAA-BBBBBBBB-CCCCCCCC-DDDDDDDD'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Payments').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choose customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Amber Tents').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record entry'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount in rupees'),
      '1200',
    );
    await tester.ensureVisible(find.text('Record'));
    await tester.tap(find.text('Record'));
    await tester.pumpAndSettle();
    expect(repository.entries.single.amountRupees, 1200);
    expect(find.text('₹1,200'), findsWidgets);
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('₹1,200'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
