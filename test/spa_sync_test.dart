import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/data/spa_repository.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/client_model.dart';
import 'package:luna_spa/models/payment_model.dart';
import 'package:luna_spa/models/promotion_model.dart';
import 'package:luna_spa/models/schedule_request_model.dart';
import 'package:luna_spa/models/service_model.dart';
import 'package:luna_spa/models/staff_payment_model.dart';
import 'package:luna_spa/models/worker_model.dart';
import 'package:luna_spa/services/spa_data_service.dart';

import 'support/demo_data.dart';

/// Repositorio en memoria que anota cada guardado y puede fallar a pedido.
class FakeRepository implements SpaRepository {
  FakeRepository(this.snapshot);

  SpaSnapshot snapshot;
  final calls = <String>[];
  final drafts = <AppointmentDraft>[];
  final payments = <PaymentModel>[];
  int loads = 0;
  Object? failNext;

  Future<void> _record(String call) async {
    calls.add(call);
    final error = failNext;
    if (error != null) {
      failNext = null;
      throw error;
    }
  }

  @override
  Future<SpaSnapshot> loadAll() async {
    loads++;
    return snapshot;
  }

  @override
  Future<void> createStaffAccount({
    required String workerId,
    required String email,
    required String password,
  }) => _record('createAccount $workerId $email');

  @override
  Future<void> resetStaffPassword({
    required String workerId,
    required String password,
  }) => _record('resetPassword $workerId');

  /// Simula el aviso de Realtime de otra computadora.
  void Function(SpaChange change)? notifyChange;
  bool listening = false;

  @override
  void Function() listenForChanges(void Function(SpaChange change) onChange) {
    notifyChange = onChange;
    listening = true;
    return () => listening = false;
  }

  int partialLoads = 0;

  @override
  Future<List<AppointmentModel>> loadAppointments(List<String> ids) async {
    partialLoads++;
    return [
      for (final a in snapshot.appointments)
        if (ids.contains(a.id)) a,
    ];
  }

  @override
  Future<void> saveClient(ClientModel c) => _record('saveClient ${c.name}');

  @override
  Future<void> saveService(ServiceModel s) => _record('saveService ${s.name}');

  @override
  Future<void> saveWorker(
    WorkerModel w, {
    required List<String> serviceIds,
    bool linkChanged = false,
  }) {
    linkChanges.add(linkChanged);
    return _record('saveWorker ${w.name} ${serviceIds.length}');
  }

  /// Valor de linkChanged de cada saveWorker.
  final linkChanges = <bool>[];

  @override
  Future<void> saveAppointment(AppointmentDraft d) {
    drafts.add(d);
    return _record('saveAppointment ${d.status}');
  }

  @override
  Future<void> setAppointmentStatus(
    String id,
    String status, {
    String? reason,
  }) => _record('setStatus $status${reason == null ? '' : ' ($reason)'}');

  @override
  Future<void> startAppointment(String id) => _record('start');

  @override
  Future<void> finishAppointment(String id) => _record('finish');

  @override
  Future<void> registerPayment(PaymentModel p) {
    payments.add(p);
    return _record('payment ${p.amount.round()}');
  }

  @override
  Future<void> createScheduleRequest(ScheduleRequestModel r) =>
      _record('createRequest');

  @override
  Future<void> resolveScheduleRequest({
    required String id,
    required bool approved,
    String? response,
    String? replacementWorkerId,
    List<String> reassignedAppointmentIds = const [],
  }) => _record(
    'resolve ${approved ? 'aprobada' : 'rechazada'} '
    '${replacementWorkerId ?? '-'} ${reassignedAppointmentIds.length}',
  );

  @override
  Future<void> savePromotion(
    PromotionModel p, {
    required List<String> serviceIds,
    List<int>? sessions,
  }) => _record(
    'savePromotion ${p.status} ${serviceIds.length}'
    '${sessions == null ? '' : ' $sessions'}',
  );

