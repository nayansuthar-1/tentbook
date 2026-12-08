import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_theme.dart';
import 'core/localization/locale_controller.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/activation_screen.dart';
import 'features/onboarding/license_controller.dart';
import 'features/profile/profile_screen.dart';
import 'features/sync/sync_screen.dart';
import 'features/staff/staff_session.dart';
import 'features/staff/staff_management_screen.dart';
import 'features/reports/reports_screen.dart';
import 'l10n/generated/app_localizations.dart';

Future<void> main() async {
  const apiUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000',
  );
  if (kReleaseMode && Uri.tryParse(apiUrl)?.scheme != 'https') {
    throw StateError('Release builds require an HTTPS API_BASE_URL.');
  }
  WidgetsFlutterBinding.ensureInitialized();
  final store = PreferencesLocaleStore();
  final initialLanguage = await loadInitialLanguage(store);
  final activationStore = SecureActivationStore();
  LicenseSnapshot? initialLicense;
  try {
    initialLicense = await activationStore.readSnapshot();
  } catch (_) {
    initialLicense = null;
  }
  runApp(
    ProviderScope(
      overrides: [
        localeStoreProvider.overrideWithValue(store),
        initialLanguageProvider.overrideWithValue(initialLanguage),
        activationStoreProvider.overrideWithValue(activationStore),
        initialLicenseProvider.overrideWithValue(initialLicense),
      ],
      child: const TentBookApp(),
    ),
  );
}

class TentBookApp extends ConsumerStatefulWidget {
  const TentBookApp({super.key});

  @override
  ConsumerState<TentBookApp> createState() => _TentBookAppState();
}

class _TentBookAppState extends ConsumerState<TentBookApp>
    with WidgetsBindingObserver {
  Timer? _refreshTimer;
  Timer? _tickTimer;

  Future<void> _refreshAccess() async {
    await ref.read(licenseControllerProvider.notifier).refresh();
    if (!mounted) return;
    final snapshot = ref.read(licenseControllerProvider).snapshot;
    if (snapshot != null &&
        ref.read(staffSessionProvider).shopId == snapshot.shopId) {
      await ref.read(staffSessionProvider.notifier).refresh(snapshot);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refreshAccess());
    });
    _refreshTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      unawaited(_refreshAccess());
    });
    _tickTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      ref.read(licenseControllerProvider.notifier).tick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshAccess());
    }
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _tickTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  static final _router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) =>
              ref.watch(licenseControllerProvider).snapshot == null
              ? const ActivationScreen()
              : const HomeScreen(),
        ),
      ),
      GoRoute(
        path: '/activate',
        builder: (context, state) => const ActivationScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) =>
              ref.watch(licenseControllerProvider).snapshot == null
              ? const ActivationScreen()
              : (!ref.watch(staffSessionProvider).configured ||
                    ref.watch(staffSessionProvider).current?.role == 'owner')
              ? const ProfileScreen()
              : const HomeScreen(),
        ),
      ),
      GoRoute(
        path: '/sync',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) =>
              ref.watch(licenseControllerProvider).snapshot == null
              ? const ActivationScreen()
              : (!ref.watch(staffSessionProvider).configured ||
                    ref.watch(staffSessionProvider).current?.role == 'owner')
              ? const SyncScreen()
              : const HomeScreen(),
        ),
      ),
      GoRoute(
        path: '/staff',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) =>
              ref.watch(licenseControllerProvider).snapshot == null
              ? const ActivationScreen()
              : const StaffManagementScreen(),
        ),
      ),
      GoRoute(
        path: '/reports',
        builder: (context, state) => Consumer(
          builder: (context, ref, _) =>
              ref.watch(licenseControllerProvider).snapshot == null
              ? const ActivationScreen()
              : (!ref.watch(staffSessionProvider).configured ||
                    ref.watch(staffSessionProvider).current?.role == 'owner' ||
                    ref.watch(staffSessionProvider).current?.role == 'manager')
              ? const ReportsScreen()
              : const HomeScreen(),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    onGenerateTitle: (context) => AppLocalizations.of(context).appName,
    theme: AppTheme.light,
    routerConfig: _router,
    locale: ref.watch(localeControllerProvider),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    debugShowCheckedModeBanner: false,
  );
}
