import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/client_model.dart';
import 'package:luna_spa/models/schedule_request_model.dart';
import 'package:luna_spa/models/user_model.dart';
import 'package:luna_spa/screens/admin/admin_shell.dart';
import 'package:luna_spa/screens/worker/worker_shell.dart';
import 'package:luna_spa/services/auth_service.dart';
import 'package:luna_spa/services/spa_data_service.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _PreviewAuthService extends AuthService {
  _PreviewAuthService(this.user)
    : super(
        client: SupabaseClient(
          'https://example.supabase.co',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final UserModel user;

  @override
  UserModel? get currentUser => user;
  @override
  bool get isAdmin => user.isAdmin;
  @override
  bool get isSpecialist => user.isSpecialist;
}

class _EmptySpaDataService extends SpaDataService {
  @override
  List<AppointmentModel> get appointments => const [];
  @override
  List<ClientModel> get clients => const [];
  @override
  List<ScheduleRequestModel> get scheduleRequests => const [];
}

void main() {
  setUpAll(() => initializeDateFormatting('es_ES', null));

  testWidgets('El trabajador puede abrir Solicitar Horario sin errores', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>(
            create: (_) => _PreviewAuthService(
              const UserModel(
                id: 'worker',
                name: 'Trabajador de prueba',
                email: 'worker@test.local',
                role: UserRole.especialista,
              ),
            ),
          ),
          ChangeNotifierProvider<SpaDataService>(
            create: (_) => _EmptySpaDataService(),
          ),
        ],
        child: const MaterialApp(home: WorkerShell()),
      ),
    );
    await tester.tap(find.text('Solicitar Horario').first);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Nueva Solicitud de Ausencia / Permiso'), findsOneWidget);
  });

  testWidgets('El administrador puede cambiar entre sus pestañas', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>(
            create: (_) => _PreviewAuthService(
              const UserModel(
                id: 'admin',
                name: 'Administrador de prueba',
                email: 'admin@test.local',
                role: UserRole.administradora,
              ),
            ),
          ),
          ChangeNotifierProvider<SpaDataService>(
            create: (_) => _EmptySpaDataService(),
          ),
        ],
        child: const MaterialApp(home: AdminShell()),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final tab in [
      'Gestión de Citas',
      'Calendario',
      'Clientes',
      'Servicios & Promos',
      'Equipo & Horarios',
      'Solicitudes Horarios',
      'Reportes & Finanzas',
      'Inicio Resumen',
    ]) {
      await tester.tap(find.text(tab).first);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Error al abrir $tab');
    }
  });

  testWidgets('El resumen con citas reales permite abrir otra pestaña', (
    tester,
  ) async {
    final reportError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      reportError?.call(details);
    };
    addTearDown(() => FlutterError.onError = reportError);
    await tester.binding.setSurfaceSize(const Size(1267, 714));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>(
            create: (_) => _PreviewAuthService(
              const UserModel(
                id: 'admin',
                name: 'Administrador de prueba',
                email: 'admin@test.local',
                role: UserRole.administradora,
              ),
            ),
          ),
          ChangeNotifierProvider<SpaDataService>(
            create: (_) => SpaDataService(),
          ),
        ],
        child: const MaterialApp(home: AdminShell()),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final tab in [
      'Gestión de Citas',
      'Calendario',
      'Clientes',
      'Servicios & Promos',
      'Equipo & Horarios',
      'Solicitudes Horarios',
      'Reportes & Finanzas',
      'Inicio Resumen',
    ]) {
      if (tab == 'Reportes & Finanzas') {
        await tester.drag(find.byType(ListView).first, const Offset(0, -250));
        await tester.pump();
      }
      if (tab == 'Inicio Resumen') {
        await tester.drag(find.byType(ListView).first, const Offset(0, 250));
        await tester.pump();
      }
      await tester.tap(find.text(tab).first);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Error al abrir $tab');
    }
  });

  testWidgets('El trabajador puede recorrer sus pantallas con citas reales', (
    tester,
  ) async {
    final reportError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (details.exception is NetworkImageLoadException) return;
      reportError?.call(details);
    };
    addTearDown(() => FlutterError.onError = reportError);
    await tester.binding.setSurfaceSize(const Size(1267, 714));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthService>(
            create: (_) => _PreviewAuthService(
              const UserModel(
                id: 'w-1',
                name: 'Martín Vega',
                email: 'worker@test.local',
                role: UserRole.especialista,
              ),
            ),
          ),
          ChangeNotifierProvider<SpaDataService>(
            create: (_) => SpaDataService(),
          ),
        ],
        child: const MaterialApp(home: WorkerShell()),
      ),
    );
    expect(tester.takeException(), isNull);
    for (final tab in ['Mi Agenda', 'Solicitar Horario', 'Inicio Operativo']) {
      await tester.tap(find.text(tab).first);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Error al abrir $tab');
    }
  });
}