  @override
  Future<void> resolveCashPayment(String paymentId, {required bool approve}) =>
      _record('resolveCash ${approve ? 'ok' : 'rechazado'}');

  @override
  Future<void> sellPackage({
    required String id,
    required String clientId,
    required String promotionId,
    required String method,
    String? reference,
  }) => _record('sellPackage $method');

  @override
  Future<void> setAppointmentPackage(
    String appointmentId,
    String? packageId,
  ) => _record('usePackage ${packageId == null ? '-' : 'si'}');

  @override
  Future<void> addStaffPayment(
    StaffPaymentModel p, {
    required String workerId,
  }) => _record('staffPayment $workerId');
}

SpaSnapshot _snapshotOf(SpaDataService s) => SpaSnapshot(
  clients: [...s.clients],
  services: [...s.services],
  workers: [...s.workers],
  appointments: [...s.appointments],
  scheduleRequests: [...s.scheduleRequests],
  promotions: [...s.promotions],
  staffPayments: [...s.staffPayments],
  cabins: const ['Cabina A', 'Cabina B'],
);

Future<(SpaDataService, FakeRepository)> _connected() async {
  final repo = FakeRepository(_snapshotOf(demoSpaData()));
  final spa = SpaDataService(repository: repo);
  await spa.load();
  return (spa, repo);
}

