enum UserRole {
  administradora,
  especialista,
}

class UserModel {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? avatarUrl;
  final String? phone;
  final String? specialty;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    this.phone,
    this.specialty,
  });

  bool get isAdmin => role == UserRole.administradora;
  bool get isSpecialist => role == UserRole.especialista;

  String get roleDisplayName {
    switch (role) {
      case UserRole.administradora:
        return 'Administradora General';
      case UserRole.especialista:
        return 'Especialista / Terapeuta';
    }
  }

  // Personajes de los datos de demostración; no se usan para autenticar.
  static const UserModel adminElena = UserModel(
    id: 'user-admin-1',
    name: 'Elena Morales',
    email: 'elena@lunaspa.com',
    role: UserRole.administradora,
    avatarUrl: 'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?w=150',
    phone: '+56 9 8123 4567',
    specialty: 'Gestión & Dirección',
  );

  static const UserModel specialistMartin = UserModel(
    id: 'user-worker-1',
    name: 'Martín Vega',
    email: 'martin@lunaspa.com',
    role: UserRole.especialista,
    avatarUrl: 'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=150',
    phone: '+56 9 7234 5678',
    specialty: 'Masajes & Hidroterapia',
  );
}
