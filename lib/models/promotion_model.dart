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

  /// Se puede aplicar a una cita de [serviceName] el día [date]: no es
  /// paquete (esos se venden aparte), incluye el servicio, no está pausada
  /// ni finalizada y la fecha cae dentro de la vigencia.
  bool appliesTo(String serviceName, DateTime date) {
    if (isPackage || status == 'Pausada' || status == 'Finalizada') {
      return false;
    }
    if (!serviceNames.contains(serviceName)) return false;
    final day = DateTime(date.year, date.month, date.day);
    final from = DateTime(startDate.year, startDate.month, startDate.day);
    final to = DateTime(endDate.year, endDate.month, endDate.day);
    return !day.isBefore(from) && !day.isAfter(to);
  }

  /// Precio de un servicio de [servicePrice] con esta promoción.
  ///
  /// - Descuento %: el mismo porcentaje de la promoción.
  /// - Descuento fijo: el ahorro completo si la promoción es de un solo
  ///   servicio; si incluye varios, la parte que le toca según su precio.
  /// - Beneficio adicional: el precio no cambia (el beneficio va en notas).
  /// El ahorro se redondea al peso y el precio no baja de 0.
  double priceFor(double servicePrice) {
    if (servicePrice <= 0 || normalPrice <= 0) return servicePrice;
    final double off;
    switch (type) {
      case 'Descuento %':
        off = servicePrice * savings / normalPrice;
      case 'Descuento fijo':
        off = serviceNames.length == 1
            ? savings
            : savings * servicePrice / normalPrice;
      default:
        off = 0;
    }
    return (servicePrice - off.roundToDouble())
        .clamp(0, servicePrice)
        .toDouble();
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
