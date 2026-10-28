import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/login_screen.dart';
import 'screens/worker/worker_shell.dart';
import 'services/auth_service.dart';
import 'services/spa_data_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES', null);
  runApp(const LunaSpaApp());
}

class LunaSpaApp extends StatelessWidget {
  const LunaSpaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => SpaDataService()),
      ],
      child: MaterialApp(
        title: 'Luna Spa – Spa Center & Wellness',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    if (!auth.isAuthenticated) {
      return const LoginScreen();
    }

    if (auth.isAdmin) {
      return const AdminShell();
    } else {
      return const WorkerShell();
    }
  }
}
