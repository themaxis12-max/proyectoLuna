import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/core/utils/format.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/client_model.dart';
import 'package:luna_spa/models/promotion_model.dart';
import 'package:luna_spa/models/schedule_request_model.dart';
import 'package:luna_spa/models/service_model.dart';
import 'package:luna_spa/models/worker_model.dart';
import 'package:luna_spa/services/spa_data_service.dart';

// Reglas de negocio de SpaDataService con datos mínimos propios (no depende
// de los datos de ejemplo). Fecha futura para que no choque con "hoy".
final _day = DateTime(2030, 6, 10);

WorkerModel _worker(String id, String name) => WorkerModel(
  id: id,
  name: name,
  roleName: 'Terapeuta',
  email: '$id@test.local',
  phone: '',
  avatarUrl: '',
  status: 'Activo',
  workingHours: '09:00 - 20:00',
  specialties: const [],
);

AppointmentModel _apt(
  String id, {
  String worker = 'Ana',
  DateTime? date,
  String time = '10:00',
  int duration = 60,
  String status = 'Pendiente',
  double total = 50000,
  double paid = 0,
  String cabin = 'Cabina 1',
  String client = 'Clienta',
  String phone = '111',
  String email = 'c@test.local',
}) => AppointmentModel(
  id: id,
  clientName: client,
  clientPhone: phone,
  clientEmail: email,
  clientAvatar: '',
  serviceName: 'Masaje',
  serviceCategory: 'Masajes',
  durationMinutes: duration,
  totalAmount: total,
  workerName: worker,
  workerAvatar: '',
  date: date ?? _day,
  time: time,
  status: status,
  amountPaid: paid,
  cabinNumber: cabin,
  notes: '',
);

ScheduleRequestModel _leave(
  String id, {
  String worker = 'Ana',
  DateTime? from,
  DateTime? to,
  String slot = '09:00 - 20:00',
  String status = 'Pendiente',
  String? conflictingAppointmentId,
}) => ScheduleRequestModel(
  id: id,
  workerId: 'w-ana',
  workerName: worker,
  workerAvatar: '',
  workerRole: 'Terapeuta',
  requestDate: from ?? _day,
  endDate: to,
  timeSlot: slot,
  reasonCategory: 'Asunto personal',
  justification: '',
  status: status,
  conflictingAppointmentId: conflictingAppointmentId,
);

SpaDataService _spa({
  List<AppointmentModel> appointments = const [],
  List<ScheduleRequestModel> requests = const [],
  List<ClientModel>? clients,
  List<PromotionModel>? promotions,
}) => SpaDataService()
  ..loadData(
    workers: [_worker('w-ana', 'Ana'), _worker('w-bea', 'Bea')],
    appointments: appointments,
    scheduleRequests: requests,
    clients: clients,
    promotions: promotions,
  );

AppointmentModel _find(SpaDataService spa, String id) =>
    spa.appointments.firstWhere((a) => a.id == id);

