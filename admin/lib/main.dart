import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/admin_strings.dart';
import 'core/admin_theme.dart';
import 'features/shell/admin_home_screen.dart';

void main() => runApp(const ProviderScope(child: TentBookAdminApp()));

class TentBookAdminApp extends StatelessWidget {
  const TentBookAdminApp({super.key});

  static final _router = GoRouter(routes: [
    GoRoute(path: '/', builder: (context, state) => const AdminHomeScreen()),
  ]);

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: AdminStrings.title,
        theme: AdminTheme.light,
        routerConfig: _router,
        debugShowCheckedModeBanner: false,
      );
}
