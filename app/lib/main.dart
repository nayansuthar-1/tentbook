import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_strings.dart';
import 'core/app_theme.dart';
import 'features/home/home_screen.dart';

void main() => runApp(const ProviderScope(child: TentBookApp()));

class TentBookApp extends StatelessWidget {
  const TentBookApp({super.key});

  static final _router = GoRouter(routes: [
    GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
  ]);

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: AppStrings.appName,
        theme: AppTheme.light,
        routerConfig: _router,
        debugShowCheckedModeBanner: false,
      );
}
