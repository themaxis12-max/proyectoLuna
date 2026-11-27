import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/schedule_request_model.dart';
import 'package:luna_spa/models/service_model.dart';
import 'package:luna_spa/models/user_model.dart';
import 'package:luna_spa/screens/auth/login_screen.dart';
import 'package:luna_spa/services/auth_service.dart';
import 'package:luna_spa/services/spa_data_service.dart';
import 'package:luna_spa/widgets/status_badge.dart';
import 'support/demo_data.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _TestHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (cert, host, port) => true;
  }
}

void main() {
  reglasDeFlujo();
  setUpAll(() async {
    HttpOverrides.global = _TestHttpOverrides();
    await initializeDateFormatting('es_ES', null);
  });

  group('Luna Spa - Reglas de Negocio Financieras y Operativas', () {
    test(
      'El anticipo obligatorio corresponde exactamente al 30% del servicio',
      () {
        const service = ServiceModel(
          id: 'test-1',
          name: 'Masaje Relajante Aromático',
          category: 'Masajes',
          description: 'Terapia relajante',
          durationMinutes: 60,
          price: 45000,
        );

        // 45.000 * 0.30 = 13.500
        expect(AppointmentModel.depositFor(service.price), 13500);

        final apt = AppointmentModel(
          id: 'apt-test',
          clientName: 'Valentina Rossi',
          clientPhone: '+56 9 8765 4321',
          clientEmail: 'v@email.com',
          clientAvatar: '',
          serviceName: service.name,
          serviceCategory: service.category,
          durationMinutes: service.durationMinutes,
          totalAmount: service.price,
          workerName: 'Martín Vega',
          workerAvatar: '',
          date: DateTime.now(),
          time: '10:00',
          status: 'Pendiente',
          amountPaid: 0,
          cabinNumber: 'Cabina 1',
          notes: '',
        );

        expect(apt.depositRequired, 13500);
        expect(apt.balanceDue, 45000);
        expect(apt.meetsDeposit, isFalse);
      },
    );

    test(
      'Registro de abono del 30% actualiza el saldo y estado de la cita',
      () {
        final spaData = demoSpaData();

        // Buscar cita de Sofía Morales
        final apt = spaData.appointments.firstWhere(
          (a) => a.clientName == 'Sofía Morales',
        );
        expect(apt.totalAmount, 75000);
        expect(apt.depositRequired, 22500);
        expect(apt.amountPaid, 22500);
        expect(apt.meetsDeposit, isTrue);
        expect(apt.balanceDue, 52500);

        // Registrar pago del saldo restante
        spaData.registerPayment(
          appointmentId: apt.id,
          amount: 52500,
          paymentMethod: 'POS Redelcom (Débito)',
          type: 'Saldo Restante',
        );

        final updatedApt = spaData.appointments.firstWhere(
          (a) => a.id == apt.id,
        );
        expect(updatedApt.amountPaid, 75000);
        expect(updatedApt.balanceDue, 0);
        expect(updatedApt.meetsDeposit, isTrue);
      },
    );

    test(
      'Resolución de conflicto reasigna especialista y actualiza estado',
      () {
        final spaData = demoSpaData();

        // Solicitud de Martín Vega con conflicto
        final req = spaData.scheduleRequests.firstWhere((r) => r.hasConflict);
        expect(req.workerName, 'Martín Vega');
        expect(req.status, 'Pendiente');
        expect(req.conflictingAppointmentId, isNotNull);

        // Aprobar reasignando a Camila Navarrete
        spaData.approveScheduleRequest(
          req.id,
          reassignedWorkerName: 'Camila Navarrete',
        );

        final updatedReq = spaData.scheduleRequests.firstWhere(
          (r) => r.id == req.id,
        );
        expect(updatedReq.status, 'Aprobada');
        expect(updatedReq.reassignedWorkerName, 'Camila Navarrete');

        // Verificar que la cita fue reasignada a Camila Navarrete
        final reassignedApt = spaData.appointments.firstWhere(
          (a) => a.id == req.conflictingAppointmentId,
        );
        expect(reassignedApt.workerName, 'Camila Navarrete');
      },
    );

    test('Validación de perfiles y roles', () {
      const admin = UserModel.adminElena;
      expect(admin.isAdmin, isTrue);
      expect(admin.isSpecialist, isFalse);
      expect(admin.roleDisplayName, 'Administradora General');

      const worker = UserModel.specialistMartin;
      expect(worker.isAdmin, isFalse);
      expect(worker.isSpecialist, isTrue);
      expect(worker.roleDisplayName, 'Especialista');
    });

    testWidgets('StatusBadge renderiza etiquetas con estilo correcto', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: StatusBadge(label: 'Confirmada')),
        ),
      );

      expect(find.text('Confirmada'), findsOneWidget);
    });

    testWidgets('LoginScreen solicita credenciales sin acceso simulado', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(
              create: (_) => AuthService(
                client: SupabaseClient(
                  'https://example.supabase.co',
                  'test-publishable-key',
                  authOptions: const AuthClientOptions(autoRefreshToken: false),
                ),
              ),
            ),
            ChangeNotifierProvider(create: (_) => demoSpaData()),
          ],
          child: const MaterialApp(home: LoginScreen()),
        ),
      );

      expect(find.text('Luna Spa'), findsWidgets);
      expect(find.text('¿Cómo deseas ingresar hoy?'), findsOneWidget);
      expect(find.text('Elena Morales (Admin)'), findsNothing);
      expect(find.text('Martín Vega (Terapeuta)'), findsNothing);
    });
  });

  group('Luna Spa - Agenda y disponibilidad', () {
    test('Detecta choque de horario por especialista y por cabina', () {
      final spaData = demoSpaData();
      final apt = spaData.appointments.firstWhere((a) => a.id == 'apt-103');
      // Misma especialista, horario superpuesto (14:00 dura 90 min).
      expect(
        spaData.findScheduleConflict(
          date: apt.date,
          time: '15:00',
          durationMinutes: 60,
          workerName: apt.workerName,
        )?.id,
        apt.id,
      );
      // Otra especialista pero en la misma cabina.
      expect(
        spaData.findScheduleConflict(
          date: apt.date,
          time: '14:30',
          durationMinutes: 30,
          workerName: 'Laura Rojas',
          cabin: apt.cabinNumber,
        )?.id,
        apt.id,
      );
      // Justo al terminar ya está libre.
      expect(
        spaData.findScheduleConflict(
          date: apt.date,
          time: '15:30',
          durationMinutes: 60,
          workerName: apt.workerName,
        ),
        isNull,
      );
    });

    test('Reagendar conserva el estado de una cita sin anticipo', () {
      final spaData = demoSpaData();
      final pending = spaData.appointments.firstWhere(
        (a) => a.status == 'Pendiente',
      );
      spaData.rescheduleAppointment(
        pending.id,
        pending.date.add(const Duration(days: 3)),
        '10:00',
      );
      final updated = spaData.appointments.firstWhere(
        (a) => a.id == pending.id,
      );
      expect(updated.status, 'Pendiente');
      expect(updated.time, '10:00');
    });

    test('Renombrar a una especialista mantiene sus citas', () {
      final spaData = demoSpaData();
      final martin = spaData.workers.firstWhere((w) => w.name == 'Martín Vega');
      final before = spaData.appointments
          .where((a) => a.workerName == 'Martín Vega')
          .length;
      spaData.updateWorker(martin.copyWith(name: 'Martín Vega Soto'));
      expect(
        spaData.appointments
            .where((a) => a.workerName == 'Martín Vega Soto')
            .length,
        before,
      );
    });

    test('Lee franjas horarias escritas a mano', () {
      expect(SpaDataService.parseTimeRange('14:00 a 17:00'), (840, 1020));
      expect(SpaDataService.parseTimeRange('09:00 - 13:00 (Mañana)'), (
        540,
        780,
      ));
      expect(SpaDataService.parseTimeRange('17:00 a 14:00'), isNull);
      expect(SpaDataService.parseTimeRange('en la tarde'), isNull);
    });

    test('Las especialistas activas usan el mismo estado "Activo"', () {
      final spaData = demoSpaData();
      for (final w in spaData.workers) {
        expect(['Activo', 'Permiso', 'Inactivo'], contains(w.status));
      }
    });
  });
}

