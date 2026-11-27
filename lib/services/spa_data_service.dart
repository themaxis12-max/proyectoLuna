import '../core/utils/spa_clock.dart';
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../core/utils/format.dart';
import '../core/utils/format.dart' as fmt;
import '../core/utils/ids.dart';
import '../data/spa_repository.dart';
import '../models/appointment_model.dart';
import '../models/client_model.dart';
import '../models/service_model.dart';
import '../models/worker_model.dart';
import '../models/schedule_request_model.dart';
import '../models/payment_model.dart';
import '../models/staff_payment_model.dart';
import '../models/promotion_model.dart';

class SpaDataService extends ChangeNotifier {
  // Estado en memoria reactivo
  List<AppointmentModel> _appointments = [];
  List<ClientModel> _clients = [];
  List<ServiceModel> _services = [];
  List<WorkerModel> _workers = [];
  List<ScheduleRequestModel> _scheduleRequests = [];

  List<StaffPaymentModel> _staffPayments = [];

  /// Sin [repository] los datos viven solo en memoria (pruebas). Con él,
  /// [load] trae la operación de Supabase y cada
  /// cambio se guarda allí.
  SpaDataService({SpaRepository? repository}) : _repo = repository;

  // --- CONEXIÓN CON LA BASE DE DATOS ---
  //
  // Cada acción se aplica de inmediato en pantalla y se guarda en segundo
  // plano, en orden (una clienta nueva se guarda antes que su cita). Si la
  // base rechaza un cambio (otro equipo ocupó el horario, saldo, permisos),
  // se recargan los datos reales y el motivo queda en [syncError].

  SpaRepository? _repo;
  bool _loading = false;
  String? _loadError;
  String? _syncError;
  Future<void> _pending = Future.value();

  /// Indica si los cambios se guardan en Supabase.
  bool get isConnected => _repo != null;

  /// Primera carga o recarga en curso.
  bool get isLoading => _loading;

  /// Motivo por el que no se pudieron cargar los datos (null si cargaron).
  String? get loadError => _loadError;

  /// Último cambio que la base rechazó; la pantalla lo muestra y lo limpia
  /// con [clearSyncError].
  String? get syncError => _syncError;

  void clearSyncError() {
    if (_syncError == null) return;
    _syncError = null;
    notifyListeners();
  }

  /// Termina cuando se guardaron todos los cambios pendientes.
  Future<void> get pendingWrites => _pending;

  String? _sessionUserId;

  /// Enlaza los datos con la cuenta [userId] (null: sin sesión). Solo
  /// cambia algo si la cuenta es otra. Se
  /// difiere un instante porque se llama mientras se construye la pantalla.
  void bindSession(String? userId, SpaRepository Function() repository) {
    if (userId == _sessionUserId) return;
    _sessionUserId = userId;
    Future.microtask(
      () => attachRepository(userId == null ? null : repository()),
    );
  }

  /// Cambia de sesión: con repositorio carga los datos de esa cuenta; sin él
  /// (cierre de sesión) vacía todo.
  Future<void> attachRepository(SpaRepository? repository) async {
    _stopListening();
    _repo = repository;
    _syncError = null;
    _loadError = null;
    if (repository == null) {
      _categories = [];
      _staffAccounts = [];
      loadData(
        clients: const [],
        services: const [],
        workers: const [],
        appointments: const [],
        scheduleRequests: const [],
        staffPayments: const [],
        promotions: const [],
      );
      _adminNotes.clear();
      _cabins = [...cabins];
      return;
    }
    _stopRealtime = repository.listenForChanges(_scheduleRefresh);
    await load();
  }

  // --- ACTUALIZACIÓN ENTRE COMPUTADORAS ---

  void Function()? _stopRealtime;
  Timer? _refreshTimer;
  DateTime? _lastRefresh;

  /// Momento de la última carga completa (null si nunca cargó).
  DateTime? get lastRefresh => _lastRefresh;

  /// Espera agrupar los avisos: guardar una cita genera varios cambios
  /// seguidos (cita, servicio, historial) y basta una sola recarga.
  static const refreshDelay = Duration(milliseconds: 800);

