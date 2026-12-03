import 'package:flutter/material.dart';

import 'core/admin_strings.dart';
import 'core/admin_theme.dart';
import 'data/admin_api.dart';
import 'features/auth/admin_login_screen.dart';
import 'features/shell/admin_workspace_screen.dart';

void main() => runApp(const TentBookAdminApp());

class TentBookAdminApp extends StatefulWidget {
  const TentBookAdminApp({super.key, this.repository});
  final AdminRepository? repository;

  @override
  State<TentBookAdminApp> createState() => _TentBookAdminAppState();
}

class _TentBookAdminAppState extends State<TentBookAdminApp> {
  late final AdminRepository _repository =
      widget.repository ?? HttpAdminRepository();
  AdminUser? _user;

  Future<void> _signOut() async {
    await _repository.logout();
    if (mounted) setState(() => _user = null);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: AdminStrings.title,
    theme: AdminTheme.light,
    home: _user == null
        ? AdminLoginScreen(
            repository: _repository,
            onSignedIn: (user) => setState(() => _user = user),
          )
        : AdminWorkspaceScreen(
            repository: _repository,
            user: _user!,
            onSignOut: _signOut,
          ),
    debugShowCheckedModeBanner: false,
  );
}
