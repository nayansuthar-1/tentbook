import 'package:flutter/widgets.dart';
import 'package:tentbook_app/core/database/app_database.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const id = 'phase7-browser-storage-probe';
  final database = AppDatabase.defaults();
  try {
    final before = await (database.select(
      database.localShops,
    )..where((table) => table.id.equals(id))).getSingleOrNull();
    if (before == null) {
      final now = DateTime.now().toUtc();
      await database
          .into(database.localShops)
          .insert(
            LocalShopsCompanion.insert(
              id: id,
              shopId: id,
              shopName: 'Browser storage probe',
              ownerName: 'Probe',
              phone: '9876543210',
              createdAt: now,
              updatedAt: now,
            ),
          );
      debugPrint('DRIFT_PROBE_CREATED');
    } else {
      debugPrint('DRIFT_PROBE_RELOADED');
    }
    runApp(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: Text('Drift persistence check')),
      ),
    );
  } catch (error) {
    debugPrint('DRIFT_PROBE_FAILED: $error');
    runApp(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: Text('Drift persistence failed')),
      ),
    );
  } finally {
    await database.close();
  }
}
