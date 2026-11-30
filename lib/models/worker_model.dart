class WorkerModel {
  final String id;
  final String name;

  /// Puesto, e.g. 'Terapeuta Holística Senior'.
  final String roleName;
  final String email;
  final String phone;
  final String avatarUrl;
  final String status; // 'Activo', 'Permiso', 'Inactivo'
  final String workingHours; // e.g. "09:00 - 18:00"
  final List<String> specialties;
  final int assignedAppointmentsCount;

  /// Cuenta de acceso (perfil de Supabase) vinculada: con ella la
  /// especialista ve su agenda al iniciar sesión. Null si no tiene.
  final String? profileId;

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
    this.profileId,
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
    String? profileId,
    bool clearProfile = false,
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
      assignedAppointmentsCount:
          assignedAppointmentsCount ?? this.assignedAppointmentsCount,
      profileId: clearProfile ? null : profileId ?? this.profileId,
    );
  }
}
