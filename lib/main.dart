import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/secure_session_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/spa_clock.dart';
import 'data/supabase_spa_repository.dart';
import 'widgets/design_scale.dart';
import 'widgets/inactivity_logout.dart';
import 'widgets/modals/change_password_dialog.dart';
import 'screens/admin/admin_shell.dart';
import 'screens/auth/login_screen.dart';
import 'screens/worker/worker_shell.dart';
import 'services/auth_service.dart';
import 'services/spa_data_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_ES', null);
  // Fechas y horas en la zona del spa, no en la de la computadora.
  SpaClock.init();
  await Supabase.initialize(
    url: const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://qrqsunhkbahoumvptxlp.supabase.co',
    ),
    anonKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_SKaJU9Z9eMisxvUN1eMCig_Zqu1ET-8',
    ),
    // La sesión se guarda cifrada, no en texto plano.
    authOptions: FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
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
        // Con sesión los datos vienen de Supabase; al cerrarla se vacían.
        ChangeNotifierProxyProvider<AuthService, SpaDataService>(
          create: (_) => SpaDataService(),
          update: (_, auth, spa) => spa!
            ..adminSession = auth.isAdmin
            ..bindSession(
              auth.sessionUserId,
              () => SupabaseSpaRepository(Supabase.instance.client),
            ),
        ),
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

    // Contraseña puesta por la administración: se cambia antes de entrar.
    if (auth.mustChangePassword) {
      return ForcedPasswordChangeScreen(auth: auth);
    }

    final spa = context.watch<SpaDataService>();
    final empty = spa.clients.isEmpty && spa.appointments.isEmpty;
    // Hasta la primera carga se muestra el indicador: si no, por un momento
    // se verían las listas vacías ("No hay citas") y parecería que se borró
    // la agenda. Incluye el instante antes de enlazar la sesión.
    final firstLoad =
        (spa.isLoading || !spa.isConnected) &&
        spa.lastRefresh == null &&
        spa.loadError == null;
    if (firstLoad && empty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (spa.loadError != null && empty) {
      return _LoadErrorScreen(message: spa.loadError!, onRetry: spa.load);
    }

    return InactivityLogout(
      child: SyncErrorListener(
        child: auth.isAdmin ? const AdminShell() : const WorkerShell(),
      ),
    );
  }
}

/// Pantalla cuando la primera carga de datos falla (sin conexión, etc.).
class _LoadErrorScreen extends StatelessWidget {
  const _LoadErrorScreen({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off, size: 48),
          const SizedBox(height: 12),
          Text('No se pudieron cargar los datos: $message'),
          const SizedBox(height: 16),
          FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          TextButton(
            onPressed: () => context.read<AuthService>().logout(),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    ),
  );
}

/// Muestra como aviso los cambios que la base de datos rechazó (los datos en
/// pantalla ya se recargaron con la versión real).
class SyncErrorListener extends StatefulWidget {
  const SyncErrorListener({super.key, required this.child});

  final Widget child;

  @override
  State<SyncErrorListener> createState() => _SyncErrorListenerState();
}

class _SyncErrorListenerState extends State<SyncErrorListener> {
  SpaDataService? _spa;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final spa = context.read<SpaDataService>();
    if (!identical(spa, _spa)) {
      _spa?.removeListener(_onChange);
      _spa = spa..addListener(_onChange);
    }
  }

  void _onChange() {
    final error = _spa?.syncError;
    if (error == null || !mounted) return;
    _spa!.clearSyncError();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error),
        backgroundColor: const Color(0xFFBA1A1A),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  @override
  void dispose() {
    _spa?.removeListener(_onChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