void main() {
  substituteTests();
  group('Cambio de estado (changeStatus)', () {
    test('El anticipo del 30 % es solo sugerido: confirma sin pago', () {
      final spa = _spa(appointments: [_apt('a1', paid: 0)]);
      expect(spa.changeStatus('a1', 'Confirmada'), isNull);
      expect(_find(spa, 'a1').status, 'Confirmada');
    });

    test('El anticipo sugerido se redondea al peso', () {
      // 30 % de 45.555 = 13.666,5 → 13.667
      expect(AppointmentModel.depositFor(45555), 13667);
      expect(_apt('a1', total: 45555, paid: 13667).meetsDeposit, isTrue);
      expect(_apt('a2', total: 45555, paid: 13666).meetsDeposit, isFalse);
    });

    test('Solo permite las transiciones del diseño', () {
      final spa = _spa(
        appointments: [
          _apt('pend'),
          _apt('conf', status: 'Confirmada', time: '12:00'),
          _apt('fin', status: 'Finalizada', paid: 50000, time: '14:00'),
          _apt('canc', status: 'Cancelada', time: '16:00'),
        ],
      );
      // Pendiente no salta directo a En curso ni a Finalizada.
      expect(spa.changeStatus('pend', 'En curso'), isNotNull);
      expect(spa.changeStatus('pend', 'Finalizada'), isNotNull);
      expect(_find(spa, 'pend').status, 'Pendiente');
      // Confirmada puede volver a Pendiente.
      expect(spa.changeStatus('conf', 'Pendiente'), isNull);
      expect(_find(spa, 'conf').status, 'Pendiente');
      // Las cerradas no cambian.
      expect(spa.changeStatus('fin', 'En curso'), 'Esta cita ya está cerrada.');
      expect(
        spa.changeStatus('canc', 'Pendiente'),
        'Esta cita ya está cerrada.',
      );
      // Cancelar se hace con su propio flujo (pide el motivo).
      expect(
        spa.changeStatus('pend', 'Cancelada'),
        'Usa Cancelar cita para registrar el motivo.',
      );
      expect(_find(spa, 'pend').status, 'Pendiente');
    });

    test('Solo inicia citas confirmadas y registra la hora real', () {
      final spa = _spa(
        appointments: [
          _apt('pend'),
          _apt('conf', status: 'Confirmada', paid: 15000, time: '12:00'),
        ],
      );
      expect(spa.changeStatus('pend', 'En curso'), isNotNull);
      expect(spa.changeStatus('conf', 'En curso'), isNull);
      expect(_find(spa, 'conf').status, 'En curso');
      expect(_find(spa, 'conf').startedAt, isNotNull);
    });

    test('No finaliza con saldo pendiente; sí cuando está pagada', () {
      final spa = _spa(
        appointments: [
          _apt('debe', status: 'En curso', paid: 15000),
          _apt('ok', status: 'En curso', paid: 50000, time: '12:00'),
        ],
      );
      final reason = spa.changeStatus('debe', 'Finalizada');
      expect(reason, contains('saldo'));
      expect(SpaDataService.isBalanceRejection(reason), isTrue);
      expect(
        SpaDataService.isBalanceRejection('Esta cita ya está cerrada.'),
        isFalse,
      );
      expect(_find(spa, 'debe').status, 'En curso');
      expect(spa.changeStatus('ok', 'Finalizada'), isNull);
      expect(_find(spa, 'ok').finishedAt, isNotNull);
    });

    test('Una cita inexistente devuelve un motivo', () {
      expect(_spa().changeStatus('nada', 'Cancelada'), isNotNull);
    });
  });

  test('Solo el pago completo confirma la cita pendiente', () {
    final spa = _spa(appointments: [_apt('a1')]);
    // Cubrir el 30 % ya no confirma: el anticipo es solo sugerido.
    spa.registerPayment(
      appointmentId: 'a1',
      amount: 15000,
      paymentMethod: 'Efectivo Caja',
      type: 'Abono',
    );
    expect(_find(spa, 'a1').status, 'Pendiente');
    spa.registerPayment(
      appointmentId: 'a1',
      amount: 35000,
      paymentMethod: 'Efectivo Caja',
      type: 'Saldo Restante',
    );
    expect(_find(spa, 'a1').status, 'Confirmada');
    expect(_find(spa, 'a1').payments, hasLength(2));
  });

  test('El anticipo del formulario no cambia el estado elegido', () {
    final spa = _spa(appointments: [_apt('a1')]);
    spa.registerPayment(
      appointmentId: 'a1',
      amount: 50000,
      paymentMethod: 'Transferencia',
      type: 'Pago Completo',
      promote: false,
    );
    expect(_find(spa, 'a1').status, 'Pendiente');
    expect(_find(spa, 'a1').balanceDue, 0);
  });

  group('Disponibilidad (checkSlot)', () {
    test('Rechaza un choque con otra cita de la misma especialista', () {
      final spa = _spa(appointments: [_apt('a1', time: '10:00')]);
      final r = spa.checkSlot(
        date: _day,
        time: '10:30',
        durationMinutes: 60,
        workerName: 'Ana',
      );
      expect(r.error, contains('Ana ya tiene una cita'));
      expect(r.cabin, isNull);
    });

    test('Ignora la propia cita al reagendarla', () {
      final spa = _spa(appointments: [_apt('a1', time: '10:00')]);
      final r = spa.checkSlot(
        date: _day,
        time: '10:30',
        durationMinutes: 60,
        workerName: 'Ana',
        ignoreId: 'a1',
      );
      expect(r.error, isNull);
      expect(r.cabin, 'Cabina 1');
    });

    test('Asigna la primera cabina libre y avisa si no queda ninguna', () {
      final spa = _spa(
        appointments: [
          _apt('c1', worker: 'X', cabin: 'Cabina 1'),
          _apt('c2', worker: 'Y', cabin: 'Cabina 2'),
        ],
      );
      final libre = spa.checkSlot(
        date: _day,
        time: '10:00',
        durationMinutes: 60,
        workerName: 'Bea',
      );
      expect(libre.cabin, 'Cabina 3 - Suite');

      spa.addAppointment(_apt('c3', worker: 'Z', cabin: 'Cabina 3 - Suite'));
      final llena = spa.checkSlot(
        date: _day,
        time: '10:00',
        durationMinutes: 60,
        workerName: 'Bea',
      );
      expect(llena.error, contains('No hay cabinas'));
    });

    test('Las citas canceladas no ocupan el horario', () {
      final spa = _spa(
        appointments: [_apt('a1', status: 'Cancelada', time: '10:00')],
      );
      final r = spa.checkSlot(
        date: _day,
        time: '10:00',
        durationMinutes: 60,
        workerName: 'Ana',
      );
      expect(r.error, isNull);
    });
  });

  group('Permisos', () {
    test('Los conflictos se recalculan con la agenda actual', () {
      final req = _leave('r1', slot: '14:00 - 18:00');
      final spa = _spa(
        appointments: [
          _apt('dentro', time: '15:00'),
          _apt('fuera', time: '10:00'),
          _apt('cancelada', time: '16:00', status: 'Cancelada'),
          _apt('otra', worker: 'Bea', time: '15:00'),
        ],
        requests: [req],
      );
      expect(spa.leaveConflicts(req).map((a) => a.id), ['dentro']);
      expect(spa.hasLeaveConflict(req), isTrue);

      spa.cancelAppointment('dentro', 'La clienta no puede');
      expect(spa.hasLeaveConflict(req), isFalse);
    });

    test('Un permiso de varios días revisa cada día del rango', () {
      // Rango que cruza el cambio de horario de abril en Chile.
      final req = _leave(
        'r1',
        from: DateTime(2030, 4, 5),
        to: DateTime(2030, 4, 8),
      );
      expect(req.dayCount, 4);
      final spa = _spa(
        appointments: [
          _apt('d1', date: DateTime(2030, 4, 6)),
          _apt('d2', date: DateTime(2030, 4, 8), time: '18:00'),
          _apt('despues', date: DateTime(2030, 4, 9)),
        ],
        requests: [req],
      );
      expect(spa.leaveConflicts(req).map((a) => a.id), ['d1', 'd2']);
    });

    test('Al aprobar solo se reasignan las citas que siguen afectadas', () {
      // La solicitud guardó 'movida' como conflicto, pero después se pasó a
      // otro día: no debe reasignarse.
      final req = _leave(
        'r1',
        slot: '09:00 - 13:00',
        conflictingAppointmentId: 'movida',
      );
      final spa = _spa(
        appointments: [
          _apt('afectada', time: '10:00'),
          _apt('movida', time: '11:00', date: DateTime(2030, 6, 11)),
        ],
        requests: [req],
      );
      spa.approveScheduleRequest('r1', reassignedWorkerName: 'Bea');

      expect(_find(spa, 'afectada').workerName, 'Bea');
      expect(_find(spa, 'movida').workerName, 'Ana');
      expect(spa.scheduleRequests.single.status, 'Aprobada');
      expect(spa.pendingRequestCount, 0);
    });
  });

  group('Promociones', () {
    PromotionModel promo(String status) => PromotionModel(
      id: 'p1',
      name: 'Promo',
      description: '',
      type: 'Descuento %',
      serviceNames: const [],
      normalPrice: 100,
      finalPrice: 80,
      startDate: DateTime(2030, 1, 1),
      endDate: DateTime(2030, 12, 31),
      status: status,
    );

    test('Alterna entre Activa y Pausada', () {
      final spa = _spa(promotions: [promo('Activa')]);
      expect(spa.togglePromotionStatus('p1'), 'Pausada');
      expect(spa.togglePromotionStatus('p1'), 'Activa');
    });

    test('Una promoción finalizada no se reactiva', () {
      final spa = _spa(promotions: [promo('Finalizada')]);
      expect(spa.togglePromotionStatus('p1'), isNull);
      expect(spa.promotions.single.status, 'Finalizada');
    });
  });

  test(
    'Editar una clienta no cambia las citas de otra con el mismo nombre',
    () {
      ClientModel client(String id, String phone, String email) => ClientModel(
        id: id,
        name: 'Camila Silva',
        email: email,
        phone: phone,
        avatarUrl: '',
        status: 'Activa',
        totalVisits: 1,
        lastVisit: _day,
      );
      final camila1 = client('c1', '111', 'uno@test.local');
      final camila2 = client('c2', '222', 'dos@test.local');
      final spa = _spa(
        clients: [camila1, camila2],
        appointments: [
          _apt(
            'de1',
            client: 'Camila Silva',
            phone: '111',
            email: 'uno@test.local',
          ),
          _apt(
            'de2',
            client: 'Camila Silva',
            phone: '222',
            email: 'dos@test.local',
            time: '12:00',
          ),
        ],
      );

      spa.updateClient(camila1.copyWith(name: 'Camila Silva Rojas'));

      expect(_find(spa, 'de1').clientName, 'Camila Silva Rojas');
      expect(_find(spa, 'de2').clientName, 'Camila Silva');
    },
  );

  test('Editar una clienta sin correo no toca a otra homónima sin correo', () {
    ClientModel client(String id, String phone) => ClientModel(
      id: id,
      name: 'Camila Silva',
      email: '',
      phone: phone,
      avatarUrl: '',
      status: 'Activa',
      totalVisits: 1,
      lastVisit: _day,
    );
    final camila1 = client('c1', '111');
    final camila2 = client('c2', '222');
    final spa = _spa(
      clients: [camila1, camila2],
      appointments: [
        _apt('de1', client: 'Camila Silva', phone: '111', email: ''),
        _apt(
          'de2',
          client: 'Camila Silva',
          phone: '222',
          email: '',
          time: '12:00',
        ),
      ],
    );

    spa.updateClient(camila1.copyWith(name: 'Camila Silva Rojas'));

    expect(_find(spa, 'de1').clientName, 'Camila Silva Rojas');
    expect(_find(spa, 'de2').clientName, 'Camila Silva');
  });

  test('Finalizar una cita atrasada no retrocede la última visita', () {
    final reciente = DateTime(2030, 7, 1);
    final spa = _spa(
      clients: [
        ClientModel(
          id: 'c1',
          name: 'Clienta',
          email: '',
          phone: '111',
          avatarUrl: '',
          status: 'Activa',
          totalVisits: 3,
          lastVisit: reciente,
        ),
      ],
      appointments: [_apt('a1', status: 'En curso', paid: 50000)],
    );
    expect(spa.changeStatus('a1', 'Finalizada'), isNull);
    expect(spa.clients.single.totalVisits, 4);
    expect(spa.clients.single.lastVisit, reciente);
  });

  test('Renombrar un servicio lo renombra en las promociones', () {
    const service = ServiceModel(
      id: 's1',
      name: 'Masaje',
      category: 'Masajes',
      description: '',
      durationMinutes: 60,
      price: 50000,
    );
    final spa = _spa(
      promotions: [
        PromotionModel(
          id: 'p1',
          name: 'Pack',
          description: '',
          type: 'Paquete de servicios',
          serviceNames: const ['Masaje', 'Facial'],
          normalPrice: 90000,
          finalPrice: 80000,
          startDate: DateTime(2030, 1, 1),
          endDate: DateTime(2030, 12, 31),
          status: 'Activa',
        ),
      ],
    )..addService(service);
    spa.updateService(service.copyWith(name: 'Masaje Relajante'));
    expect(spa.promotions.single.serviceNames, ['Masaje Relajante', 'Facial']);
  });

  group('Resolución de solicitudes', () {
    test('Solo se aprueba o rechaza una solicitud pendiente', () {
      final spa = _spa(
        requests: [
          _leave('r1', status: 'Rechazada'),
          _leave('r2', status: 'Aprobada'),
        ],
      );
      spa.approveScheduleRequest('r1');
      spa.rejectScheduleRequest('r2', adminResponse: 'No');
      expect(spa.scheduleRequests.map((r) => r.status), [
        'Rechazada',
        'Aprobada',
      ]);
      expect(spa.adminNotes, isEmpty);
    });

    test('La reasignación no mueve una atención ya iniciada', () {
      final req = _leave('r1', slot: '09:00 - 13:00');
      final spa = _spa(
        appointments: [
          _apt('curso', time: '10:00', status: 'En curso'),
          _apt('conf', time: '11:00', status: 'Confirmada', cabin: 'Cabina 2'),
        ],
        requests: [req],
      );
      spa.approveScheduleRequest('r1', reassignedWorkerName: 'Bea');
      expect(_find(spa, 'curso').workerName, 'Ana');
      expect(_find(spa, 'conf').workerName, 'Bea');
    });

    test('Detecta solicitudes que se cruzan con otra vigente', () {
      final spa = _spa(
        requests: [
          _leave('dia', from: DateTime(2030, 6, 10), slot: 'Jornada completa'),
          _leave(
            'tarde',
            from: DateTime(2030, 6, 12),
            slot: '14:00 - 18:00',
            status: 'Aprobada',
          ),
          _leave('rech', from: DateTime(2030, 6, 14), status: 'Rechazada'),
        ],
      );
      // Una jornada completa se cruza con cualquier franja del mismo día.
      expect(
        spa.hasOverlappingRequest(
          _leave(
            'n1',
            from: DateTime(2030, 6, 9),
            to: DateTime(2030, 6, 10),
            slot: '09:00 - 10:00',
          ),
        ),
        isTrue,
      );
      // Franjas del mismo día: solo si se superponen.
      expect(
        spa.hasOverlappingRequest(
          _leave('n2', from: DateTime(2030, 6, 12), slot: '17:00 - 19:00'),
        ),
        isTrue,
      );
      expect(
        spa.hasOverlappingRequest(
          _leave('n3', from: DateTime(2030, 6, 12), slot: '09:00 - 14:00'),
        ),
        isFalse,
      );
      // Las rechazadas y las de otra especialista no cuentan.
      expect(
        spa.hasOverlappingRequest(_leave('n4', from: DateTime(2030, 6, 14))),
        isFalse,
      );
      expect(
        spa.hasOverlappingRequest(
          _leave('n5', worker: 'Bea', from: DateTime(2030, 6, 10)),
        ),
        isFalse,
      );
    });
  });

  group('Formato', () {
    test('Lee horas con segundos (como las entrega Postgres)', () {
      expect(parseMinutes('09:30:00'), 570);
      expect(parseMinutes('9:05'), 545);
      expect(parseMinutes('24:00'), isNull);
      expect(SpaDataService.parseMinutes('18:45:59'), 1125);
    });

    test('Normaliza tildes y mayúsculas para buscar', () {
      expect(normalize('Martín ÑUÑOA Pérez'), 'martin nunoa perez');
      expect(normalize('Ü'), 'u');
    });

    test('Una especialista "Activa" también cuenta como activa', () {
      expect(_worker('w1', 'X').isActive, isTrue);
      expect(_worker('w1', 'X').copyWith(status: 'Activa').isActive, isTrue);
      expect(_worker('w1', 'X').copyWith(status: 'En pausa').isActive, isFalse);
    });
  });
}