void main() {
  revisionTests();
  revisionTests2();
  partialReloadTests();
  idTests();
  test('sin repositorio todo queda en memoria', () async {
    final spa = demoSpaData();
    expect(spa.isConnected, isFalse);
    spa.addClient(spa.clients.first.copyWith(id: 'x', name: 'Nueva'));
    await spa.pendingWrites;
    expect(spa.clients.first.name, 'Nueva');
  });

  test('load trae los datos y las cabinas de la base', () async {
    final (spa, repo) = await _connected();
    expect(repo.loads, 1);
    expect(spa.clients, isNotEmpty);
    expect(spa.cabinNames, ['Cabina A', 'Cabina B']);
    expect(spa.isLoading, isFalse);
    expect(spa.loadError, isNull);
  });

  test(
    'clienta nueva y su cita se guardan en orden con ids resueltos',
    () async {
      final (spa, repo) = await _connected();
      final service = spa.services.first;
      final worker = spa.workers.firstWhere((w) => w.isActive);
      final client = spa.clients.first.copyWith(
        id: 'nueva-id',
        name: 'Clienta Nueva',
        phone: '600',
        email: '',
      );
      spa.addClient(client);
      spa.addAppointment(
        AppointmentModel(
          id: 'cita-id',
          clientName: 'Clienta Nueva',
          clientPhone: '600',
          clientEmail: '',
          clientAvatar: '',
          serviceName: service.name,
          serviceCategory: service.category,
          durationMinutes: service.durationMinutes,
          totalAmount: service.price,
          workerName: worker.name,
          workerAvatar: '',
          date: DateTime(2030, 1, 10),
          time: '10:00',
          status: 'Pendiente',
          amountPaid: 0,
          cabinNumber: 'Cabina A',
          notes: '',
        ),
      );
      spa.registerPayment(
        appointmentId: 'cita-id',
        amount: service.price,
        paymentMethod: 'Efectivo Caja',
        type: 'Pago Completo',
      );
      await spa.pendingWrites;

      expect(repo.calls, [
        'saveClient Clienta Nueva',
        'saveAppointment Pendiente',
        'payment ${service.price.round()}',
        'setStatus Confirmada',
      ]);
      final d = repo.drafts.single;
      expect(d.clientId, 'nueva-id');
      expect(d.serviceId, service.id);
      expect(d.workerId, worker.id);
      expect(d.cabinName, 'Cabina A');
      expect(repo.payments.single.appointmentId, 'cita-id');
    },
  );

  test('iniciar y finalizar usan las acciones de la especialista', () async {
    final (spa, repo) = await _connected();
    final apt = spa.appointments.firstWhere((a) => a.status == 'Confirmada');
    expect(spa.changeStatus(apt.id, 'En curso'), isNull);
    spa.registerPayment(
      appointmentId: apt.id,
      amount: spa.appointments.firstWhere((a) => a.id == apt.id).balanceDue,
      paymentMethod: 'Tarjeta',
      type: 'Saldo Restante',
    );
    expect(spa.changeStatus(apt.id, 'Finalizada'), isNull);
    await spa.pendingWrites;
    expect(repo.calls.first, 'start');
    expect(repo.calls.last, 'finish');
    expect(repo.calls.where((c) => c.startsWith('saveAppointment')), isEmpty);
  });

  test('cancelar guarda el motivo', () async {
    final (spa, repo) = await _connected();
    final apt = spa.appointments.firstWhere((a) => a.status == 'Pendiente');
    spa.cancelAppointment(apt.id, 'Clienta enferma');
    await spa.pendingWrites;
    expect(repo.calls, ['setStatus Cancelada (Clienta enferma)']);
  });

  test('si la base rechaza un cambio se recarga y se informa', () async {
    final (spa, repo) = await _connected();
    final original = spa.clients.first;
    repo.failNext = StateError('Conflicto: trabajador ya reservado');
    spa.updateClient(original.copyWith(name: 'Nombre que no se guardó'));
    expect(spa.clients.first.name, 'Nombre que no se guardó');
    await spa.pendingWrites;

    expect(repo.loads, 2, reason: 'se recargan los datos reales');
    expect(spa.clients.first.name, original.name);
    expect(spa.syncError, contains('Conflicto: trabajador ya reservado'));
    spa.clearSyncError();
    expect(spa.syncError, isNull);
  });

  test('un fallo no detiene los guardados siguientes', () async {
    final (spa, repo) = await _connected();
    repo.failNext = Exception('sin red');
    spa.toggleServiceStatus(spa.services.first.id);
    spa.toggleServiceStatus(spa.services.last.id);
    await spa.pendingWrites;
    expect(repo.calls, hasLength(2));
  });

  test('aprobar con sustituta envía las citas reasignadas', () async {
    final (spa, repo) = await _connected();
    final req = spa.scheduleRequests.firstWhere(
      (r) => r.status == 'Pendiente' && spa.hasLeaveConflict(r),
    );
    final substitute = spa.workers.firstWhere(
      (w) => w.name != req.workerName && w.isActive,
    );
    final affected = spa.leaveConflicts(req).length;
    spa.approveScheduleRequest(req.id, reassignedWorkerName: substitute.name);
    await spa.pendingWrites;
    expect(repo.calls.single, 'resolve aprobada ${substitute.id} $affected');
  });

  test('rechazar solicitud', () async {
    final (spa, repo) = await _connected();
    final req = spa.scheduleRequests.firstWhere((r) => r.status == 'Pendiente');
    spa.rejectScheduleRequest(req.id, adminResponse: 'No hay cobertura');
    await spa.pendingWrites;
    expect(repo.calls.single, 'resolve rechazada - 0');
  });

  test('cerrar sesión vacía los datos', () async {
    final (spa, _) = await _connected();
    await spa.attachRepository(null);
    expect(spa.isConnected, isFalse);
    expect(spa.clients, isEmpty);
    expect(spa.appointments, isEmpty);
    expect(spa.cabinNames, SpaDataService.cabins);
  });

  test('un aviso de otra computadora recarga los datos (agrupado)', () async {
    final repo = FakeRepository(_snapshotOf(demoSpaData()));
    final spa = SpaDataService();
    await spa.attachRepository(repo);
    expect(repo.listening, isTrue);
    expect(repo.loads, 1);
    expect(spa.lastRefresh, isNotNull);

    // Varios avisos seguidos (cita + servicio + pago) → una sola recarga.
    repo.notifyChange!(const SpaChange('clientes'));
    repo.notifyChange!(const SpaChange('clientes'));
    repo.notifyChange!(const SpaChange('clientes'));
    await Future<void>.delayed(
      SpaDataService.refreshDelay + const Duration(milliseconds: 200),
    );
    expect(repo.loads, 2);

    await spa.attachRepository(null);
    expect(
      repo.listening,
      isFalse,
      reason: 'al cerrar sesión deja de escuchar',
    );
  });

  test('refresh espera los guardados pendientes', () async {
    final (spa, repo) = await _connected();
    spa.toggleServiceStatus(spa.services.first.id);
    await spa.refresh();
    expect(repo.calls, hasLength(1));
    expect(repo.loads, 2);
  });

  test('categorías: las de la base más las de los servicios', () async {
    final base = _snapshotOf(demoSpaData());
    final repo = FakeRepository(
      SpaSnapshot(
        services: base.services,
        categories: const ['Aromaterapia'],
        staffAccounts: const [
          StaffAccount(id: 'p1', name: 'Cuenta Ana'),
          StaffAccount(id: 'p2', name: 'Cuenta Bea'),
        ],
        workers: [base.workers.first.copyWith(profileId: 'p1')],
      ),
    );
    final spa = SpaDataService(repository: repo);
    await spa.load();
    expect(spa.categoryNames, contains('Aromaterapia'));
    for (final s in base.services) {
      expect(spa.categoryNames, contains(s.category));
    }
    expect(spa.staffAccounts.map((a) => a.id), ['p1', 'p2']);
    expect(spa.workerForProfile('p1')?.id, base.workers.first.id);
    expect(spa.workerForProfile('p2'), isNull);
  });

  test('crear cuenta: guarda antes la ficha y luego recarga', () async {
    final (spa, repo) = await _connected();
    final w = spa.workers.first;
    spa.updateWorker(w.copyWith(phone: '600'));
    final error = await spa.createStaffAccount(
      w,
      email: ' ana@spa.mx ',
      password: 'secreta123',
    );
    expect(error, isNull);
    expect(repo.calls, [
      startsWith('saveWorker'),
      'createAccount ${w.id} ana@spa.mx',
    ]);
    expect(repo.loads, 2, reason: 'recarga para traer el vínculo');
  });

  test('crear cuenta: devuelve el motivo si el servidor la rechaza', () async {
    final (spa, repo) = await _connected();
    repo.failNext = StateError('Ese correo ya tiene una cuenta.');
    final error = await spa.createStaffAccount(
      spa.workers.first,
      email: 'ana@spa.mx',
      password: 'secreta123',
    );
    expect(error, 'Ese correo ya tiene una cuenta.');
    expect(spa.syncError, isNull, reason: 'el diálogo muestra el error');
  });

  test('crear cuenta sin base conectada', () async {
    final error = await SpaDataService().createStaffAccount(
      demoSpaData().workers.first,
      email: 'a@b.mx',
      password: 'secreta123',
    );
    expect(error, isNotNull);
  });

  test('sin categorías se ofrecen las de omisión', () {
    expect(SpaDataService().categoryNames, isNotEmpty);
    expect(
      SpaDataService().categoryNames.toSet(),
      SpaDataService.defaultCategories.toSet(),
    );
  });

  test('un error de carga queda en loadError', () async {
    final repo = _FailingLoad();
    final spa = SpaDataService(repository: repo);
    await spa.load();
    expect(spa.loadError, contains('sin servidor'));
    expect(spa.isLoading, isFalse);
  });
}

