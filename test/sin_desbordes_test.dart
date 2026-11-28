// Revisa que ninguna pantalla ni formulario se desborde (las franjas
// amarillas y negras de "OVERFLOWED"), en varios tamaños de ventana y con la
// letra hasta 20 % más grande, como pasa en Chrome o con la letra de Windows
// ampliada.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luna_spa/models/user_model.dart';
import 'package:luna_spa/screens/admin/admin_shell.dart';
import 'package:luna_spa/screens/admin/appointments_screen.dart';
import 'package:luna_spa/screens/admin/calendar_screen.dart';
import 'package:luna_spa/screens/admin/clients_screen.dart';
import 'package:luna_spa/screens/admin/dashboard_screen.dart';
import 'package:luna_spa/screens/admin/reports_screen.dart';
import 'package:luna_spa/screens/admin/schedule_requests_screen.dart';
import 'package:luna_spa/screens/admin/services_screen.dart';
import 'package:luna_spa/screens/admin/workers_screen.dart';
import 'package:luna_spa/screens/auth/login_screen.dart';
import 'package:luna_spa/screens/worker/worker_agenda_screen.dart';
import 'package:luna_spa/screens/worker/worker_home_screen.dart';
import 'package:luna_spa/screens/worker/worker_request_screen.dart';
import 'package:luna_spa/screens/worker/worker_shell.dart';
import 'package:luna_spa/services/auth_service.dart';
import 'package:luna_spa/services/spa_data_service.dart';
import 'package:luna_spa/widgets/design_scale.dart';
import 'package:luna_spa/widgets/modals/appointment_form_dialog.dart';
import 'package:luna_spa/widgets/modals/appointment_modals.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'support/demo_data.dart';

class _Auth extends AuthService {
  _Auth(this.user)
    : super(
        client: SupabaseClient(
          'https://example.supabase.co',
          'k',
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

const _admin = UserModel(
  id: 'a',
  name: 'Elena',
  email: 'a@t.l',
  role: UserRole.administradora,
);
const _worker = UserModel(
  id: 'w',
  name: 'Martín Vega',
  email: 'w@t.l',
  role: UserRole.especialista,
);

/// Archivo y línea del widget que se desborda, y la escala de letra mínima
/// en que pasa.
String _where(FlutterErrorDetails d, double scale) {
  final text = d.toString();
  final loc = RegExp(r'lib/[a-z_/]+\.dart:\d+').firstMatch(text)?.group(0);
  final px = RegExp(
    r'overflowed by ([\d.]+) pixels',
  ).firstMatch(text)?.group(1);
  return '$loc  (x$scale, $px px)';
}

Widget _app(Widget home, double scale) => MaterialApp(
  builder: (c, child) => MediaQuery(
    data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: home,
);

void main() {
  setUpAll(() => initializeDateFormatting('es_ES', null));
  final screens = <String, (UserModel, Widget)>{
    'Login': (
      _admin,
      const DesignScale(
        minLogicalWidth: 960,
        maxFactor: 1.33,
        child: LoginScreen(),
      ),
    ),
    'AdminShell': (_admin, const AdminShell()),
    'Dashboard': (_admin, const DashboardScreen()),
    'Citas': (_admin, const AppointmentsScreen()),
    'Calendario': (_admin, const CalendarScreen()),
    'Clientes': (_admin, const ClientsScreen()),
    'Servicios': (_admin, const ServicesScreen()),
    'Especialistas': (_admin, const WorkersScreen()),
    'Solicitudes': (_admin, const ScheduleRequestsScreen()),
    'Reportes': (_admin, const ReportsScreen()),
    'WorkerShell': (_worker, const WorkerShell()),
    'WorkerHome': (_worker, const WorkerHomeScreen()),
    'WorkerAgenda': (_worker, const WorkerAgendaScreen()),
    'WorkerRequest': (_worker, const WorkerRequestScreen()),
  };
  for (final scale in const [1.0, 1.1, 1.2]) {
    for (final e in screens.entries) {
      for (final size in const [
        Size(1024, 700),
        Size(1280, 800),
        Size(1440, 900),
        Size(1920, 1080),
      ]) {
        testWidgets('${e.key} ${size.width} x$scale', (tester) async {
          await tester.binding.setSurfaceSize(size);
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final old = FlutterError.onError;
          final errors = <String>[];
          FlutterError.onError = (d) => errors.add(_where(d, scale));
          await tester.pumpWidget(
            MultiProvider(
              providers: [
                ChangeNotifierProvider<AuthService>(
                  create: (_) => _Auth(e.value.$1),
                ),
                ChangeNotifierProvider<SpaDataService>(
                  create: (_) => demoSpaData(),
                ),
              ],
              child: _app(Scaffold(body: e.value.$2), scale),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          tester.takeException();
          FlutterError.onError = old;
          expect(errors, isEmpty, reason: "Se desborda: $errors");
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 2));
        });
      }
    }
    final spa0 = demoSpaData();
    final ids = {for (final a in spa0.appointments) a.status: a.id};
    for (final size in const [Size(1024, 700), Size(1366, 768)]) {
      for (final st in ids.entries) {
        for (final kind in [
          'nueva',
          'editar',
          'pago',
          'detalle',
          'reagendar',
          'cancelar',
        ]) {
          testWidgets('$kind ${st.key} ${size.width} x$scale', (tester) async {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            final old = FlutterError.onError;
            final errors = <String>[];
            FlutterError.onError = (d) => errors.add(_where(d, scale));
            final spa = demoSpaData();
            final apt = spa.appointments.firstWhere((a) => a.id == st.value);
            await tester.pumpWidget(
              _app(
                Scaffold(
                  body: Builder(
                    builder: (c) => TextButton(
                      onPressed: () => switch (kind) {
                        'nueva' => showAppointmentFormDialog(c, spa),
                        'editar' => showAppointmentFormDialog(
                          c,
                          spa,
                          editing: apt,
                        ),
                        'pago' => AppointmentModals.showPaymentDialog(
                          c,
                          spa,
                          apt,
                        ),
                        'detalle' => AppointmentModals.showAppointmentDetail(
                          c,
                          spa,
                          apt,
                        ),
                        'reagendar' => AppointmentModals.showRescheduleDialog(
                          c,
                          spa,
                          apt,
                        ),
                        _ => AppointmentModals.showCancelDialog(c, spa, apt),
                      },
                      child: const Text('abrir'),
                    ),
                  ),
                ),
                scale,
              ),
            );
            await tester.tap(find.text('abrir'));
            await tester.pump(const Duration(milliseconds: 500));
            tester.takeException();
            FlutterError.onError = old;
            expect(errors, isEmpty, reason: "Se desborda: $errors");
          });
        }
      }
    }
  }
}