// Reglas del diseño aprobado (Stitch) que deben mantenerse.
void reglasDeFlujo() {
  group('Flujo de citas y permisos', () {
    test('No se finaliza una cita con saldo pendiente', () {
      final spa = demoSpaData();
      final apt = spa.appointments.firstWhere(
        (a) => a.status == 'Confirmada' && a.balanceDue > 0,
      );
      expect(spa.startAppointment(apt.id), isNotNull);
      expect(spa.finishAppointment(apt.id), isNull);
      spa.registerPayment(
        appointmentId: apt.id,
        amount: apt.balanceDue,
        paymentMethod: 'Efectivo Caja',
        type: 'Saldo Restante',
      );
      expect(spa.finishAppointment(apt.id), isNotNull);
      final done = spa.appointments.firstWhere((a) => a.id == apt.id);
      expect(done.status, 'Finalizada');
      expect(done.startedAt, isNotNull);
      expect(done.finishedAt, isNotNull);
    });

    test('Solo se inicia una cita confirmada', () {
      final spa = demoSpaData();
      final pending = spa.appointments.firstWhere(
        (a) => a.status == 'Pendiente',
      );
      expect(spa.startAppointment(pending.id), isNull);
    });

    test('Un permiso aprobado de varios días bloquea la agenda', () {
      final spa = demoSpaData();
      final worker = spa.workers.firstWhere((w) => w.status == 'Activo');
      final start = DateTime.now().add(const Duration(days: 20));
      final day = DateTime(start.year, start.month, start.day);
      spa.createScheduleRequest(
        ScheduleRequestModel(
          id: 'req-test',
          workerId: worker.id,
          workerName: worker.name,
          workerAvatar: '',
          workerRole: worker.roleName,
          requestDate: day,
          endDate: day.add(const Duration(days: 2)),
          timeSlot: 'Jornada completa',
          reasonCategory: 'Capacitación',
          justification: 'Curso',
          status: 'Pendiente',
        ),
      );
      spa.approveScheduleRequest('req-test');
      for (var i = 0; i < 3; i++) {
        expect(
          spa.scheduleProblem(
            date: day.add(Duration(days: i)),
            time: '11:00',
            durationMinutes: 60,
            workerName: worker.name,
          ),
          contains('permiso aprobado'),
        );
      }
      expect(
        spa.findApprovedLeave(
          date: day.add(const Duration(days: 3)),
          time: '11:00',
          durationMinutes: 60,
          workerName: worker.name,
        ),
        isNull,
      );
    });

    test('No se agenda en fecha pasada ni fuera de la jornada', () {
      final spa = demoSpaData();
      final worker = spa.workers.firstWhere((w) => w.status == 'Activo');
      final now = DateTime.now();
      expect(
        spa.scheduleProblem(
          date: now.subtract(const Duration(days: 1)),
          time: '11:00',
          durationMinutes: 60,
          workerName: worker.name,
        ),
        contains('fecha pasada'),
      );
      expect(
        spa.scheduleProblem(
          date: now.add(const Duration(days: 5)),
          time: '23:00',
          durationMinutes: 60,
          workerName: worker.name,
        ),
        contains('fuera de la jornada'),
      );
    });

    test('Rechazar una solicitud guarda la respuesta de administración', () {
      final spa = demoSpaData();
      final req = spa.scheduleRequests.firstWhere((r) => r.status == 'Pendiente');
      spa.rejectScheduleRequest(req.id, adminResponse: 'Sin dotación ese día.');
      final after = spa.scheduleRequests.firstWhere((r) => r.id == req.id);
      expect(after.status, 'Rechazada');
      expect(after.adminResponse, 'Sin dotación ese día.');
    });
  });
}