class _FailingLoad extends FakeRepository {
  _FailingLoad() : super(const SpaSnapshot());

  @override
  Future<SpaSnapshot> loadAll() async => throw StateError('sin servidor');
}

/// Carga que espera a que la prueba la suelte, para simular una descarga
/// lenta mientras la usuaria sigue trabajando.
class _SlowLoad extends FakeRepository {
  _SlowLoad(super.snapshot);

  Completer<void>? gate;

  @override
  Future<SpaSnapshot> loadAll() async {
    final old = snapshot;
    await gate?.future;
    loads++;
    return old;
  }
}

void revisionTests() {
  test(
    'una descarga vieja no borra un cambio hecho mientras llegaba',
    () async {
      final repo = _SlowLoad(_snapshotOf(demoSpaData()));
      final spa = SpaDataService(repository: repo);
      await spa.load();
      repo.gate = Completer<void>();
      final loading = spa.load();
      final client = spa.clients.first.copyWith(id: 'nueva', name: 'Nueva');
      spa.addClient(client);
      repo.gate!.complete();
      await loading;
      expect(spa.clients.any((c) => c.id == 'nueva'), isTrue);
      spa.dispose();
    },
  );

  test('el formulario solo ofrece estados que la base acepta', () {
    expect(SpaDataService.formStatusOptions(null), ['Confirmada', 'Pendiente']);
    expect(SpaDataService.formStatusOptions('Pendiente'), [
      'Confirmada',
      'Pendiente',
    ]);
    expect(SpaDataService.formStatusOptions('Confirmada'), [
      'Confirmada',
      'En curso',
      'Pendiente',
    ]);
    expect(SpaDataService.formStatusOptions('En curso'), [
      'En curso',
      'Finalizada',
    ]);
    expect(SpaDataService.formStatusOptions('Cancelada'), ['Cancelada']);
    expect(SpaDataService.formStatusOptions('Finalizada'), ['Finalizada']);
  });

  test('la especialista se reconoce por su cuenta aunque cambie el nombre', () {
    final spa = demoSpaData();
    final w = spa.workers.first;
    spa.updateWorker(w.copyWith(profileId: 'perfil-1', name: 'Nombre Nuevo'));
    expect(
      spa.workerForUser(id: 'perfil-1', name: w.name)?.name,
      'Nombre Nuevo',
    );
    // Sin cuenta vinculada se busca por nombre.
    final other = spa.workers[1];
    expect(spa.workerForUser(id: 'otro', name: other.name)?.id, other.id);
  });
}

