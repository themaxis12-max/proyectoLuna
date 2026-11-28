// Pruebas de las reglas y ajustes acordados por el equipo (documento de
// pendientes): cobros por validar, reembolsos, permisos sin sustituta,
// pausa de especialistas, paquetes, letra mínima y uso con teclado.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/core/theme/readable.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/client_package_model.dart';
import 'package:luna_spa/models/payment_model.dart';
import 'package:luna_spa/models/promotion_model.dart';
import 'package:luna_spa/services/cash_summary.dart';
import 'package:luna_spa/services/spa_data_service.dart';
import 'package:luna_spa/widgets/tappable.dart';

import 'support/demo_data.dart';

AppointmentModel _openWithBalance(SpaDataService spa) =>
    spa.appointments.firstWhere(
      (a) =>
          (a.status == 'Confirmada' || a.status == 'Pendiente') &&
          a.balanceDue > 0,
    );

void main() {
  group('Cobros por validar', () {
    test('el efectivo de una especialista queda por validar', () {
      final spa = demoSpaData()..adminSession = false;
      final apt = _openWithBalance(spa);
      expect(
        spa.registerPayment(
          appointmentId: apt.id,
          amount: 100,
          paymentMethod: 'Efectivo Caja',
          type: 'Abono',
        ),
        isNull,
      );
      final p = spa.paymentsToValidate.single;
      expect(p.appointment.id, apt.id);
      expect(p.payment.pendingValidation, isTrue);
      // Cuenta para el saldo de la cita.
      final after = spa.appointments.firstWhere((a) => a.id == apt.id);
      expect(after.amountPaid, apt.amountPaid + 100);
    });

    test('con tarjeta o siendo administración no queda por validar', () {
      final spa = demoSpaData()..adminSession = false;
      spa.registerPayment(
        appointmentId: _openWithBalance(spa).id,
        amount: 50,
        paymentMethod: 'Tarjeta de débito',
        type: 'Abono',
      );
      final admin = demoSpaData();
      admin.registerPayment(
        appointmentId: _openWithBalance(admin).id,
        amount: 50,
        paymentMethod: 'Efectivo Caja',
        type: 'Abono',
      );
      expect(spa.paymentsToValidate, isEmpty);
      expect(admin.paymentsToValidate, isEmpty);
    });

    test('confirmar lo deja contar en caja; rechazar devuelve el saldo', () {
      final spa = demoSpaData()..adminSession = false;
      final apt = _openWithBalance(spa);
      spa.registerPayment(
        appointmentId: apt.id,
        amount: 100,
        paymentMethod: 'Efectivo Caja',
        type: 'Abono',
      );
      final id = spa.paymentsToValidate.single.payment.id;
      expect(spa.resolveCashPayment(id, approve: false), isNull);
      final after = spa.appointments.firstWhere((a) => a.id == apt.id);
      expect(after.amountPaid, apt.amountPaid);
      expect(after.payments.any((p) => p.id == id), isFalse);
      expect(spa.resolveCashPayment(id, approve: true), isNotNull);
    });

    test('la caja no cuenta lo que falta validar', () {
      final apt = AppointmentModel(
        id: 'a',
        clientName: 'C',
        clientPhone: '',
        clientEmail: '',
        clientAvatar: '',
        serviceName: 'S',
        serviceCategory: 'X',
        durationMinutes: 60,
        totalAmount: 1000,
        workerName: 'W',
        workerAvatar: '',
        date: DateTime(2026, 12, 1),
        time: '10:00',
        status: 'Finalizada',
        amountPaid: 1000,
        cabinNumber: 'Cabina 1',
        notes: '',
        payments: [
          PaymentModel(
            id: 'p1',
            appointmentId: 'a',
            amount: 600,
            paymentMethod: 'Tarjeta',
            type: 'Anticipo',
            date: DateTime(2026, 12, 1),
            receiptNumber: '',
          ),
          PaymentModel(
            id: 'p2',
            appointmentId: 'a',
            amount: 400,
            paymentMethod: 'Efectivo',
            type: 'Saldo Restante',
            date: DateTime(2026, 12, 1),
            receiptNumber: '',
            pendingValidation: true,
          ),
        ],
      );
      final s = CashSummary.of([apt], const []);
      expect(s.received, 600);
      expect(s.cash, 0);
      expect(s.toValidate, 400);
    });
  });

  group('Reembolsos', () {
    test('restan de lo pagado y no superan lo cobrado', () {
      final spa = demoSpaData();
      final apt = spa.appointments.firstWhere((a) => a.amountPaid > 0);
      expect(
        spa.registerRefund(
          appointmentId: apt.id,
          amount: apt.amountPaid + 1,
          paymentMethod: 'Efectivo Caja',
        ),
        isNotNull,
      );
      expect(
        spa.registerRefund(
          appointmentId: apt.id,
          amount: 10,
          paymentMethod: 'Efectivo Caja',
          notes: 'Motivo: prueba',
        ),
        isNull,
      );
      final after = spa.appointments.firstWhere((a) => a.id == apt.id);
      expect(after.amountPaid, apt.amountPaid - 10);
      expect(after.payments.last.isRefund, isTrue);
      expect(after.payments.last.signedAmount, -10);
    });
  });

  group('Permisos y pausa', () {
    test('aprobar sin sustituta deja las citas por reasignar', () {
      final spa = demoSpaData();
      final req = spa.scheduleRequests.firstWhere(
        (r) => r.status == 'Pendiente' && spa.hasLeaveConflict(r),
      );
      final affected = spa
          .leaveConflicts(req)
          .where((a) => a.status == 'Pendiente' || a.status == 'Confirmada')
          .map((a) => a.id)
          .toSet();
      expect(spa.approveScheduleRequest(req.id), isNull);
      for (final a in spa.appointments.where((a) => affected.contains(a.id))) {
        expect(a.needsReassignment, isTrue);
        expect(a.notes, contains('Por reasignar'));
      }
      // Asignarle otra especialista quita la marca.
      final apt = spa.appointments.firstWhere((a) => affected.contains(a.id));
      final other = spa.workers.firstWhere(
        (w) => w.name != apt.workerName && w.isActive,
      );
      spa.updateAppointment(apt.copyWith(workerName: other.name));
      expect(
        spa.appointments.firstWhere((a) => a.id == apt.id).needsReassignment,
        isFalse,
      );
    });

    test('citas próximas de una especialista para avisar al pausarla', () {
      final spa = demoSpaData();
      final w = spa.workers.first;
      final upcoming = spa.upcomingFor(w.name);
      expect(
        upcoming.every(
          (a) =>
              a.workerName == w.name &&
              (a.status == 'Pendiente' || a.status == 'Confirmada'),
        ),
        isTrue,
      );
    });
  });

  group('Paquetes', () {
    test('vender, usar sesiones y devolverlas al cancelar', () {
      final spa = demoSpaData();
      final client = spa.clients.first;
      final service = spa.services.first;
      final promo = PromotionModel(
        id: 'promo-paq',
        name: 'Paquete prueba',
        description: '',
        type: PromotionModel.packageType,
        serviceNames: [service.name],
        normalPrice: service.price * 2,
        finalPrice: service.price * 1.5,
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2030, 1, 1),
        status: 'Activa',
        sessions: {service.name: 2},
      );
      expect(
        spa.sellPackage(
          client: client,
          promotion: promo,
          paymentMethod: 'Tarjeta',
        ),
        isNull,
      );
      final pkg = spa.packagesOf(client.id).single;
      expect(pkg.remainingFor(service.name), 2);
      expect(spa.usablePackagesFor(client.id, service.name), [pkg]);

      // Una cita del cliente con ese servicio usa una sesión.
      final apt = AppointmentModel(
        id: 'apt-paq',
        clientId: client.id,
        clientName: client.name,
        clientPhone: client.phone,
        clientEmail: client.email,
        clientAvatar: '',
        serviceName: service.name,
        serviceCategory: service.category,
        serviceId: service.id,
        durationMinutes: service.durationMinutes,
        totalAmount: 0,
        workerName: spa.workers.first.name,
        workerAvatar: '',
        date: DateTime(2030, 1, 10),
        time: '10:00',
        status: 'Confirmada',
        amountPaid: 0,
        cabinNumber: 'Cabina 1',
        notes: '',
      );
      spa.addAppointment(apt);
      spa.setAppointmentPackage(apt.id, pkg.id);
      expect(spa.packagesOf(client.id).single.remainingFor(service.name), 1);

      // Cancelar devuelve la sesión.
      spa.cancelAppointment(apt.id, 'prueba');
      spa.setAppointmentPackage(apt.id, null);
      expect(spa.packagesOf(client.id).single.remainingFor(service.name), 2);
    });

    test('no se vende una promoción que no es paquete', () {
      final spa = demoSpaData();
      final promo = spa.promotions.first.copyWith(status: 'Activa');
      if (promo.isPackage) return;
      expect(
        spa.sellPackage(
          client: spa.clients.first,
          promotion: promo,
          paymentMethod: 'Tarjeta',
        ),
        isNotNull,
      );
    });

    test('la venta de paquetes entra a caja', () {
      final s = CashSummary.of(
        const [],
        const [],
        packageSales: [
          ClientPackageModel(
            id: 'k',
            clientId: 'c',
            name: 'P',
            price: 900,
            paymentMethod: 'Efectivo',
            soldAt: DateTime(2026, 12, 1),
            items: const [],
          ),
        ],
      );
      expect(s.received, 900);
      expect(s.cash, 900);
      expect(s.packageSales, 900);
    });
  });

  group('Promociones en citas', () {
    PromotionModel promo(
      String type, {
      List<String> services = const ['Masaje'],
      double normal = 1000,
      double finalPrice = 800,
      String status = 'Activa',
    }) => PromotionModel(
      id: 'p-$type',
      name: 'Promo $type',
      description: 'Toalla caliente',
      type: type,
      serviceNames: services,
      normalPrice: normal,
      finalPrice: finalPrice,
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 31),
      status: status,
    );

    test('aplica solo al servicio incluido, vigente y no pausada', () {
      final p = promo('Descuento %');
      expect(p.appliesTo('Masaje', DateTime(2026, 12, 1, 18)), isTrue);
      expect(p.appliesTo('Masaje', DateTime(2026, 12, 31)), isTrue);
      expect(p.appliesTo('Masaje', DateTime(2027, 1, 1)), isFalse);
      expect(p.appliesTo('Facial', DateTime(2026, 12, 10)), isFalse);
      expect(
        promo(
          'Descuento %',
          status: 'Pausada',
        ).appliesTo('Masaje', DateTime(2026, 12, 10)),
        isFalse,
      );
      expect(
        promo(
          PromotionModel.packageType,
        ).appliesTo('Masaje', DateTime(2026, 12, 10)),
        isFalse,
      );
    });

    test('calcula el precio según el tipo', () {
      // 20 % de descuento.
      expect(promo('Descuento %').priceFor(500), 400);
      // $200 fijos en una promo de un servicio.
      expect(promo('Descuento fijo').priceFor(500), 300);
      // $200 fijos repartidos entre dos servicios: le toca la mitad.
      expect(
        promo('Descuento fijo', services: ['Masaje', 'Facial']).priceFor(500),
        400,
      );
      // El beneficio no cambia el precio; nunca baja de 0.
      expect(promo('Beneficio adicional').priceFor(500), 500);
      expect(promo('Descuento fijo', finalPrice: 0).priceFor(500), 0);
    });

    test('el servicio lista solo las promociones aplicables', () {
      final spa = demoSpaData();
      final service = spa.services.first;
      final date = DateTime(2026, 12, 10);
      final list = spa.applicablePromotionsFor(service.name, date);
      expect(list.every((p) => p.appliesTo(service.name, date)), isTrue);
      expect(list.any((p) => p.isPackage), isFalse);
    });
  });

  group('Diseño', () {
    test('letra mínima: 12 px en texto y 11 px en etiquetas', () {
      expect(readableSize(8), 12);
      expect(readableSize(8, label: true), 11);
      expect(readableSize(14), 14);
    });

    testWidgets('Tappable se usa con Tab y Enter', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Tappable(
              onTap: () => taps++,
              child: const SizedBox(width: 100, height: 40),
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, 1);
      await tester.tap(find.byType(Tappable));
      expect(taps, 2);
    });
  });
}
