import 'package:flutter/foundation.dart';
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

  List<PromotionModel> _promoList() => _promotions;

  List<PromotionModel> get promotions => List.unmodifiable(_promoList());

  void savePromotion(PromotionModel promo) {
    final list = _promoList();
    final index = list.indexWhere((p) => p.id == promo.id);
    if (index == -1) {
      list.insert(0, promo);
    } else {
      list[index] = promo;
    }
    notifyListeners();
  }

  /// Altera el estado de la promoción y devuelve el nuevo estado.
  String? togglePromotionStatus(String id) {
    final list = _promoList();
    final index = list.indexWhere((p) => p.id == id);
    if (index == -1) return null;
    final next = list[index].status == 'Activa' ? 'Pausada' : 'Activa';
    list[index] = list[index].copyWith(status: next);
    notifyListeners();
    return next;
  }

  void duplicatePromotion(String id) {
    final list = _promoList();
    final index = list.indexWhere((p) => p.id == id);
    if (index == -1) return;
    list.insert(
      index + 1,
      list[index].copyWith(
        id: 'promo-${DateTime.now().millisecondsSinceEpoch}',
        name: '${list[index].name} (copia)',
        status: 'Pausada',
      ),
    );
    notifyListeners();
  }

  /// Pagos a personal, del más reciente al más antiguo.
  List<StaffPaymentModel> get staffPayments =>
      List.unmodifiable(_staffPayments);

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
  List<AppointmentModel> get appointments => List.unmodifiable(_appointments);
  List<ClientModel> get clients => List.unmodifiable(_clients);
  List<ServiceModel> get services => List.unmodifiable(_services);
  List<WorkerModel> get workers => List.unmodifiable(_workers);
  List<ScheduleRequestModel> get scheduleRequests =>
      List.unmodifiable(_scheduleRequests);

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
          _clients[c] = _clients[c].copyWith(
            totalVisits: _clients[c].totalVisits + 1,
            lastVisit: updated.date,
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

  static String _nowHHmm() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:'
        '${n.minute.toString().padLeft(2, '0')}';
  }

  /// Inicia la atención: pasa a "En curso" y registra la hora real.
  /// Devuelve la hora registrada, o null si la cita no puede iniciarse.
  String? startAppointment(String id) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index == -1 || _appointments[index].status != 'Confirmada') {
      return null;
    }
    final time = _nowHHmm();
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
    final time = _nowHHmm();
    updateAppointment(apt.copyWith(status: 'Finalizada', finishedAt: time));
    return time;
  }

  void registerPayment({
    required String appointmentId,
    required double amount,
    required String paymentMethod,
    required String type,
    String? notes,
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
      if (newStatus == 'Pendiente' &&
          newAmountPaid >= current.advanceDepositRequired) {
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
        if (a.clientName == old.name) {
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
      _services[index] = service;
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

  /// Convierte "09:30" en minutos desde medianoche (null si no es válido).
  static int? parseMinutes(String hhmm) {
    final m = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*$').firstMatch(hhmm);
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    return h * 60 + min;
  }

  /// Lee una franja como "14:00 a 17:00" o "14:00 - 18:00 (Tarde)".
  /// Devuelve (inicio, fin) en minutos, o null si no se entiende.
  static (int, int)? parseTimeRange(String slot) {
    final m = RegExp(
      r'(\d{1,2}:\d{2})\s*(?:-|a|–|hasta)\s*(\d{1,2}:\d{2})',
    ).firstMatch(slot);
    if (m == null) return null;
    final start = parseMinutes(m.group(1)!);
    final end = parseMinutes(m.group(2)!);
    if (start == null || end == null || end <= start) return null;
    return (start, end);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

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
      if (!_sameDay(a.date, date)) continue;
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

  /// Citas de una especialista que caen dentro de una franja de permiso.
  /// Si la franja no se entiende, se considera el día completo.
  List<AppointmentModel> appointmentsInSlot({
    required String workerName,
    required DateTime date,
    required String timeSlot,
  }) {
    final range = parseTimeRange(timeSlot);
    return _appointments.where((a) {
      if (a.workerName != workerName || a.status == 'Cancelada') return false;
      if (!_sameDay(a.date, date)) return false;
      if (range == null) return true;
      final aStart = parseMinutes(a.time);
      if (aStart == null) return true;
      return aStart < range.$2 && range.$1 < aStart + a.durationMinutes;
    }).toList()..sort((a, b) => a.time.compareTo(b.time));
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
  List<AppointmentModel> leaveConflicts(ScheduleRequestModel req) => [
    for (var i = 0; i < req.dayCount; i++)
      ...appointmentsInSlot(
        workerName: req.workerName,
        date: req.requestDate.add(Duration(days: i)),
        timeSlot: req.timeSlot,
      ).where((a) => a.status != 'Finalizada'),
  ];

  // --- MÉTODOS DE NEGOCIO PARA SOLICITUDES DE HORARIO ---

  void createScheduleRequest(ScheduleRequestModel request) {
    _scheduleRequests.insert(0, request);
    notifyListeners();
  }

  final List<String> _adminNotes = [];

  /// Observaciones administrativas registradas en la sesión (la última al
  /// final).
  List<String> get adminNotes => List.unmodifiable(_adminNotes);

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
    if (index != -1) {
      final req = _scheduleRequests[index];

      // Con terapeuta sustituta se reasignan todas las citas que caen dentro
      // del permiso (no solo la detectada al crear la solicitud).
      if (reassignedWorkerName != null) {
        final ids = {
          ...leaveConflicts(req).map((a) => a.id),
          if (req.hasConflict && req.conflictingAppointmentId != null)
            req.conflictingAppointmentId!,
        };
        final matches = _workers.where((w) => w.name == reassignedWorkerName);
        if (matches.isNotEmpty) {
          final reassignedWorker = matches.first;
          for (var i = 0; i < _appointments.length; i++) {
            final a = _appointments[i];
            if (!ids.contains(a.id) ||
                a.status == 'Cancelada' ||
                a.status == 'Finalizada') {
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
    if (index != -1) {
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

  // --- MÉTRICAS Y REPORTES ---

  double get totalIncomeToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day,
        )
        .fold(0.0, (sum, a) => sum + a.amountPaid);
  }

  double get totalExpectedToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day &&
              a.status != 'Cancelada',
        )
        .fold(0.0, (sum, a) => sum + a.totalAmount);
  }

  double get totalPendingBalanceToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day &&
              a.status != 'Cancelada',
        )
        .fold(0.0, (sum, a) => sum + a.balanceDue);
  }

  int get appointmentsCountToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day &&
              a.status != 'Cancelada',
        )
        .length;
  }
}
