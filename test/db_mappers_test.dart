import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/core/utils/ids.dart';
import 'package:luna_spa/data/db_mappers.dart';
import 'package:luna_spa/models/schedule_request_model.dart';

ScheduleRequestModel _req({
  required DateTime first,
  DateTime? last,
  String slot = 'Jornada completa',
}) => ScheduleRequestModel(
  id: 'r1',
  workerId: 'w1',
  workerName: 'Ana',
  workerAvatar: '',
  workerRole: '',
  requestDate: first,
  endDate: last,
  timeSlot: slot,
  reasonCategory: 'Cita médica o procedimiento de salud',
  justification: 'Control',
  status: 'Pendiente',
);

void main() {
  group('ids', () {
    test('newId genera UUID v4 distintos', () {
      final a = newId(), b = newId();
      expect(isUuid(a), isTrue);
      expect(a[14], '4');
      expect(a, isNot(b));
      expect(isUuid('apt-123'), isFalse);
    });
  });

  group('valores fijos', () {
    test('estados de cita ida y vuelta', () {
      for (final s in [
        'Pendiente',
        'Confirmada',
        'En curso',
        'Finalizada',
        'Cancelada',
      ]) {
        expect(appointmentStatusFromDb(appointmentStatusToDb(s)), s);
      }
      expect(appointmentStatusToDb('En curso'), 'en_proceso');
      expect(appointmentStatusFromDb('no_asistio'), 'Cancelada');
    });

    test('métodos de pago del formulario', () {
      expect(paymentMethodToDb('POS Redelcom (Débito)'), 'tarjeta');
      expect(paymentMethodToDb('Tarjeta Crédito'), 'tarjeta');
      expect(paymentMethodToDb('Efectivo Caja'), 'efectivo');
      expect(paymentMethodToDb('Transferencia'), 'transferencia');
      expect(paymentMethodToDb('Cheque'), 'otro');
    });

    test('tipos de pago', () {
      expect(paymentTypeToDb('Anticipo 30%'), 'anticipo');
      expect(paymentTypeToDb('Saldo Restante'), 'liquidacion');
      expect(paymentTypeToDb('Pago Completo'), 'liquidacion');
      expect(paymentTypeToDb('Abono'), 'abono');
      expect(
        paymentTypeFromDb('liquidacion', coversTotal: true),
        'Pago Completo',
      );
      expect(paymentTypeFromDb('liquidacion'), 'Saldo Restante');
    });

    test('motivo de solicitud → tipo', () {
      expect(
        requestTypeToDb('Cita médica o procedimiento de salud'),
        'ausencia',
      );
      expect(
        requestTypeToDb('Permiso de índole personal / Familiar'),
        'permiso',
      );
      expect(requestTypeToDb('Capacitación y Perfeccionamiento Spa'), 'otro');
    });

    test('promociones ida y vuelta', () {
      for (final t in [
        'Paquete de servicios',
        'Descuento %',
        'Descuento fijo',
        'Beneficio adicional',
      ]) {
        expect(promotionTypeFromDb(promotionTypeToDb(t)), t);
      }
      expect(
        promotionStatusFromDb(promotionStatusToDb('Programada')),
        'Programada',
      );
    });
  });

  group('fechas', () {
    test('toDbTimestamp conserva la hora local', () {
      final ts = toDbTimestamp(DateTime(2026, 12, 3), '09:30');
      final back = fromDbTimestamp(ts);
      expect(back, DateTime(2026, 12, 3, 9, 30));
      expect(
        fromDbTimestamp(
          toDbTimestamp(DateTime(2026, 12, 3), '09:30', plusMinutes: 90),
        ),
        DateTime(2026, 12, 3, 11),
      );
    });

    test('permiso de jornada completa de varios días', () {
      final req = _req(
        first: DateTime(2026, 12, 3),
        last: DateTime(2026, 12, 5),
      );
      final r = requestRangeToDb(req);
      expect(fromDbTimestamp(r.inicio), DateTime(2026, 12, 3));
      expect(fromDbTimestamp(r.fin), DateTime(2026, 12, 6));
      final back = requestRangeFromDb(r.inicio, r.fin);
      expect(back.first, DateTime(2026, 12, 3));
      expect(back.last, DateTime(2026, 12, 5));
      expect(back.slot, 'Jornada completa');
    });

    test('permiso por franja en un solo día', () {
      final req = _req(first: DateTime(2026, 12, 3), slot: '14:00 - 18:00');
      final r = requestRangeToDb(req);
      final back = requestRangeFromDb(r.inicio, r.fin);
      expect(back.first, DateTime(2026, 12, 3));
      expect(back.last, isNull);
      expect(back.slot, '14:00 - 18:00');
    });
  });

  group('filas → modelos', () {
    test('cita con servicio, cabina y pagos', () {
      final inicio = toDbTimestamp(DateTime(2026, 12, 3), '10:00');
      final a = appointmentFromRow({
        'id': 'c1',
        'cliente_id': 'cl1',
        'estado': 'en_proceso',
        'inicio': inicio,
        'fin': toDbTimestamp(DateTime(2026, 12, 3), '11:00'),
        'notas': null,
        'motivo_cancelacion': null,
        'inicio_real': toDbTimestamp(DateTime(2026, 12, 3), '10:05'),
        'fin_real': null,
        'clientes': {
          'id': 'cl1',
          'nombre': 'Lucía',
          'telefono': '555',
          'email': null,
        },
        'cabinas': {'nombre': 'Cabina 2'},
        'cita_servicios': [
          {
            'inicio': inicio,
            'precio_acordado': 1200,
            'duracion_min': 60,
            'servicios': {
              'nombre': 'Masaje relajante',
              'categorias_servicio': {'nombre': 'Masajes'},
            },
            'trabajadores': {'nombre': 'Ana'},
          },
        ],
        'pagos': [
          {
            'id': 'p1',
            'cita_id': 'c1',
            'tipo': 'anticipo',
            'monto': '360.00',
            'metodo': 'tarjeta',
            'estado': 'registrado',
            'referencia': 'REC-1',
            'notas': null,
            'fecha_pago': inicio,
          },
          {
            'id': 'p2',
            'cita_id': 'c1',
            'tipo': 'abono',
            'monto': 100,
            'metodo': 'efectivo',
            'estado': 'anulado',
            'referencia': null,
            'notas': null,
            'fecha_pago': inicio,
          },
        ],
      });
      expect(a.status, 'En curso');
      expect(a.clientId, 'cl1');
      expect(a.clientName, 'Lucía');
      expect(a.serviceName, 'Masaje relajante');
      expect(a.serviceCategory, 'Masajes');
      expect(a.workerName, 'Ana');
      expect(a.cabinNumber, 'Cabina 2');
      expect(a.date, DateTime(2026, 12, 3));
      expect(a.time, '10:00');
      expect(a.durationMinutes, 60);
      expect(a.totalAmount, 1200);
      expect(a.amountPaid, 360, reason: 'el pago anulado no cuenta');
      expect(a.payments, hasLength(1));
      expect(a.payments.single.paymentMethod, 'Tarjeta');
      expect(a.startedAt, '10:05');
      expect(a.finishedAt, isNull);
    });

    test('especialista con jornada y servicios habilitados', () {
      final w = workerFromRow({
        'id': 'w1',
        'nombre': 'Ana',
        'telefono': null,
        'email': 'ana@spa.mx',
        'puesto': 'Terapeuta',
        'activo': true,
        'horarios_laborales': [
          {'dia_semana': 2, 'hora_inicio': '09:00:00', 'hora_fin': '18:00:00'},
        ],
        'trabajador_servicio': [
          {
            'activo': true,
            'servicios': {'nombre': 'Masaje'},
          },
          {
            'activo': false,
            'servicios': {'nombre': 'Facial'},
          },
        ],
      });
      expect(w.workingHours, '09:00 - 18:00');
      expect(w.specialties, ['Masaje']);
      expect(w.roleName, 'Terapeuta');
      expect(w.isActive, isTrue);
    });

    test('especialista "En pausa" se guarda inactiva y vuelve igual', () {
      final w = workerFromRow({'id': 'w1', 'nombre': 'Ana', 'activo': false});
      expect(w.status, 'En pausa');
      expect(w.isActive, isFalse);
      expect(workerToRow(w)['activo'], isFalse);
      expect(workerToRow(w.copyWith(status: 'Activo'))['activo'], isTrue);
    });

    test('cuenta vinculada: se lee, se guarda y se puede quitar', () {
      final w = workerFromRow({'id': 'w1', 'nombre': 'Ana', 'perfil_id': 'p1'});
      expect(w.profileId, 'p1');
      expect(workerToRow(w)['perfil_id'], 'p1');
      final unlinked = w.copyWith(clearProfile: true);
      expect(unlinked.profileId, isNull);
      expect(workerToRow(unlinked).containsKey('perfil_id'), isTrue);
      expect(workerToRow(unlinked)['perfil_id'], isNull);
    });

    test('jornada → filas para los 7 días', () {
      final rows = workingHoursToRows('w1', '09:00 - 18:00');
      expect(rows, hasLength(7));
      expect(rows.first['hora_inicio'], '09:00:00');
      expect(rows.last['dia_semana'], 7);
      expect(workingHoursToRows('w1', 'sin horario'), isEmpty);
    });

    test('textos vacíos se guardan como null', () {
      expect(emptyToNull('  '), isNull);
      expect(emptyToNull(' a '), 'a');
    });
  });

  group('reglas del equipo', () {
    test('cobro por validar, cita por reasignar y sesión de paquete', () {
      final inicio = toDbTimestamp(DateTime(2026, 12, 3), '10:00');
      final a = appointmentFromRow({
        'id': 'c1',
        'cliente_id': 'cl1',
        'estado': 'confirmada',
        'inicio': inicio,
        'fin': toDbTimestamp(DateTime(2026, 12, 3), '11:00'),
        'por_reasignar': true,
        'paquete_consumos': [
          {'paquete_id': 'pq1'},
        ],
        'cita_servicios': [
          {
            'inicio': inicio,
            'precio_acordado': 1000,
            'duracion_min': 60,
            'servicios': {'nombre': 'Masaje'},
            'trabajadores': {'nombre': 'Ana'},
          },
        ],
        'pagos': [
          {
            'id': 'p1',
            'cita_id': 'c1',
            'tipo': 'abono',
            'monto': 300,
            'metodo': 'efectivo',
            'estado': 'por_validar',
            'fecha_pago': inicio,
          },
        ],
      });
      expect(a.needsReassignment, isTrue);
      expect(a.packageId, 'pq1');
      expect(a.amountPaid, 300, reason: 'por validar cuenta para el saldo');
      expect(a.payments.single.pendingValidation, isTrue);
      expect(a.pendingValidationAmount, 300);
    });

    test('paquete vendido con sesiones usadas', () {
      final p = clientPackageFromRow({
        'id': 'pq1',
        'cliente_id': 'cl1',
        'promocion_id': 'pr1',
        'nombre': 'Relax x4',
        'precio': '2500.00',
        'metodo': 'tarjeta',
        'estado': 'activo',
        'vendido_en': toDbTimestamp(DateTime(2026, 12, 1), '12:00'),
        'paquete_cliente_servicios': [
          {
            'servicio_id': 's1',
            'sesiones': 4,
            'servicios': {'nombre': 'Masaje'},
          },
        ],
        'paquete_consumos': [
          {'servicio_id': 's1', 'cita_id': 'c1'},
        ],
      });
      expect(p.price, 2500);
      expect(p.paymentMethod, 'Tarjeta');
      expect(p.remainingFor('Masaje'), 3);
      expect(p.usable, isTrue);
    });

    test('promoción paquete: sesiones ida y vuelta', () {
      final promo = promotionFromRow({
        'id': 'pr1',
        'nombre': 'Relax',
        'tipo': 'paquete',
        'precio_normal': 4000,
        'precio_final': 3000,
        'vigente_desde': '2026-12-01',
        'vigente_hasta': '2026-12-31',
        'estado': 'activa',
        'promocion_servicios': [
          {
            'sesiones': 4,
            'servicios': {'nombre': 'Masaje'},
          },
        ],
      });
      expect(promo.isPackage, isTrue);
      expect(promo.sessionsFor('Masaje'), 4);
      final params = promotionParams(promo, serviceIds: ['s1'], sessions: [4]);
      expect(params['p_sesiones'], [4]);
      expect(
        promotionParams(promo, serviceIds: ['s1']).containsKey('p_sesiones'),
        isFalse,
        reason: 'sin sesiones se llama como la versión anterior',
      );
    });
  });
}