  void _scheduleRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer(refreshDelay, refresh);
  }

  /// Recarga los datos después de terminar los guardados pendientes, para
  /// no pisar en pantalla un cambio propio que aún no llega a la base.
  Future<void> refresh() async {
    await _pending;
    await load();
  }

  void _stopListening() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _stopRealtime?.call();
    _stopRealtime = null;
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }

  // --- CATÁLOGOS DE APOYO ---

  List<String> _categories = [];
  List<StaffAccount> _staffAccounts = [];

  /// Categorías por omisión cuando no hay base conectada o aún no tiene.
  static const defaultCategories = [
    'Masajes',
    'Tratamientos faciales',
    'Uñas',
    'Extras',
  ];

  /// Categorías de servicio: las de la base, más las que usan los servicios
  /// cargados (y las de omisión si no hay ninguna).
  List<String> get categoryNames {
    final names = <String>{
      ..._categories,
      for (final s in _services)
        if (s.category.trim().isNotEmpty) s.category,
    };
    if (names.isEmpty) names.addAll(defaultCategories);
    return names.toList()..sort((a, b) => normalize(a).compareTo(normalize(b)));
  }

  /// Cuentas de especialista que se pueden vincular a una ficha.
  List<StaffAccount> get staffAccounts => UnmodifiableListView(_staffAccounts);

  /// Crea la cuenta de acceso de [worker] con [email] y una contraseña
  /// inicial, y la vincula a su ficha. Devuelve null si se creó, o el
  /// motivo por el que no. Solo con la base conectada.
  Future<String?> createStaffAccount(
    WorkerModel worker, {
    required String email,
    required String password,
  }) async {
    final repo = _repo;
    if (repo == null) return 'no hay conexión con la base de datos.';
    try {
      // La ficha debe existir en la base antes de vincularle la cuenta.
      await _pending;
      await repo.createStaffAccount(
        workerId: worker.id,
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      return describeError(e);
    }
    await refresh();
    return null;
  }

  /// Asigna una contraseña nueva a la cuenta de [worker]. Devuelve null si
  /// se cambió, o el motivo por el que no.
  Future<String?> resetStaffPassword(
    WorkerModel worker, {
    required String password,
  }) async {
    final repo = _repo;
    if (repo == null) return 'no hay conexión con la base de datos.';
    try {
      await repo.resetStaffPassword(workerId: worker.id, password: password);
      return null;
    } catch (e) {
      return describeError(e);
    }
  }

  /// Ficha de especialista vinculada a la cuenta [profileId] (si hay).
  WorkerModel? workerForProfile(String profileId) =>
      _workers.where((w) => w.profileId == profileId).firstOrNull;

  /// Ficha de la especialista con sesión: primero por su cuenta (sigue
  /// sirviendo si la administración le cambia el nombre) y, sin cuenta
  /// vinculada, por nombre.
  /// La búsqueda por nombre ignora las fichas vinculadas a otra cuenta.
  WorkerModel? workerForUser({required String? id, required String? name}) =>
      (id == null ? null : workerForProfile(id)) ??
      _workers.where((w) => w.profileId == null && w.name == name).firstOrNull;

  /// Cambios locales hechos desde que arrancó la app.
  int _localEdits = 0;

  /// Guardados encolados que aún no terminan.
  int _unsaved = 0;

  /// Trae de nuevo todos los datos visibles para la cuenta con sesión.
  Future<void> load() async {
    final repo = _repo;
    if (repo == null) return;
    _loading = true;
    notifyListeners();
    final editsAtStart = _localEdits;
    final savingAtStart = _unsaved > 0;
    try {
      final s = await repo.loadAll();
      if (!identical(repo, _repo)) return; // la sesión cambió mientras tanto
      // Un cambio que aún se estaba guardando, o que se hizo durante la
      // descarga, puede no venir en esta foto: aplicarla lo borraría de la
      // pantalla. Se vuelve a cargar cuando terminen los guardados.
      if (savingAtStart || _unsaved > 0 || _localEdits != editsAtStart) {
        _scheduleRefresh();
        return;
      }
      _clients = [...s.clients];
      _services = [...s.services];
      _workers = [...s.workers];
      _appointments = [...s.appointments];
      _scheduleRequests = [...s.scheduleRequests];
      _promotions = [...s.promotions];
      _staffPayments = [...s.staffPayments];
      if (s.cabins.isNotEmpty) _cabins = [...s.cabins];
      _categories = [...s.categories];
      _staffAccounts = [...s.staffAccounts];
      _lastRefresh = SpaClock.now();
      _loadError = null;
    } catch (e) {
      _loadError = describeError(e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Encola un guardado. Si falla, se recargan los datos reales para
  /// descartar en pantalla lo que la base no aceptó.
  Future<void> _persist(Future<void> Function(SpaRepository repo) op) {
    final repo = _repo;
    if (repo == null) return Future.value();
    _localEdits++;
    _unsaved++;
    return _pending = _pending.then((_) async {
      var failed = false;
      try {
        if (!identical(repo, _repo)) return;
        await op(repo);
      } catch (e) {
        _syncError = 'No se guardó el cambio: ${describeError(e)}';
        failed = true;
      } finally {
        _unsaved--;
      }
      // Si quedan guardados en cola, load lo pospone hasta que terminen
      // para no borrar de la pantalla esos cambios.
      if (failed) await load();
    });
  }

  /// Mensaje legible de un error de la base o de la conexión.
  static String describeError(Object e) {
    if (e is PostgrestException) {
      if (e.message.contains('citas_cabina_sin_traslape')) {
        return 'la cabina ya está ocupada en ese horario.';
      }
      if (e.code == '42501') return 'tu cuenta no tiene permiso para hacerlo.';
      return e.message;
    }
    if (e is StateError) return e.message;
    final text = e.toString();
    if (text.contains('SocketException') || text.contains('ClientException')) {
      return 'no hay conexión con el servidor.';
    }
    return text;
  }

  // Resolución de nombres → ids: la app enlaza por nombre y la base por id.

  String _clientIdOf(AppointmentModel a) {
    if (a.clientId != null) return a.clientId!;
    final byName = _clients.where((c) => c.name == a.clientName).toList();
    final match =
        byName
            .where(
              (c) =>
                  (c.phone.isNotEmpty && c.phone == a.clientPhone) ||
                  (c.email.isNotEmpty && c.email == a.clientEmail),
            )
            .firstOrNull ??
        byName.firstOrNull;
    if (match == null) {
      throw StateError('no se encontró la clienta ${a.clientName}.');
    }
    return match.id;
  }

  String _workerIdOf(String name) =>
      _workers.where((w) => w.name == name).firstOrNull?.id ??
      (throw StateError('no se encontró a la especialista $name.'));

  String _serviceIdOf(String name) =>
      _services.where((s) => s.name == name).firstOrNull?.id ??
      (throw StateError('no se encontró el servicio $name.'));

  List<String> _serviceIdsOf(Iterable<String> names) => [
    for (final n in names)
      if (_services.where((s) => s.name == n).firstOrNull case final s?) s.id,
  ];

  AppointmentDraft _draftOf(AppointmentModel a) => AppointmentDraft(
    id: a.id,
    clientId: _clientIdOf(a),
    serviceId: _serviceIdOf(a.serviceName),
    workerId: _workerIdOf(a.workerName),
    cabinName: a.cabinNumber,
    day: a.date,
    time: a.time,
    durationMinutes: a.durationMinutes,
    price: a.totalAmount,
    status: a.status,
    notes: a.notes,
  );

  /// Reemplaza los datos en memoria por los que llegan de la base de datos.
  /// Solo se reemplazan las listas que se pasen.
  void loadData({
    List<ClientModel>? clients,
    List<ServiceModel>? services,
    List<WorkerModel>? workers,
    List<AppointmentModel>? appointments,
    List<ScheduleRequestModel>? scheduleRequests,
    List<StaffPaymentModel>? staffPayments,
    List<PromotionModel>? promotions,
  }) {
    if (clients != null) _clients = [...clients];
    if (services != null) _services = [...services];
    if (workers != null) _workers = [...workers];
    if (appointments != null) _appointments = [...appointments];
    if (scheduleRequests != null) _scheduleRequests = [...scheduleRequests];
    if (staffPayments != null) _staffPayments = [...staffPayments];
    if (promotions != null) _promotions = [...promotions];
    notifyListeners();
  }

  // --- PROMOCIONES Y PAQUETES ---

  List<PromotionModel> _promotions = [];

  // Las listas se exponen como vistas de solo lectura (sin copiar): quien
  // necesite ordenarlas debe hacer su propia copia.
  List<PromotionModel> get promotions => UnmodifiableListView(_promotions);

  void savePromotion(PromotionModel promo) {
    final index = _promotions.indexWhere((p) => p.id == promo.id);
    if (index == -1) {
      _promotions.insert(0, promo);
    } else {
      _promotions[index] = promo;
    }
    notifyListeners();
    _savePromotion(promo);
  }

  void _savePromotion(PromotionModel promo) => _persist(
    (r) =>
        r.savePromotion(promo, serviceIds: _serviceIdsOf(promo.serviceNames)),
  );

  /// Altera el estado de la promoción y devuelve el nuevo estado. Una
  /// promoción finalizada no se reactiva desde aquí (devuelve null): hay que
  /// editar sus fechas.
  String? togglePromotionStatus(String id) {
    final index = _promotions.indexWhere((p) => p.id == id);
    if (index == -1 || _promotions[index].status == 'Finalizada') return null;
    final next = _promotions[index].status == 'Activa' ? 'Pausada' : 'Activa';
    _promotions[index] = _promotions[index].copyWith(status: next);
    notifyListeners();
    _savePromotion(_promotions[index]);
    return next;
  }

  void duplicatePromotion(String id) {
    final index = _promotions.indexWhere((p) => p.id == id);
    if (index == -1) return;
    final copy = _promotions[index].copyWith(
      id: newId(),
      name: '${_promotions[index].name} (copia)',
      status: 'Pausada',
    );
    _promotions.insert(index + 1, copy);
    notifyListeners();
    _savePromotion(copy);
  }

  /// Pagos a personal, del más reciente al más antiguo.
  List<StaffPaymentModel> get staffPayments =>
      UnmodifiableListView(_staffPayments);

  void addStaffPayment({
    required String workerName,
    required String concept,
    required String method,
    required double amount,
  }) {
    final payment = StaffPaymentModel(
      id: newId(),
      workerName: workerName,
      concept: concept,
      method: method,
      amount: amount,
      date: SpaClock.now(),
    );
    _staffPayments.insert(0, payment);
    notifyListeners();
    _persist(
      (r) => r.addStaffPayment(payment, workerId: _workerIdOf(workerName)),
    );
  }

  // Getters
  List<AppointmentModel> get appointments =>
      UnmodifiableListView(_appointments);
  List<ClientModel> get clients => UnmodifiableListView(_clients);
  List<ServiceModel> get services => UnmodifiableListView(_services);
  List<WorkerModel> get workers => UnmodifiableListView(_workers);
  List<ScheduleRequestModel> get scheduleRequests =>
      UnmodifiableListView(_scheduleRequests);

  /// Solicitudes de horario aún sin revisar (sin copiar la lista).
  int get pendingRequestCount =>
      _scheduleRequests.where((r) => r.status == 'Pendiente').length;

  // --- MÉTODOS DE NEGOCIO PARA CITAS ---

  void addAppointment(AppointmentModel newAppointment) {
    _appointments.insert(0, newAppointment);
    notifyListeners();
    _persist((r) => r.saveAppointment(_draftOf(newAppointment)));
  }

  /// Guarda la cita completa tal como quedó (formulario de edición).
  void updateAppointment(AppointmentModel updated) {
    if (_replaceAppointment(updated)) {
      _persist((r) => r.saveAppointment(_draftOf(updated)));
    }
  }

  /// Reemplaza la cita en memoria (sin guardar). Devuelve si existía.
  bool _replaceAppointment(AppointmentModel updated) {
    final index = _appointments.indexWhere((a) => a.id == updated.id);
    if (index == -1) return false;
    final wasFinished = _appointments[index].status == 'Finalizada';
    _appointments[index] = updated;
    // Al finalizar la atención se registra la visita en la ficha de la
    // clienta (por id si la cita lo tiene; si no, por nombre).
    if (!wasFinished && updated.status == 'Finalizada') {
      final c = updated.clientId != null
          ? _clients.indexWhere((c) => c.id == updated.clientId)
          : _clients.indexWhere((c) => c.name == updated.clientName);
      if (c != -1) {
        // Se conserva la visita más reciente (finalizar una cita atrasada
        // no debe retroceder la última visita).
        final last = _clients[c].lastVisit;
        _clients[c] = _clients[c].copyWith(
          totalVisits: _clients[c].totalVisits + 1,
          lastVisit: updated.date.isAfter(last) ? updated.date : last,
        );
      }
    }
    notifyListeners();
    return true;
  }

  void rescheduleAppointment(
    String id,
    DateTime newDate,
    String newTime, {
    String? workerName,
    String? cabin,
  }) {
    final index = _appointments.indexWhere((a) => a.id == id);
    // Una cita iniciada o cerrada ya no se mueve.
    if (index != -1 &&
        !const {
          'En curso',
          'Finalizada',
          'Cancelada',
        }.contains(_appointments[index].status)) {
      final worker = workerName == null
          ? null
          : _workers.where((w) => w.name == workerName).firstOrNull;
      // Se conserva el estado: reagendar no confirma una cita sin anticipo.
      _appointments[index] = _appointments[index].copyWith(
        date: DateTime(newDate.year, newDate.month, newDate.day),
        time: newTime,
        workerName: worker?.name,
        workerAvatar: worker?.avatarUrl,
        cabinNumber: cabin,
      );
      notifyListeners();
      final moved = _appointments[index];
      _persist((r) => r.saveAppointment(_draftOf(moved)));
    }
  }

  void cancelAppointment(String id, String reason) {
    final index = _appointments.indexWhere((a) => a.id == id);
    // Una cita finalizada o ya cancelada no se vuelve a cancelar.
    if (index != -1 &&
        _appointments[index].status != 'Finalizada' &&
        _appointments[index].status != 'Cancelada') {
      _appointments[index] = _appointments[index].copyWith(
        status: 'Cancelada',
        cancellationReason: reason,
      );
      notifyListeners();
      _persist((r) => r.setAppointmentStatus(id, 'Cancelada', reason: reason));
    }
  }

  /// Inicia la atención: pasa a "En curso" y registra la hora real.
  /// Devuelve la hora registrada, o null si la cita no puede iniciarse.
  String? startAppointment(String id) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index == -1 || _appointments[index].status != 'Confirmada') {
      return null;
    }
    final time = nowHm();
    _appointments[index] = _appointments[index].copyWith(
      status: 'En curso',
      startedAt: time,
    );
    notifyListeners();
    _persist((r) => r.startAppointment(id));
    return time;
  }

  /// Finaliza la atención. Regla del diseño aprobado: no se puede finalizar
  /// con saldo pendiente. Devuelve la hora de término, o null si no procede.
  String? finishAppointment(String id) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index == -1) return null;
    final apt = _appointments[index];
    if (apt.status != 'En curso' || apt.balanceDue > 0) return null;
    final time = nowHm();
    _replaceAppointment(apt.copyWith(status: 'Finalizada', finishedAt: time));
    _persist((r) => r.finishAppointment(id));
    return time;
  }

  /// Cambios de estado permitidos desde cada estado. Cancelar no está aquí:
  /// se hace con [cancelAppointment] para registrar el motivo.
  static const _transitions = {
    'Pendiente': {'Confirmada'},
    'Confirmada': {'Pendiente', 'En curso'},
    'En curso': {'Finalizada'},
  };

  /// Estados que el formulario ofrece para una cita en [current] (null si es
  /// nueva), con las mismas reglas que valida la base: una cita nueva nace
  /// Pendiente o Confirmada y una cerrada ya no cambia de estado. Cancelar
  /// no se ofrece: se hace con Cancelar cita, que registra el motivo.
  static List<String> formStatusOptions(String? current) {
    final allowed = switch (current) {
      null => {'Confirmada', 'Pendiente'},
      'Finalizada' || 'Cancelada' => {current},
      _ => {current, ...?_transitions[current]},
    };
    return [
      for (final s in const [
        'Confirmada',
        'En curso',
        'Pendiente',
        'Finalizada',
        'Cancelada',
      ])
        if (allowed.contains(s)) s,
    ];
  }

  /// Indica si el rechazo de [changeStatus] se debe al saldo pendiente al
  /// finalizar (la pantalla ofrece entonces registrar el pago).
  static bool isBalanceRejection(String? reason) =>
      reason != null && reason.startsWith(_balanceReasonPrefix);

  static const _balanceReasonPrefix =
      'No se puede finalizar una cita con saldo pendiente';

  /// Cambia el estado de una cita según el diseño aprobado: Pendiente →
  /// Confirmada; Confirmada → Pendiente o En curso; En curso → Finalizada.
  /// El anticipo del 30 % es solo sugerido (no condiciona la confirmación),
  /// pero no se finaliza con saldo pendiente. Iniciar y finalizar registran
  /// la hora real. Devuelve null si el cambio se aplicó, o el motivo del
  /// rechazo.
  String? changeStatus(String id, String newStatus) {
    final apt = _appointments.where((a) => a.id == id).firstOrNull;
    if (apt == null) return 'La cita ya no existe.';
    if (apt.status == 'Finalizada' || apt.status == 'Cancelada') {
      return 'Esta cita ya está cerrada.';
    }
    if (newStatus == 'Cancelada') {
      return 'Usa Cancelar cita para registrar el motivo.';
    }
    if (!(_transitions[apt.status]?.contains(newStatus) ?? false)) {
      return 'No se puede pasar una cita de ${apt.status} a $newStatus.';
    }
    if (newStatus == 'Finalizada' && apt.balanceDue > 0) {
      return '$_balanceReasonPrefix '
          '(${money.format(apt.balanceDue)}). Liquida el total primero.';
    }
    switch (newStatus) {
      case 'En curso':
        if (startAppointment(id) == null) {
          return 'Solo se puede iniciar una cita confirmada.';
        }
      case 'Finalizada':
        if (finishAppointment(id) == null) {
          return 'Solo se puede finalizar una cita en curso.';
        }
      default:
        _replaceAppointment(apt.copyWith(status: newStatus));
        _persist((r) => r.setAppointmentStatus(id, newStatus));
    }
    return null;
  }

  /// Registra un pago. Si con él la cita queda pagada por completo y estaba
  /// Pendiente, pasa a Confirmada (salvo con [promote] en false, que usa el
  /// formulario para respetar el estado elegido por la administradora).
  /// Devuelve null si se registró, o el motivo del rechazo: monto en cero o
  /// negativo, mayor al saldo, o cita cerrada.
  String? registerPayment({
    required String appointmentId,
    required double amount,
    required String paymentMethod,
    required String type,
    String? notes,
    bool promote = true,
  }) {
    final index = _appointments.indexWhere((a) => a.id == appointmentId);
    if (index == -1) return 'La cita ya no existe.';
    {
      final current = _appointments[index];
      amount = AppointmentModel.roundCents(amount);
      if (amount <= 0) return 'El monto debe ser mayor a \$0.';
      if (current.status == 'Finalizada' || current.status == 'Cancelada') {
        return 'No se puede cobrar una cita cerrada.';
      }
      if (amount > current.balanceDue) {
        return 'El monto supera el saldo pendiente de '
            '${money.format(current.balanceDue)}.';
      }
      final newAmountPaid = AppointmentModel.roundCents(
        current.amountPaid + amount,
      ).clamp(0.0, current.totalAmount).toDouble();
      final newPayment = PaymentModel(
        id: newId(),
        appointmentId: appointmentId,
        amount: amount,
        paymentMethod: paymentMethod,
        type: type,
        date: SpaClock.now(),
        receiptNumber: 'REC-${SpaClock.now().millisecondsSinceEpoch % 100000}',
        notes: notes,
      );

      final updatedPayments = List<PaymentModel>.from(current.payments)
        ..add(newPayment);

      String newStatus = current.status;
      if (promote &&
          newStatus == 'Pendiente' &&
          newAmountPaid >= current.totalAmount) {
        newStatus = 'Confirmada';
      }

      _appointments[index] = current.copyWith(
        amountPaid: newAmountPaid,
        status: newStatus,
        payments: updatedPayments,
      );
      notifyListeners();
      _persist((r) => r.registerPayment(newPayment));
      if (newStatus != current.status) {
        _persist((r) => r.setAppointmentStatus(appointmentId, newStatus));
      }
    }
    return null;
  }

  // --- MÉTODOS DE NEGOCIO PARA CLIENTAS ---

  void addClient(ClientModel client) {
    _clients.insert(0, client);
    notifyListeners();
    _persist((r) => r.saveClient(client));
  }

  void updateClient(ClientModel client) {
    final index = _clients.indexWhere((c) => c.id == client.id);
    if (index != -1) {
      final old = _clients[index];
      _clients[index] = client;
      // Las citas guardan una copia de los datos de la clienta: se actualizan
      // para que su historial no se pierda al cambiarle el nombre.
      for (var i = 0; i < _appointments.length; i++) {
        final a = _appointments[i];
        // Además del nombre se exige teléfono o correo iguales (y no vacíos)
        // para no tocar las citas de otra clienta con el mismo nombre.
        final samePhone = old.phone.isNotEmpty && a.clientPhone == old.phone;
        final sameEmail = old.email.isNotEmpty && a.clientEmail == old.email;
        final sameClient = a.clientId != null
            ? a.clientId == old.id
            : a.clientName == old.name && (samePhone || sameEmail);
        if (sameClient) {
          _appointments[i] = a.copyWith(
            clientName: client.name,
            clientPhone: client.phone,
            clientEmail: client.email,
          );
        }
      }
      notifyListeners();
      _persist((r) => r.saveClient(client));
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA SERVICIOS ---

  void addService(ServiceModel service) {
    _services.add(service);
    notifyListeners();
    _persist((r) => r.saveService(service));
  }

  void updateService(ServiceModel service) {
    final index = _services.indexWhere((s) => s.id == service.id);
    if (index != -1) {
      final oldName = _services[index].name;
      _services[index] = service;
      // Las promociones guardan los servicios por nombre: se renombran
      // también para que el paquete no pierda el servicio.
      if (oldName != service.name) {
        // Las citas también lo enlazan por nombre al guardarse.
        for (var i = 0; i < _appointments.length; i++) {
          if (_appointments[i].serviceName == oldName) {
            _appointments[i] = _appointments[i].copyWith(
              serviceName: service.name,
            );
          }
        }
        for (var i = 0; i < _promotions.length; i++) {
          final names = _promotions[i].serviceNames;
          if (names.contains(oldName)) {
            _promotions[i] = _promotions[i].copyWith(
              serviceNames: [
                for (final n in names) n == oldName ? service.name : n,
              ],
            );
          }
        }
      }
      notifyListeners();
      _persist((r) => r.saveService(service));
    }
  }

  void toggleServiceStatus(String id) {
    final index = _services.indexWhere((s) => s.id == id);
    if (index != -1) {
      final toggled = _services[index].copyWith(
        isActive: !_services[index].isActive,
      );
      _services[index] = toggled;
      notifyListeners();
      _persist((r) => r.saveService(toggled));
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA TRABAJADORES ---

  void addWorker(WorkerModel worker) {
    _workers.add(worker);
    notifyListeners();
    _saveWorker(worker);
  }

  void _saveWorker(WorkerModel worker) => _persist(
    (r) => r.saveWorker(worker, serviceIds: _serviceIdsOf(worker.specialties)),
  );

  void updateWorker(WorkerModel worker) {
    final index = _workers.indexWhere((w) => w.id == worker.id);
    if (index != -1) {
      final oldName = _workers[index].name;
      _workers[index] = worker;
      // Citas y solicitudes se enlazan por nombre: se renombran también para
      // que la especialista no pierda su agenda.
      if (oldName != worker.name) {
        for (var i = 0; i < _appointments.length; i++) {
          if (_appointments[i].workerName == oldName) {
            _appointments[i] = _appointments[i].copyWith(
              workerName: worker.name,
            );
          }
        }
        for (var i = 0; i < _scheduleRequests.length; i++) {
          if (_scheduleRequests[i].workerName == oldName) {
            _scheduleRequests[i] = _scheduleRequests[i].copyWith(
              workerName: worker.name,
            );
          }
        }
      }
      notifyListeners();
      _saveWorker(worker);
    }
  }

  // --- DISPONIBILIDAD ---

  /// Envoltorio de compatibilidad de [fmt.parseMinutes].
  static int? parseMinutes(String hhmm) => fmt.parseMinutes(hhmm);

  /// Envoltorio de compatibilidad de [fmt.parseTimeRange].
  static (int, int)? parseTimeRange(String slot) => fmt.parseTimeRange(slot);

  /// Primera cita activa que se superpone con el horario indicado, ya sea de
  /// la misma especialista o en la misma cabina. Null si está libre.
  AppointmentModel? findScheduleConflict({
    required DateTime date,
    required String time,
    required int durationMinutes,
    required String workerName,
    String? cabin,
    String? ignoreId,
  }) {
    final start = parseMinutes(time);
    if (start == null) return null;
    final end = start + durationMinutes;
    for (final a in _appointments) {
      if (a.id == ignoreId || a.status == 'Cancelada') continue;
      if (!DateUtils.isSameDay(a.date, date)) continue;
      if (a.workerName != workerName &&
          (cabin == null || a.cabinNumber != cabin)) {
        continue;
      }
      final aStart = parseMinutes(a.time);
      if (aStart == null) continue;
      final aEnd = aStart + a.durationMinutes;
      if (start < aEnd && aStart < end) return a;
    }
    return null;
  }

  /// Cabinas del spa por omisión, en el orden en que se asignan (sin
  /// conexión). Con la base conectada se usan las de la tabla `cabinas`.
  static const cabins = ['Cabina 1', 'Cabina 2', 'Cabina 3 - Suite'];

  List<String> _cabins = [...cabins];

  /// Cabinas disponibles para asignar.
  List<String> get cabinNames => UnmodifiableListView(_cabins);

  /// Primera cabina libre en el bloque indicado (se prueba antes
  /// [preferredCabin], si se indica). Null si están todas ocupadas.
  String? freeCabin({
    required DateTime date,
    required String time,
    required int durationMinutes,
    String? ignoreId,
    String? preferredCabin,
  }) => [?preferredCabin, ..._cabins]
      .where(
        (c) =>
            findScheduleConflict(
              date: date,
              time: time,
              durationMinutes: durationMinutes,
              workerName: '',
              cabin: c,
              ignoreId: ignoreId,
            ) ==
            null,
      )
      .firstOrNull;

  /// Revisa un bloque completo antes de agendar o reagendar: horario válido
  /// ([scheduleProblem]), sin choque con otra cita de la especialista y con
  /// una cabina libre. Devuelve el motivo del rechazo en `error`, o la
  /// cabina asignada en `cabin`.
  ({String? error, String? cabin}) checkSlot({
    required DateTime date,
    required String time,
    required int durationMinutes,
    required String workerName,
    String? ignoreId,
    String? preferredCabin,
  }) {
    final problem = scheduleProblem(
      date: date,
      time: time,
      durationMinutes: durationMinutes,
      workerName: workerName,
    );
    if (problem != null) return (error: problem, cabin: null);
    final clash = findScheduleConflict(
      date: date,
      time: time,
      durationMinutes: durationMinutes,
      workerName: workerName,
      ignoreId: ignoreId,
    );
    if (clash != null) {
      return (
        error:
            '$workerName ya tiene una cita a las ${clash.time} '
            '(${clash.clientName}). Elige otro horario.',
        cabin: null,
      );
    }
    final cabin = freeCabin(
      date: date,
      time: time,
      durationMinutes: durationMinutes,
      ignoreId: ignoreId,
      preferredCabin: preferredCabin,
    );
    if (cabin == null) {
      return (
        error: 'No hay cabinas disponibles en ese horario. Elige otro.',
        cabin: null,
      );
    }
    return (error: null, cabin: cabin);
  }

  /// Permiso aprobado de la especialista que se cruza con el horario indicado.
  /// Si la franja del permiso no se entiende, se considera el día completo.
  ScheduleRequestModel? findApprovedLeave({
    required DateTime date,
    required String time,
    required int durationMinutes,
    required String workerName,
  }) {
    final start = parseMinutes(time);
    if (start == null) return null;
    final end = start + durationMinutes;
    for (final r in _scheduleRequests) {
      if (r.status != 'Aprobada' || r.workerName != workerName) continue;
      if (!r.coversDay(date)) continue;
      final range = parseTimeRange(r.timeSlot);
      if (range == null) return r;
      if (start < range.$2 && range.$1 < end) return r;
    }
    return null;
  }

  /// Motivo por el que no se puede agendar en ese horario (fecha u hora ya
  /// pasada, fuera de la jornada de la especialista o dentro de un permiso
  /// aprobado). Null si el horario es válido. No revisa choques con otras
  /// citas: para eso está [findScheduleConflict].
  String? scheduleProblem({
    required DateTime date,
    required String time,
    required int durationMinutes,
    required String workerName,
  }) {
    final start = parseMinutes(time);
    if (start == null) return 'La hora indicada no es válida.';
    final end = start + durationMinutes;

    final now = SpaClock.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day.isBefore(today)) {
      return 'No se puede agendar en una fecha pasada.';
    }
    if (day == today && start < now.hour * 60 + now.minute) {
      return 'Esa hora ya pasó. Elige un horario posterior.';
    }

    final worker = _workers.where((w) => w.name == workerName).firstOrNull;
    final hours = worker == null ? null : parseTimeRange(worker.workingHours);
    if (hours != null && (start < hours.$1 || end > hours.$2)) {
      return 'El servicio queda fuera de la jornada de $workerName '
          '(${worker!.workingHours}).';
    }

    final leave = findApprovedLeave(
      date: date,
      time: time,
      durationMinutes: durationMinutes,
      workerName: workerName,
    );
    if (leave != null) {
      return '$workerName tiene un permiso aprobado ese día '
          '(${leave.timeSlot}).';
    }
    return null;
  }

  /// Citas aún no atendidas que quedan dentro del permiso solicitado. Se
  /// calcula al momento de consultar, no solo cuando se creó la solicitud.
  /// Ordenadas por día y hora.
  List<AppointmentModel> leaveConflicts(ScheduleRequestModel req) =>
      _leaveConflictsOf(req).toList()..sort((a, b) {
        final byDay = DateUtils.dateOnly(
          a.date,
        ).compareTo(DateUtils.dateOnly(b.date));
        return byDay != 0 ? byDay : a.time.compareTo(b.time);
      });

  /// Indica si el permiso solicitado deja alguna cita sin atender (se
  /// detiene en la primera que encuentra).
  bool hasLeaveConflict(ScheduleRequestModel req) =>
      _leaveConflictsOf(req).isNotEmpty;

  /// Una sola pasada por la agenda: citas vigentes de la especialista dentro
  /// del rango de días del permiso que se cruzan con su franja (si la franja
  /// no se entiende, se considera el día completo).
  Iterable<AppointmentModel> _leaveConflictsOf(ScheduleRequestModel req) {
    final range = parseTimeRange(req.timeSlot);
    return _appointments.where((a) {
      if (a.workerName != req.workerName ||
          a.status == 'Cancelada' ||
          a.status == 'Finalizada') {
        return false;
      }
      if (!req.coversDay(a.date)) return false;
      if (range == null) return true;
      final aStart = parseMinutes(a.time);
      if (aStart == null) return true;
      return aStart < range.$2 && range.$1 < aStart + a.durationMinutes;
    });
  }

  // --- MÉTODOS DE NEGOCIO PARA SOLICITUDES DE HORARIO ---

  /// Indica si la especialista ya tiene otra solicitud Pendiente o Aprobada
  /// que se cruza con [req]: los días deben coincidir y, además, las franjas
  /// (una jornada completa, o una franja que no se entiende, se cruza con
  /// cualquier otra).
  bool hasOverlappingRequest(ScheduleRequestModel req) {
    final range = parseTimeRange(req.timeSlot);
    return _scheduleRequests.any((r) {
      if (r.id == req.id || r.workerName != req.workerName) return false;
      if (r.status != 'Pendiente' && r.status != 'Aprobada') return false;
      final daysOverlap =
          !DateUtils.dateOnly(r.requestDate).isAfter(req.lastDay) &&
          !DateUtils.dateOnly(req.requestDate).isAfter(r.lastDay);
      if (!daysOverlap) return false;
      final other = parseTimeRange(r.timeSlot);
      if (range == null || other == null) return true;
      return range.$1 < other.$2 && other.$1 < range.$2;
    });
  }

  void createScheduleRequest(ScheduleRequestModel request) {
    _scheduleRequests.insert(0, request);
    notifyListeners();
    _persist((r) => r.createScheduleRequest(request));
  }

  final List<String> _adminNotes = [];

  /// Observaciones administrativas registradas en la sesión (la última al
  /// final).
  List<String> get adminNotes => UnmodifiableListView(_adminNotes);

  void addAdminNote(String note) {
    _adminNotes.add(note);
    notifyListeners();
  }

  void approveScheduleRequest(
    String requestId, {
    String? reassignedWorkerName,
    String? adminResponse,
  }) {
    final index = _scheduleRequests.indexWhere((r) => r.id == requestId);
    // Solo se resuelven solicitudes aún pendientes.
    if (index != -1 && _scheduleRequests[index].status == 'Pendiente') {
      final req = _scheduleRequests[index];
      final reassigned = <String>[];
      WorkerModel? reassignedWorker;

      // Con terapeuta sustituta se reasignan todas las citas que caen dentro
      // del permiso (no solo la detectada al crear la solicitud).
      // Se usa solo el cálculo actual: la cita detectada al crear la solicitud
      // pudo reagendarse o reasignarse después y ya no estar afectada.
      if (reassignedWorkerName != null) {
        final ids = leaveConflicts(req).map((a) => a.id).toSet();
        reassignedWorker = _workers
            .where((w) => w.name == reassignedWorkerName)
            .firstOrNull;
        if (reassignedWorker != null) {
          for (var i = 0; i < _appointments.length; i++) {
            final a = _appointments[i];
            // Una atención ya iniciada no cambia de especialista.
            if (!ids.contains(a.id) ||
                a.status == 'Cancelada' ||
                a.status == 'Finalizada' ||
                a.status == 'En curso') {
              continue;
            }
            _appointments[i] = a.copyWith(
              workerName: reassignedWorker.name,
              workerAvatar: reassignedWorker.avatarUrl,
              notes:
                  '${a.notes} [Reasignada por permiso de ${req.workerName}: ${req.reasonCategory}]',
            );
            reassigned.add(a.id);
          }
        }
      }

      _scheduleRequests[index] = req.copyWith(
        status: 'Aprobada',
        reassignedWorkerName: reassignedWorkerName,
        adminResponse: adminResponse,
      );
      _adminNotes.add(
        reassignedWorkerName != null
            ? '${req.workerName} reasignada a $reassignedWorkerName'
            : '${req.workerName}: aprobación directa sin conflicto de agenda',
      );
      notifyListeners();
      final replacementId = reassignedWorker?.id;
      _persist(
        (r) => r.resolveScheduleRequest(
          id: requestId,
          approved: true,
          response: adminResponse,
          replacementWorkerId: replacementId,
          reassignedAppointmentIds: reassigned,
        ),
      );
    }
  }

  void rejectScheduleRequest(String requestId, {String? adminResponse}) {
    final index = _scheduleRequests.indexWhere((r) => r.id == requestId);
    if (index != -1 && _scheduleRequests[index].status == 'Pendiente') {
      _scheduleRequests[index] = _scheduleRequests[index].copyWith(
        status: 'Rechazada',
        adminResponse: adminResponse,
      );
      _adminNotes.add(
        '${_scheduleRequests[index].workerName}: solicitud rechazada',
      );
      notifyListeners();
      _persist(
        (r) => r.resolveScheduleRequest(
          id: requestId,
          approved: false,
          response: adminResponse,
        ),
      );
    }
  }
}
