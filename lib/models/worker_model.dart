class WorkerModel {
  final String id;
  final String name;
  final String roleName; // 'Terapeuta Holística Senior', 'Especialista Facial & Dermoestética', etc.
  final String email;
  final String phone;
  final String avatarUrl;
  final String status; // 'Activo', 'Permiso', 'Inactivo'
  final String workingHours; // e.g. "09:00 - 18:00"
  final List<String> specialties;
  final int assignedAppointmentsCount;

  const WorkerModel({
    required this.id,
    required this.name,
    required this.roleName,
    required this.email,
    required this.phone,
    required this.avatarUrl,
    required this.status,
    required this.workingHours,
    required this.specialties,
    this.assignedAppointmentsCount = 0,
  });

  /// Disponible para agendar (acepta "Activo" y la variante "Activa").
  bool get isActive => status == 'Activo' || status == 'Activa';

  WorkerModel copyWith({
    String? id,
    String? name,
    String? roleName,
    String? email,
    String? phone,
    String? avatarUrl,
    String? status,
    String? workingHours,
    List<String>? specialties,
    int? assignedAppointmentsCount,
  }) {
    return WorkerModel(
      id: id ?? this.id,
      name: name ?? this.name,
      roleName: roleName ?? this.roleName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      status: status ?? this.status,
      workingHours: workingHours ?? this.workingHours,
      specialties: specialties ?? this.specialties,
      assignedAppointmentsCount: assignedAppointmentsCount ?? this.assignedAppointmentsCount,
    );
  }
}
