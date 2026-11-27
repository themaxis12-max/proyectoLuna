/// Promoción o paquete de servicios (pestaña "Promociones y paquetes").
class PromotionModel {
  final String id;
  final String name;
  final String description;
  /// 'Paquete de servicios' | 'Descuento %' | 'Descuento fijo' |
  /// 'Beneficio adicional'.
  final String type;
  final List<String> serviceNames;
  final double normalPrice; // suma de los servicios incluidos
  final double finalPrice; // precio promocional
  final DateTime startDate;
  final DateTime endDate;
  final String status; // 'Activa' | 'Programada' | 'Pausada' | 'Finalizada'
  final String conditions;

  /// Sesiones de cada servicio incluidas en un paquete (por nombre del
  /// servicio). Un servicio sin entrada cuenta como 1 sesión.
  final Map<String, int> sessions;

  static const packageType = 'Paquete de servicios';

  const PromotionModel({
    required this.id,
    required this.name,
    required this.description,
    required this.type,
    required this.serviceNames,
    required this.normalPrice,
    required this.finalPrice,
    required this.startDate,
    required this.endDate,
    required this.status,
    this.conditions = '',
    this.sessions = const {},
  });

  /// Es un paquete que se vende a un cliente y se usa por sesiones.
  bool get isPackage => type == packageType;

  /// Sesiones incluidas del servicio [serviceName] (mínimo 1).
  int sessionsFor(String serviceName) {
    final n = sessions[serviceName] ?? 1;
    return n < 1 ? 1 : n;
  }

  double get savings => (normalPrice - finalPrice).clamp(0, normalPrice);
  int get savingsPercent =>
      normalPrice <= 0 ? 0 : (savings / normalPrice * 100).round();

  PromotionModel copyWith({
    String? id,
    String? name,
    String? status,
    List<String>? serviceNames,
    Map<String, int>? sessions,
  }) => PromotionModel(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description,
    type: type,
    serviceNames: serviceNames ?? this.serviceNames,
    normalPrice: normalPrice,
    finalPrice: finalPrice,
    startDate: startDate,
    endDate: endDate,
    status: status ?? this.status,
    conditions: conditions,
    sessions: sessions ?? this.sessions,
  );
}