/// Repositorio cuyos guardados esperan a que la prueba los suelte.
class _SlowSave extends FakeRepository {
  _SlowSave(super.snapshot);

  Completer<void>? gate;

  @override
  Future<void> saveClient(ClientModel c) async {
    await gate?.future;
    return super.saveClient(c);
  }
}

void revisionTests2() {
  test(
    'una descarga que empieza con un guardado en curso no se aplica',
    () async {
      final repo = _SlowSave(_snapshotOf(demoSpaData()));
      final spa = SpaDataService(repository: repo);
      await spa.load();
      repo.gate = Completer<void>();
      spa.addClient(spa.clients.first.copyWith(id: 'nueva', name: 'Nueva'));
      await spa.load(); // el guardado sigue en curso
      expect(spa.clients.any((c) => c.id == 'nueva'), isTrue);
      repo.gate!.complete();
      await spa.pendingWrites;
      spa.dispose();
    },
  );

  test('un fallo no borra los cambios que siguen en la cola', () async {
    final (spa, repo) = await _connected();
    repo.failNext = StateError('Conflicto');
    spa.updateClient(spa.clients.first.copyWith(name: 'Rechazado'));
    spa.addClient(spa.clients.first.copyWith(id: 'nueva', name: 'Nueva'));
    await spa.pendingWrites;
    expect(spa.clients.any((c) => c.id == 'nueva'), isTrue);
    expect(spa.syncError, contains('Conflicto'));
    spa.dispose();
  });

  test('por nombre no se toma la ficha vinculada a otra cuenta', () {
    final spa = demoSpaData();
    final w = spa.workers.first;
    spa.updateWorker(w.copyWith(profileId: 'cuenta-x'));
    expect(spa.workerForUser(id: 'cuenta-y', name: w.name), isNull);
    expect(spa.workerForUser(id: 'cuenta-x', name: 'otro')?.id, w.id);
  });
}