void substituteTests() {
  group('Aprobar permiso con sustituta', () {
    test('si la sustituta está ocupada no se aprueba ni se mueve nada', () {
      final req = _leave('r1', slot: '09:00 - 13:00');
      final spa = _spa(
        appointments: [
          _apt('afectada', time: '10:00'),
          _apt('de-bea', worker: 'Bea', time: '10:30', cabin: 'Cabina 2'),
        ],
        requests: [req],
      );
      final reason = spa.approveScheduleRequest(
        'r1',
        reassignedWorkerName: 'Bea',
      );
      expect(reason, contains('no está libre'));
      expect(_find(spa, 'afectada').workerName, 'Ana');
      expect(spa.scheduleRequests.single.status, 'Pendiente');
    });

    test('una sustituta que no existe no aprueba la solicitud', () {
      final spa = _spa(
        appointments: [_apt('afectada')],
        requests: [_leave('r1')],
      );
      expect(
        spa.approveScheduleRequest('r1', reassignedWorkerName: 'Nadie'),
        contains('No se encontró'),
      );
      expect(spa.scheduleRequests.single.status, 'Pendiente');
    });

    test('una solicitud ya resuelta no se vuelve a aprobar', () {
      final spa = _spa(requests: [_leave('r1', status: 'Rechazada')]);
      expect(spa.approveScheduleRequest('r1'), isNotNull);
    });
  });
}
