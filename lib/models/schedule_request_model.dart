class ScheduleRequestModel {
  final String id;
  final String workerId;
  final String workerName;
  final String workerAvatar;
  final String workerRole;
  final DateTime requestDate;
  final String timeSlot; // e.g. "14:00 - 18:00"
  final String
  reasonCategory; // 'Cita médica especialista', 'Asunto personal urgente', 'Capacitación externa'
  final String justification;
  final String status; // 'Pendiente', 'Aprobada', 'Rechazada'
  final bool hasConflict;
  final String? conflictingAppointmentId;
  final String? conflictingClientName;
  final String? conflictingServiceName;
  final String? reassignedWorkerName;
  final DateTime? endDate; // último día del permiso (null = solo requestDate)
  final DateTime? createdAt; // cuándo se envió la solicitud
  final String? adminResponse; // respuesta de la administración

  const ScheduleRequestModel({
    required this.id,
    required this.workerId,
    required this.workerName,
    required this.workerAvatar,
    required this.workerRole,
    required this.requestDate,
    required this.timeSlot,
    required this.reasonCategory,
    required this.justification,
    required this.status,
    this.hasConflict = false,
    this.conflictingAppointmentId,
    this.conflictingClientName,
    this.conflictingServiceName,
    this.reassignedWorkerName,
    this.endDate,
    this.createdAt,
    this.adminResponse,
  });

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Último día del permiso (igual al primero si es de un solo día).
  DateTime get lastDay => _day(endDate ?? requestDate);

  /// Cantidad de días que abarca el permiso.
  /// Se cuenta en UTC para que un día de 23 h (cambio de horario) no reste uno.
  int get dayCount =>
      DateTime.utc(lastDay.year, lastDay.month, lastDay.day)
          .difference(
            DateTime.utc(requestDate.year, requestDate.month, requestDate.day),
          )
          .inDays +
      1;

  /// Indica si el permiso incluye el día indicado.
  bool coversDay(DateTime d) {
    final x = _day(d);
    return !x.isBefore(_day(requestDate)) && !x.isAfter(lastDay);
  }

  ScheduleRequestModel copyWith({
    String? id,
    String? workerId,
    String? workerName,
    String? workerAvatar,
    String? workerRole,
    DateTime? requestDate,
    String? timeSlot,
    String? reasonCategory,
    String? justification,
    String? status,
    bool? hasConflict,
    String? conflictingAppointmentId,
    String? conflictingClientName,
    String? conflictingServiceName,
    String? reassignedWorkerName,
    DateTime? endDate,
    DateTime? createdAt,
    String? adminResponse,
  }) {
    return ScheduleRequestModel(
      id: id ?? this.id,
      workerId: workerId ?? this.workerId,
      workerName: workerName ?? this.workerName,
      workerAvatar: workerAvatar ?? this.workerAvatar,
      workerRole: workerRole ?? this.workerRole,
      requestDate: requestDate ?? this.requestDate,
      timeSlot: timeSlot ?? this.timeSlot,
      reasonCategory: reasonCategory ?? this.reasonCategory,
      justification: justification ?? this.justification,
      status: status ?? this.status,
      hasConflict: hasConflict ?? this.hasConflict,
      conflictingAppointmentId:
          conflictingAppointmentId ?? this.conflictingAppointmentId,
      conflictingClientName:
          conflictingClientName ?? this.conflictingClientName,
      conflictingServiceName:
          conflictingServiceName ?? this.conflictingServiceName,
      reassignedWorkerName: reassignedWorkerName ?? this.reassignedWorkerName,
      endDate: endDate ?? this.endDate,
      createdAt: createdAt ?? this.createdAt,
      adminResponse: adminResponse ?? this.adminResponse,
    );
  }
}