void partialReloadTests() {
  test('un aviso de una cita recarga solo esa cita', () async {
    final base = demoSpaData();
    final repo = FakeRepository(_snapshotOf(base));
    final spa = SpaDataService();
    await spa.attachRepository(repo);
    final target = spa.appointments.first;
    // Otra computadora cambió las notas de esa cita.
    repo.snapshot = SpaSnapshot(
      clients: repo.snapshot.clients,
      services: repo.snapshot.services,
      workers: repo.snapshot.workers,
      appointments: [
        for (final a in repo.snapshot.appointments)
          a.id == target.id ? a.copyWith(notes: 'Cambiada en otra PC') : a,
      ],
      cabins: repo.snapshot.cabins,
    );
    repo.notifyChange!(SpaChange('citas', appointmentId: target.id));
    repo.notifyChange!(SpaChange('pagos', appointmentId: target.id));
    await Future<void>.delayed(
      SpaDataService.refreshDelay + const Duration(milliseconds: 200),
    );
    expect(repo.loads, 1, reason: 'no se recargó todo');
    expect(repo.partialLoads, 1);
    expect(
      spa.appointments.firstWhere((a) => a.id == target.id).notes,
      'Cambiada en otra PC',
    );
    expect(spa.appointments.length, base.appointments.length);
    await spa.attachRepository(null);
  });

  test('una cita que ya no vuelve se quita de la pantalla', () async {
    final repo = FakeRepository(_snapshotOf(demoSpaData()));
    final spa = SpaDataService();
    await spa.attachRepository(repo);
    final gone = spa.appointments.first;
    repo.snapshot = SpaSnapshot(
      clients: repo.snapshot.clients,
      services: repo.snapshot.services,
      workers: repo.snapshot.workers,
      appointments: [
        for (final a in repo.snapshot.appointments)
          if (a.id != gone.id) a,
      ],
      cabins: repo.snapshot.cabins,
    );
    repo.notifyChange!(SpaChange('citas', appointmentId: gone.id));
    await Future<void>.delayed(
      SpaDataService.refreshDelay + const Duration(milliseconds: 200),
    );
    expect(spa.appointments.any((a) => a.id == gone.id), isFalse);
    await spa.attachRepository(null);
  });
}

void idTests() {
  test('dos especialistas con el mismo nombre: la cita se guarda con la correcta', () async {
    final base = demoSpaData();
    final first = base.workers.first;
    final twin = first.copyWith(id: 'gemela', email: 'gemela@test.local');
    final repo = FakeRepository(
      SpaSnapshot(
        clients: [...base.clients],
        services: [...base.services],
        workers: [...base.workers, twin],
        appointments: [...base.appointments],
        cabins: const ['Cabina A', 'Cabina B'],
      ),
    );
    final spa = SpaDataService(repository: repo);
    await spa.load();
    final apt = spa.appointments.first.copyWith(
      id: 'cita-gemela',
      workerName: twin.name,
      workerId: twin.id,
      status: 'Confirmada',
    );
    spa.addAppointment(apt);
    await spa.pendingWrites;
    expect(repo.drafts.last.workerId, 'gemela');
  });

  test('editar la ficha sin tocar la cuenta no la reescribe', () async {
    final (spa, repo) = await _connected();
    final w = spa.workers.first;
    spa.updateWorker(w.copyWith(phone: '5550000'));
    spa.updateWorker(w.copyWith(profileId: 'cuenta-nueva'));
    await spa.pendingWrites;
    expect(repo.linkChanges, [false, true]);
  });
}
