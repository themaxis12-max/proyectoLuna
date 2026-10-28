class ScheduleRequestModel {
  final String id;
  final String workerId;
  final String workerName;
  final String workerAvatar;
  final String workerRole;
  final DateTime requestDate;
  final String timeSlot; // e.g. "14:00 - 18:00"
  final String reasonCategory; // 'Cita médica especialista', 'Asunto personal urgente', 'Capacitación externa'
  final String justification;
  final String status; // 'Pendiente', 'Aprobada', 'Rechazada'
  final bool hasConflict;
  final String? conflictingAppointmentId;
  final String? conflictingClientName;
  final String? conflictingServiceName;
  final String? reassignedWorkerName;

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
  });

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
      conflictingAppointmentId: conflictingAppointmentId ?? this.conflictingAppointmentId,
      conflictingClientName: conflictingClientName ?? this.conflictingClientName,
      conflictingServiceName: conflictingServiceName ?? this.conflictingServiceName,
      reassignedWorkerName: reassignedWorkerName ?? this.reassignedWorkerName,
    );
  }
}
