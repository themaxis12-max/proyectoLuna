import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/services/auth_service.dart';
import 'package:luna_spa/services/spa_data_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import 'support/demo_data.dart';

/// Cita de prueba con [total] y [paid], en el estado [status].
AppointmentModel _apt(
  SpaDataService spa, {
  required String status,
  double total = 300.30,
  double paid = 0,
}) {
  final base = spa.appointments.firstWhere((a) => a.status == status);
  final apt = base.copyWith(
    totalAmount: total,
    amountPaid: paid,
    payments: const [],
  );
  spa.updateAppointment(apt);
  return spa.appointments.firstWhere((a) => a.id == apt.id);
}

void main() {
  group('centavos', () {
    test('abonos con decimales dejan el saldo exactamente en cero', () {
      final spa = demoSpaData();
      final apt = _apt(spa, status: 'En curso');
      expect(
        spa.registerPayment(
          appointmentId: apt.id,
          amount: 100.10,
          paymentMethod: 'Efectivo Caja',
          type: 'Abono',
        ),
        isNull,
      );
      expect(
        spa.registerPayment(
          appointmentId: apt.id,
          amount: 200.20,
          paymentMethod: 'Efectivo Caja',
          type: 'Saldo Restante',
        ),
        isNull,
      );
      final paid = spa.appointments.firstWhere((a) => a.id == apt.id);
      expect(paid.balanceDue, 0);
      expect(spa.changeStatus(apt.id, 'Finalizada'), isNull);
    });
  });

  group('registerPayment valida el monto', () {
    test('rechaza cero, negativos y montos mayores al saldo', () {
      final spa = demoSpaData();
      final apt = _apt(spa, status: 'Confirmada', total: 1000);
      String? pay(double amount) => spa.registerPayment(
        appointmentId: apt.id,
        amount: amount,
        paymentMethod: 'Efectivo Caja',
        type: 'Abono',
      );
      expect(pay(0), isNotNull);
      expect(pay(-50), isNotNull);
      expect(pay(1000.01), contains('supera el saldo'));
      final after = spa.appointments.firstWhere((a) => a.id == apt.id);
      expect(after.amountPaid, 0);
      expect(after.payments, isEmpty);
    });

    test('no cobra una cita cancelada', () {
      final spa = demoSpaData();
      final apt = _apt(spa, status: 'Confirmada', total: 1000);
      spa.cancelAppointment(apt.id, 'La clienta no puede venir');
      expect(
        spa.registerPayment(
          appointmentId: apt.id,
          amount: 100,
          paymentMethod: 'Efectivo Caja',
          type: 'Abono',
        ),
        contains('cerrada'),
      );
    });
  });

  test('cancelar no toca una cita finalizada', () {
    final spa = demoSpaData();
    final apt = _apt(spa, status: 'En curso', total: 100, paid: 100);
    expect(spa.changeStatus(apt.id, 'Finalizada'), isNull);
    spa.cancelAppointment(apt.id, 'por error');
    final after = spa.appointments.firstWhere((a) => a.id == apt.id);
    expect(after.status, 'Finalizada');
  });

  test('una cita en curso no se reagenda', () {
    final spa = demoSpaData();
    final apt = spa.appointments.firstWhere((a) => a.status == 'En curso');
    spa.rescheduleAppointment(
      apt.id,
      apt.date.add(const Duration(days: 1)),
      '18:00',
    );
    final after = spa.appointments.firstWhere((a) => a.id == apt.id);
    expect(after.date, apt.date);
    expect(after.time, apt.time);
  });

  test('renombrar un servicio también renombra sus citas', () {
    final spa = demoSpaData();
    final apt = spa.appointments.first;
    final service = spa.services.firstWhere((s) => s.name == apt.serviceName);
    spa.updateService(service.copyWith(name: 'Nombre nuevo'));
    expect(
      spa.appointments.firstWhere((a) => a.id == apt.id).serviceName,
      'Nombre nuevo',
    );
  });

  group('errores de inicio de sesión en español', () {
    test('credenciales inválidas', () {
      expect(
        AuthService.describeLoginError(
          const AuthException('Invalid login credentials', statusCode: '400'),
        ),
        startsWith('El correo o la contraseña no coinciden'),
      );
    });

    test('los mensajes propios de la app se respetan', () {
      expect(
        AuthService.describeLoginError(
          const AuthException('Este rol todavía no tiene acceso.'),
        ),
        'Este rol todavía no tiene acceso.',
      );
    });

    test('un error desconocido no se muestra en inglés', () {
      expect(
        AuthService.describeLoginError(
          const AuthException('Something odd', statusCode: '500'),
        ),
        'No pudimos iniciar sesión. Intenta de nuevo en un momento.',
      );
    });
  });
}
