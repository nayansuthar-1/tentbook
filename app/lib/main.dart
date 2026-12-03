import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_theme.dart';
import 'core/localization/locale_controller.dart';
import 'features/home/home_screen.dart';
import 'features/onboarding/activation_screen.dart';
import 'l10n/generated/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = PreferencesLocaleStore();
  final initialLanguage = await loadInitialLanguage(store);
  runApp(
    ProviderScope(
      overrides: [
        localeStoreProvider.overrideWithValue(store),
        initialLanguageProvider.overrideWithValue(initialLanguage),
      ],
      child: const TentBookApp(),
    ),
  );
}

class TentBookApp extends ConsumerWidget {
  const TentBookApp({super.key});

  static final _router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/activate',
        builder: (context, state) => const ActivationScreen(),
      ),
    ],
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    onGenerateTitle: (context) => AppLocalizations.of(context).appName,
    theme: AppTheme.light,
    routerConfig: _router,
    locale: ref.watch(localeControllerProvider),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    debugShowCheckedModeBanner: false,
  );
}
