import '../core/utils/spa_clock.dart';
import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../core/utils/format.dart';
import '../core/utils/format.dart' as fmt;
import '../core/utils/ids.dart';
import '../data/db_mappers.dart' show paymentMethodToDb;
import '../data/spa_repository.dart';
import '../models/appointment_model.dart';
import '../models/appointment_status.dart';
import '../models/client_model.dart';
import '../models/client_package_model.dart';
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
    _lastRefresh = null; // la nueva sesión aún no carga
    _syncError = null;
    _loadError = null;
    if (repository == null) {
      _categories = [];
      _staffAccounts = [];
      _packages = [];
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
    _stopRealtime = repository.listenForChanges(_onRemoteChange);
    await load();
  }

  /// Citas por recargar según los avisos recibidos, y si llegó alguno que
  /// obliga a recargar todo.
  final Set<String> _changedAppointments = {};
  bool _needsFullReload = false;

  void _onRemoteChange(SpaChange change) {
    final id = change.appointmentId;
    if (id == null) {
      _needsFullReload = true;
    } else {
      _changedAppointments.add(id);
    }
    _refreshTimer?.cancel();
    _refreshTimer = Timer(refreshDelay, _refreshChanged);
  }

  /// Aplica los avisos agrupados: con cambios solo en citas, trae esas
  /// citas y nada más; si no, recarga todo.
  Future<void> _refreshChanged() async {
    final full = _needsFullReload;
    final ids = [..._changedAppointments];
    _needsFullReload = false;
    _changedAppointments.clear();
    await _pending;
    final repo = _repo;
    if (repo == null) return;
    if (full || ids.isEmpty) {
      await load();
      return;
    }
    final editsAtStart = _localEdits;
    final savingAtStart = _unsaved > 0;
    try {
      final fresh = await repo.loadAppointments(ids);
      if (!identical(repo, _repo)) return;
      // Misma regla que load: no pisar un cambio propio aún sin guardar.
      if (savingAtStart || _unsaved > 0 || _localEdits != editsAtStart) {
        _changedAppointments.addAll(ids);
        _refreshTimer?.cancel();
        _refreshTimer = Timer(refreshDelay, _refreshChanged);
        return;
      }
      final byId = {for (final a in fresh) a.id: a};
      _appointments = [
        for (final a in _appointments)
          if (!ids.contains(a.id)) a else ?byId.remove(a.id),
        ...byId.values, // citas nuevas
      ];
      _recountVisits();
      _recountPackages();
      _lastRefresh = SpaClock.now();
      notifyListeners();
    } catch (_) {
      // Si falla la carga parcial se intenta la completa.
      await load();
    }
  }

  /// Visitas y última visita de cada clienta, contadas como en la carga
  /// completa: sus citas finalizadas.
  void _recountVisits() {
    final visits = <String, int>{};
    final last = <String, DateTime>{};
    for (final a in _appointments) {
      final id = a.clientId;
      if (id == null || a.status != AppointmentStatus.finished) continue;
      visits[id] = (visits[id] ?? 0) + 1;
      final l = last[id];
      if (l == null || a.date.isAfter(l)) last[id] = a.date;
    }
    _clients = [
      for (final c in _clients)
        c.copyWith(
          totalVisits: visits[c.id] ?? 0,
          lastVisit: last[c.id] ?? c.lastVisit,
        ),
    ];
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

  /// Programa una recarga completa (comparte el temporizador con los avisos,
  /// así ninguno de los dos se pierde).
  void _scheduleRefresh() {
    _needsFullReload = true;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(refreshDelay, _refreshChanged);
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
  List<ClientPackageModel> _packages = [];

  /// La sesión abierta es de la administración. Con una especialista, el
  /// efectivo que cobra queda por validar (la base aplica la misma regla).
  bool adminSession = true;

  // --- COBROS POR VALIDAR Y REEMBOLSOS ---

  /// Cobros en efectivo de especialistas que la administración aún no
  /// confirma, con su cita (del más antiguo al más reciente).
  List<({AppointmentModel appointment, PaymentModel payment})>
  get paymentsToValidate => [
    for (final a in _appointments)
      for (final p in a.payments)
        if (p.pendingValidation) (appointment: a, payment: p),
  ]..sort((x, y) => x.payment.date.compareTo(y.payment.date));

  /// Confirma ([approve]) o rechaza un cobro por validar. Al rechazarlo deja
  /// de contar y la cita vuelve a tener ese saldo. Devuelve null si se
  /// aplicó, o el motivo.
  String? resolveCashPayment(String paymentId, {required bool approve}) {
    final index = _appointments.indexWhere(
      (a) => a.payments.any((p) => p.id == paymentId && p.pendingValidation),
    );
    if (index == -1) return 'Ese cobro ya no está por validar.';
    final apt = _appointments[index];
    final payment = apt.payments.firstWhere((p) => p.id == paymentId);
    _appointments[index] = apt.copyWith(
      payments: [
        for (final p in apt.payments)
          if (p.id != paymentId)
            p
          else if (approve)
            p.copyWith(pendingValidation: false),
      ],
      amountPaid: approve
          ? apt.amountPaid
          : AppointmentModel.roundCents(
              apt.amountPaid - payment.signedAmount,
            ).clamp(0.0, apt.totalAmount).toDouble(),
    );
    notifyListeners();
    _persist((r) => r.resolveCashPayment(paymentId, approve: approve));
    return null;
  }

  /// Devuelve dinero a la clienta (solo administración). Resta de lo
  /// pagado; no puede superar lo cobrado. Se permite también en citas
  /// cerradas o canceladas. Devuelve null si se registró, o el motivo.
  String? registerRefund({
    required String appointmentId,
    required double amount,
    required String paymentMethod,
    String? notes,
  }) {
    final index = _appointments.indexWhere((a) => a.id == appointmentId);
    if (index == -1) return 'La cita ya no existe.';
    final apt = _appointments[index];
    amount = AppointmentModel.roundCents(amount);
    if (amount <= 0) return 'El monto debe ser mayor a \$0.';
    if (amount > apt.amountPaid) {
      return 'El reembolso no puede superar lo cobrado '
          '(${money.format(apt.amountPaid)}).';
    }
    final refund = PaymentModel(
      id: newId(),
      appointmentId: appointmentId,
      amount: amount,
      paymentMethod: paymentMethod,
      type: 'Reembolso',
      date: SpaClock.now(),
      receiptNumber: 'REM-${SpaClock.now().millisecondsSinceEpoch % 100000}',
      notes: notes,
    );
    _appointments[index] = apt.copyWith(
      payments: [...apt.payments, refund],
      amountPaid: AppointmentModel.roundCents(apt.amountPaid - amount),
    );
    notifyListeners();
    _persist((r) => r.registerPayment(refund));
    return null;
  }

  /// Citas por atender (pendientes o confirmadas, de hoy en adelante) de la
  /// especialista [workerName], de la más próxima a la más lejana.
  List<AppointmentModel> upcomingFor(String workerName) {
    final today = SpaClock.today();
    return _appointments
        .where(
          (a) =>
              a.workerName == workerName &&
              !a.date.isBefore(today) &&
              (a.status == AppointmentStatus.pending ||
                  a.status == AppointmentStatus.confirmed),
        )
        .toList()
      ..sort((a, b) {
        final d = a.date.compareTo(b.date);
        return d != 0 ? d : a.time.compareTo(b.time);
      });
  }

  // --- PAQUETES DE SERVICIOS ---

  /// Paquetes vendidos a clientes (del más reciente al más antiguo).
  List<ClientPackageModel> get packages => UnmodifiableListView(_packages);

  /// Paquetes del cliente [clientId].
  List<ClientPackageModel> packagesOf(String clientId) =>
      _packages.where((p) => p.clientId == clientId).toList();

  /// Paquetes del cliente con sesiones disponibles de [serviceName].
  List<ClientPackageModel> usablePackagesFor(
    String clientId,
    String serviceName,
  ) => _packages
      .where(
        (p) =>
            p.clientId == clientId &&
            p.active &&
            p.remainingFor(serviceName) > 0,
      )
      .toList();

  /// Promociones (no paquetes) que se pueden aplicar a una cita de
  /// [serviceName] el día [date].
  List<PromotionModel> applicablePromotionsFor(
    String serviceName,
    DateTime date,
  ) => _promotions.where((p) => p.appliesTo(serviceName, date)).toList();

  /// Vende la promoción tipo paquete [promotion] al cliente [client]. El
  /// pago es por el total al venderlo. Devuelve null si se vendió, o el
  /// motivo.
  String? sellPackage({
    required ClientModel client,
    required PromotionModel promotion,
    required String paymentMethod,
    String? reference,
  }) {
    if (!promotion.isPackage) return 'La promoción no es un paquete.';
    if (promotion.status != 'Activa') return 'El paquete no está activo.';
    final items = [
      for (final name in promotion.serviceNames)
        if (_services.where((s) => s.name == name).firstOrNull case final s?)
          PackageItem(
            serviceId: s.id,
            serviceName: s.name,
            sessions: promotion.sessionsFor(name),
          ),
    ];
    if (items.isEmpty) return 'El paquete no tiene servicios.';
    final sold = ClientPackageModel(
      id: newId(),
      clientId: client.id,
      promotionId: promotion.id,
      name: promotion.name,
      price: promotion.finalPrice,
      paymentMethod: paymentMethod,
      soldAt: SpaClock.now(),
      items: items,
    );
    _packages.insert(0, sold);
    notifyListeners();
    _persist(
      (r) => r.sellPackage(
        id: sold.id,
        clientId: client.id,
        promotionId: promotion.id,
        method: paymentMethod,
        reference: reference,
      ),
    );
    return null;
  }

  /// La cita [appointmentId] usa una sesión del paquete [packageId] (null:
  /// deja de usarla y la sesión vuelve al paquete).
  void setAppointmentPackage(String appointmentId, String? packageId) {
    final index = _appointments.indexWhere((a) => a.id == appointmentId);
    if (index == -1) return;
    final apt = _appointments[index];
    if (apt.packageId == packageId) return;
    _appointments[index] = packageId == null
        ? apt.copyWith(clearPackage: true)
        : apt.copyWith(packageId: packageId);
    _recountPackages();
    notifyListeners();
    _persist((r) => r.setAppointmentPackage(appointmentId, packageId));
  }

  /// Recalcula las sesiones usadas de cada paquete con las citas en
  /// memoria (las canceladas devuelven su sesión).
  void _recountPackages() {
    _packages = [
      for (final p in _packages)
        p.copyWith(
          items: [
            for (final i in p.items)
              i.withUsed(
                _appointments
                    .where(
                      (a) =>
                          a.packageId == p.id &&
                          a.status != AppointmentStatus.cancelled &&
                          (a.serviceId == i.serviceId ||
                              a.serviceName == i.serviceName),
                    )
                    .length,
              ),
          ],
        ),
    ];
  }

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
      _packages = [...s.packages];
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
      if (e.message.contains('trabajadores_nombre_unico')) {
        return 'ya existe una especialista con ese nombre.';
      }
      if (e.message.contains('servicios_nombre_unico')) {
        return 'ya existe un servicio con ese nombre.';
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
      throw StateError('no se encontró al cliente ${a.clientName}.');
    }
    return match.id;
  }

  /// Id de la especialista [name]. Con [id] se prefiere esa ficha si sigue
  /// llamándose así (distingue a dos con el mismo nombre).
  String _workerIdOf(String name, {String? id}) =>
      _workers.where((w) => w.id == id && w.name == name).firstOrNull?.id ??
      _workers.where((w) => w.name == name).firstOrNull?.id ??
      (throw StateError('no se encontró a la especialista $name.'));

  String _serviceIdOf(String name, {String? id}) =>
      _services.where((s) => s.id == id && s.name == name).firstOrNull?.id ??
      _services.where((s) => s.name == name).firstOrNull?.id ??
      (throw StateError('no se encontró el servicio $name.'));

  /// Encola el guardado de [a]. Los nombres se traducen a ids ahora y no al
  /// llegar su turno en la cola: así un renombre posterior no lo rompe.
  void _persistAppointment(AppointmentModel a) {
    if (_repo == null) return; // sin base: todo queda en memoria
    final AppointmentDraft draft;
    try {
      draft = _draftOf(a);
    } on StateError catch (e) {
      _syncError = 'No se guardó el cambio: ${e.message}';
      notifyListeners();
      return;
    }
    _persist((r) => r.saveAppointment(draft));
  }

  List<String> _serviceIdsOf(Iterable<String> names) => [
    for (final n in names)
      if (_services.where((s) => s.name == n).firstOrNull case final s?) s.id,
  ];

  AppointmentDraft _draftOf(AppointmentModel a) => AppointmentDraft(
    id: a.id,
    clientId: _clientIdOf(a),
    serviceId: _serviceIdOf(a.serviceName, id: a.serviceId),
    workerId: _workerIdOf(a.workerName, id: a.workerId),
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

  void _savePromotion(PromotionModel promo) {
    // Ids y sesiones en el mismo orden (se omiten servicios que ya no existen).
    final serviceIds = <String>[];
    final sessions = <int>[];
    for (final name in promo.serviceNames) {
      final s = _services.where((s) => s.name == name).firstOrNull;
      if (s == null) continue;
      serviceIds.add(s.id);
      sessions.add(promo.sessionsFor(name));
    }
    _persist(
      (r) => r.savePromotion(
        promo,
        serviceIds: serviceIds,
        sessions: promo.isPackage ? sessions : null,
      ),
    );
  }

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
    _persistAppointment(newAppointment);
  }

  /// Guarda la cita completa tal como quedó (formulario de edición).
  void updateAppointment(AppointmentModel updated) {
    if (_replaceAppointment(updated)) {
      _persistAppointment(updated);
    }
  }

  /// Reemplaza la cita en memoria (sin guardar). Devuelve si existía.
  bool _replaceAppointment(AppointmentModel updated) {
    final index = _appointments.indexWhere((a) => a.id == updated.id);
    if (index == -1) return false;
    final previous = _appointments[index];
    final wasFinished = previous.status == AppointmentStatus.finished;
    // Asignarle otra especialista resuelve la marca "por reasignar" (la
    // base hace lo mismo en guardar_cita).
    if (previous.needsReassignment &&
        previous.workerName != updated.workerName) {
      updated = updated.copyWith(needsReassignment: false);
    }
    _appointments[index] = updated;
    // Al finalizar la atención se registra la visita en la ficha de la
    // clienta (por id si la cita lo tiene; si no, por nombre).
    if (!wasFinished && updated.status == AppointmentStatus.finished) {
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
          AppointmentStatus.inProgress,
          AppointmentStatus.finished,
          AppointmentStatus.cancelled,
        }.contains(_appointments[index].status)) {
      final worker = workerName == null
          ? null
          : _workers.where((w) => w.name == workerName).firstOrNull;
      final previous = _appointments[index];
      // Se conserva el estado: reagendar no confirma una cita sin anticipo.
      _appointments[index] = previous.copyWith(
        needsReassignment:
            previous.needsReassignment &&
            (worker == null || worker.name == previous.workerName),
        date: DateTime(newDate.year, newDate.month, newDate.day),
        time: newTime,
        workerName: worker?.name,
        workerAvatar: worker?.avatarUrl,
        workerId: worker?.id,
        cabinNumber: cabin,
      );
      notifyListeners();
      final moved = _appointments[index];
      _persistAppointment(moved);
    }
  }

  void cancelAppointment(String id, String reason) {
    final index = _appointments.indexWhere((a) => a.id == id);
    // Una cita finalizada o ya cancelada no se vuelve a cancelar.
    if (index != -1 &&
        _appointments[index].status != AppointmentStatus.finished &&
        _appointments[index].status != AppointmentStatus.cancelled) {
      _appointments[index] = _appointments[index].copyWith(
        status: AppointmentStatus.cancelled,
        cancellationReason: reason,
      );
      notifyListeners();
      _persist(
        (r) => r.setAppointmentStatus(
          id,
          AppointmentStatus.cancelled,
          reason: reason,
        ),
      );
    }
  }

  /// Inicia la atención: pasa a "En curso" y registra la hora real.
  /// Devuelve la hora registrada, o null si la cita no puede iniciarse.
  String? startAppointment(String id) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index == -1 ||
        _appointments[index].status != AppointmentStatus.confirmed) {
      return null;
    }
    final time = nowHm();
    _appointments[index] = _appointments[index].copyWith(
      status: AppointmentStatus.inProgress,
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
    if (apt.status != AppointmentStatus.inProgress || apt.balanceDue > 0) {
      return null;
    }
    final time = nowHm();
    _replaceAppointment(
      apt.copyWith(status: AppointmentStatus.finished, finishedAt: time),
    );
    _persist((r) => r.finishAppointment(id));
    return time;
  }

  /// Cambios de estado permitidos desde cada estado. Cancelar no está aquí:
  /// se hace con [cancelAppointment] para registrar el motivo.
  static const _transitions = {
    AppointmentStatus.pending: {AppointmentStatus.confirmed},
    AppointmentStatus.confirmed: {
      AppointmentStatus.pending,
      AppointmentStatus.inProgress,
    },
    AppointmentStatus.inProgress: {AppointmentStatus.finished},
  };

  /// Estados que el formulario ofrece para una cita en [current] (null si es
  /// nueva), con las mismas reglas que valida la base: una cita nueva nace
  /// Pendiente o Confirmada y una cerrada ya no cambia de estado. Cancelar
  /// no se ofrece: se hace con Cancelar cita, que registra el motivo.
  static List<String> formStatusOptions(String? current) {
    final allowed = switch (current) {
      null => {AppointmentStatus.confirmed, AppointmentStatus.pending},
      AppointmentStatus.finished || AppointmentStatus.cancelled => {current},
      _ => {current, ...?_transitions[current]},
    };
    return [
      for (final s in const [
        AppointmentStatus.confirmed,
        AppointmentStatus.inProgress,
        AppointmentStatus.pending,
        AppointmentStatus.finished,
        AppointmentStatus.cancelled,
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
    if (apt.status == AppointmentStatus.finished ||
        apt.status == AppointmentStatus.cancelled) {
      return 'Esta cita ya está cerrada.';
    }
    if (newStatus == AppointmentStatus.cancelled) {
      return 'Usa Cancelar cita para registrar el motivo.';
    }
    if (!(_transitions[apt.status]?.contains(newStatus) ?? false)) {
      return 'No se puede pasar una cita de ${apt.status} a $newStatus.';
    }
    if (newStatus == AppointmentStatus.finished && apt.balanceDue > 0) {
      return '$_balanceReasonPrefix '
          '(${money.format(apt.balanceDue)}). Liquida el total primero.';
    }
    switch (newStatus) {
      case AppointmentStatus.inProgress:
        if (startAppointment(id) == null) {
          return 'Solo se puede iniciar una cita confirmada.';
        }
      case AppointmentStatus.finished:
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
      if (current.status == AppointmentStatus.finished ||
          current.status == AppointmentStatus.cancelled) {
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
        // El efectivo que cobra una especialista lo confirma la
        // administración (misma regla que registrar_pago en la base).
        pendingValidation:
            !adminSession && paymentMethodToDb(paymentMethod) == 'efectivo',
      );

      final updatedPayments = List<PaymentModel>.from(current.payments)
        ..add(newPayment);

      String newStatus = current.status;
      if (promote &&
          newStatus == AppointmentStatus.pending &&
          newAmountPaid >= current.totalAmount) {
        newStatus = AppointmentStatus.confirmed;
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
    _saveWorker(worker, linkChanged: worker.profileId != null);
  }

  void _saveWorker(WorkerModel worker, {required bool linkChanged}) {
    // Ids resueltos al encolar (un renombre posterior no los cambia).
    final serviceIds = _serviceIdsOf(worker.specialties);
    _persist(
      (r) => r.saveWorker(
        worker,
        serviceIds: serviceIds,
        linkChanged: linkChanged,
      ),
    );
  }

  void updateWorker(WorkerModel worker) {
    final index = _workers.indexWhere((w) => w.id == worker.id);
    if (index != -1) {
      final old = _workers[index];
      final oldName = old.name;
      _workers[index] = worker;
      // Citas, solicitudes y pagos al personal se muestran por nombre: se
      // renombran también para que la especialista no pierda su agenda. Con
      // id se cuida no renombrar a otra especialista del mismo nombre.
      if (oldName != worker.name) {
        for (var i = 0; i < _appointments.length; i++) {
          final a = _appointments[i];
          if (a.workerName == oldName &&
              (a.workerId == null || a.workerId == worker.id)) {
            _appointments[i] = a.copyWith(
              workerName: worker.name,
              workerId: worker.id,
            );
          }
        }
        for (var i = 0; i < _scheduleRequests.length; i++) {
          final r = _scheduleRequests[i];
          if (r.workerId == worker.id ||
              (r.workerId.isEmpty && r.workerName == oldName)) {
            _scheduleRequests[i] = r.copyWith(workerName: worker.name);
          }
          if (r.reassignedWorkerName == oldName) {
            _scheduleRequests[i] = _scheduleRequests[i].copyWith(
              reassignedWorkerName: worker.name,
            );
          }
        }
        for (var i = 0; i < _staffPayments.length; i++) {
          if (_staffPayments[i].workerName == oldName) {
            _staffPayments[i] = _staffPayments[i].copyWith(
              workerName: worker.name,
            );
          }
        }
      }
      notifyListeners();
      _saveWorker(worker, linkChanged: old.profileId != worker.profileId);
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
      if (a.id == ignoreId || a.status == AppointmentStatus.cancelled) continue;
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
          a.status == AppointmentStatus.cancelled ||
          a.status == AppointmentStatus.finished) {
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

  /// Aprueba la solicitud y, con [reassignedWorkerName], pasa a esa
  /// sustituta las citas que caen en el permiso. Devuelve null si se aprobó,
  /// o el motivo: ya resuelta, sustituta inexistente u ocupada en alguna de
  /// esas citas (entonces no se mueve nada).
  String? approveScheduleRequest(
    String requestId, {
    String? reassignedWorkerName,
    String? adminResponse,
  }) {
    final index = _scheduleRequests.indexWhere((r) => r.id == requestId);
    // Solo se resuelven solicitudes aún pendientes.
    if (index == -1 || _scheduleRequests[index].status != 'Pendiente') {
      return 'Esta solicitud ya no está pendiente.';
    }
    if (reassignedWorkerName != null) {
      final substitute = _workers
          .where((w) => w.name == reassignedWorkerName)
          .firstOrNull;
      if (substitute == null) {
        return 'No se encontró a la sustituta $reassignedWorkerName.';
      }
      for (final c in leaveConflicts(_scheduleRequests[index])) {
        if (c.status != AppointmentStatus.pending &&
            c.status != AppointmentStatus.confirmed) {
          continue;
        }
        final busy =
            findScheduleConflict(
                  date: c.date,
                  time: c.time,
                  durationMinutes: c.durationMinutes,
                  workerName: substitute.name,
                  ignoreId: c.id,
                ) !=
                null ||
            findApprovedLeave(
                  date: c.date,
                  time: c.time,
                  durationMinutes: c.durationMinutes,
                  workerName: substitute.name,
                ) !=
                null;
        if (busy) {
          return '${substitute.name} no está libre el '
              '${c.date.day}/${c.date.month} a las ${c.time}.';
        }
      }
    }
    {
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
                a.status == AppointmentStatus.cancelled ||
                a.status == AppointmentStatus.finished ||
                a.status == AppointmentStatus.inProgress) {
              continue;
            }
            _appointments[i] = a.copyWith(
              workerName: reassignedWorker.name,
              workerAvatar: reassignedWorker.avatarUrl,
              workerId: reassignedWorker.id,
              notes:
                  '${a.notes} [Reasignada por permiso de ${req.workerName}: ${req.reasonCategory}]',
            );
            reassigned.add(a.id);
          }
        }
      } else {
        // Sin sustituta: las citas afectadas quedan "por reasignar" para
        // asignarles otra especialista después.
        final ids = leaveConflicts(req).map((a) => a.id).toSet();
        for (var i = 0; i < _appointments.length; i++) {
          final a = _appointments[i];
          if (!ids.contains(a.id) ||
              (a.status != AppointmentStatus.pending &&
                  a.status != AppointmentStatus.confirmed)) {
            continue;
          }
          _appointments[i] = a.copyWith(
            needsReassignment: true,
            notes: '${a.notes} [Por reasignar: permiso de ${req.workerName}]'
                .trim(),
          );
          reassigned.add(a.id);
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
            : reassigned.isNotEmpty
            ? '${req.workerName}: ${reassigned.length} cita(s) por reasignar'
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
    return null;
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
