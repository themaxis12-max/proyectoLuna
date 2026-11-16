import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/theme/app_theme.dart';
import 'widgets/design_scale.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/login_screen.dart';
import 'screens/worker/worker_shell.dart';
import 'services/auth_service.dart';
import 'services/spa_data_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES', null);
  await Supabase.initialize(
    url: const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://qrqsunhkbahoumvptxlp.supabase.co',
    ),
    anonKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_SKaJU9Z9eMisxvUN1eMCig_Zqu1ET-8',
    ),
  );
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

    if (auth.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!auth.isAuthenticated) {
      // El login se construyó a ~75 % del tamaño del diseño: se amplía
      // (hasta 1,33) para que las tarjetas ocupen los 1024 px del Stitch.
      return const DesignScale(
        minLogicalWidth: 960,
        maxFactor: 1.33,
        child: LoginScreen(),
      );
    }

    if (auth.isAdmin) {
      return const AdminShell();
    } else {
      return const WorkerShell();
    }
  }
}
