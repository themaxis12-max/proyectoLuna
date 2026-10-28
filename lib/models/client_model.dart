class ClientModel {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String avatarUrl;
  final String status; // 'Activa', 'Inactiva'
  final int totalVisits;
  final DateTime lastVisit;
  final String? notes;
  final String? allergies;
  final String? preferences;

  const ClientModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.avatarUrl,
    required this.status,
    required this.totalVisits,
    required this.lastVisit,
    this.notes,
    this.allergies,
    this.preferences,
  });

  ClientModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? avatarUrl,
    String? status,
    int? totalVisits,
    DateTime? lastVisit,
    String? notes,
    String? allergies,
    String? preferences,
  }) {
    return ClientModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      status: status ?? this.status,
      totalVisits: totalVisits ?? this.totalVisits,
      lastVisit: lastVisit ?? this.lastVisit,
      notes: notes ?? this.notes,
      allergies: allergies ?? this.allergies,
      preferences: preferences ?? this.preferences,
    );
  }
}
