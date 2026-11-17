import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateUtils;
import '../core/utils/format.dart';
import '../core/utils/format.dart' as fmt;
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

  /// Arranca vacío: los datos reales se cargan con [loadData] cuando la
  /// base de datos esté conectada.
  SpaDataService();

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
    return next;
  }

  void duplicatePromotion(String id) {
    final index = _promotions.indexWhere((p) => p.id == id);
    if (index == -1) return;
    _promotions.insert(
      index + 1,
      _promotions[index].copyWith(
        id: 'promo-${DateTime.now().millisecondsSinceEpoch}',
        name: '${_promotions[index].name} (copia)',
        status: 'Pausada',
      ),
    );
    notifyListeners();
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
    _staffPayments.insert(
      0,
      StaffPaymentModel(
        id: 'sp-${DateTime.now().millisecondsSinceEpoch}',
        workerName: workerName,
        concept: concept,
        method: method,
        amount: amount,
        date: DateTime.now(),
      ),
    );
    notifyListeners();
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
  }

  void updateAppointment(AppointmentModel updated) {
    final index = _appointments.indexWhere((a) => a.id == updated.id);
    if (index != -1) {
      final wasFinished = _appointments[index].status == 'Finalizada';
      _appointments[index] = updated;
      // Al finalizar la atención se registra la visita en la ficha de la
      // clienta (las citas enlazan por nombre mientras no haya IDs reales).
      if (!wasFinished && updated.status == 'Finalizada') {
        final c = _clients.indexWhere((c) => c.name == updated.clientName);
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
    }
  }

  void rescheduleAppointment(
    String id,
    DateTime newDate,
    String newTime, {
    String? workerName,
    String? cabin,
  }) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index != -1) {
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
    }
  }

  void cancelAppointment(String id, String reason) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index != -1) {
      _appointments[index] = _appointments[index].copyWith(
        status: 'Cancelada',
        cancellationReason: reason,
      );
      notifyListeners();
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
    updateAppointment(apt.copyWith(status: 'Finalizada', finishedAt: time));
    return time;
  }

  /// Cambios de estado permitidos desde cada estado. Cancelar no está aquí:
  /// se hace con [cancelAppointment] para registrar el motivo.
  static const _transitions = {
    'Pendiente': {'Confirmada'},
    'Confirmada': {'Pendiente', 'En curso'},
    'En curso': {'Finalizada'},
  };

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
        updateAppointment(apt.copyWith(status: newStatus));
    }
    return null;
  }

  /// Registra un pago. Si con él la cita queda pagada por completo y estaba
  /// Pendiente, pasa a Confirmada (salvo con [promote] en false, que usa el
  /// formulario para respetar el estado elegido por la administradora).
  void registerPayment({
    required String appointmentId,
    required double amount,
    required String paymentMethod,
    required String type,
    String? notes,
    bool promote = true,
  }) {
    final index = _appointments.indexWhere((a) => a.id == appointmentId);
    if (index != -1) {
      final current = _appointments[index];
      final newAmountPaid = (current.amountPaid + amount).clamp(
        0.0,
        current.totalAmount,
      );
      final newPayment = PaymentModel(
        id: 'pay-${DateTime.now().millisecondsSinceEpoch}',
        appointmentId: appointmentId,
        amount: amount,
        paymentMethod: paymentMethod,
        type: type,
        date: DateTime.now(),
        receiptNumber: 'REC-${DateTime.now().millisecondsSinceEpoch % 100000}',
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
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA CLIENTAS ---

  void addClient(ClientModel client) {
    _clients.insert(0, client);
    notifyListeners();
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
        final samePhone =
            old.phone.isNotEmpty && a.clientPhone == old.phone;
        final sameEmail =
            old.email.isNotEmpty && a.clientEmail == old.email;
        if (a.clientName == old.name && (samePhone || sameEmail)) {
          _appointments[i] = a.copyWith(
            clientName: client.name,
            clientPhone: client.phone,
            clientEmail: client.email,
          );
        }
      }
      notifyListeners();
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA SERVICIOS ---

  void addService(ServiceModel service) {
    _services.add(service);
    notifyListeners();
  }

  void updateService(ServiceModel service) {
    final index = _services.indexWhere((s) => s.id == service.id);
    if (index != -1) {
      final oldName = _services[index].name;
      _services[index] = service;
      // Las promociones guardan los servicios por nombre: se renombran
      // también para que el paquete no pierda el servicio.
      if (oldName != service.name) {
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
    }
  }

  void toggleServiceStatus(String id) {
    final index = _services.indexWhere((s) => s.id == id);
    if (index != -1) {
      _services[index] = _services[index].copyWith(
        isActive: !_services[index].isActive,
      );
      notifyListeners();
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA TRABAJADORES ---

  void addWorker(WorkerModel worker) {
    _workers.add(worker);
    notifyListeners();
  }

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

  /// Cabinas del spa, en el orden en que se asignan.
  static const cabins = ['Cabina 1', 'Cabina 2', 'Cabina 3 - Suite'];

  /// Primera cabina libre en el bloque indicado (se prueba antes
  /// [preferredCabin], si se indica). Null si están todas ocupadas.
  String? freeCabin({
    required DateTime date,
    required String time,
    required int durationMinutes,
    String? ignoreId,
    String? preferredCabin,
  }) => [?preferredCabin, ...cabins]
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

    final now = DateTime.now();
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
        final byDay = DateUtils.dateOnly(a.date).compareTo(
          DateUtils.dateOnly(b.date),
        );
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

      // Con terapeuta sustituta se reasignan todas las citas que caen dentro
      // del permiso (no solo la detectada al crear la solicitud).
      // Se usa solo el cálculo actual: la cita detectada al crear la solicitud
      // pudo reagendarse o reasignarse después y ya no estar afectada.
      if (reassignedWorkerName != null) {
        final ids = leaveConflicts(req).map((a) => a.id).toSet();
        final reassignedWorker = _workers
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
    }
  }
}
