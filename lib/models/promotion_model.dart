/// Promoción o paquete de servicios (pestaña "Promociones y paquetes").
class PromotionModel {
  final String id;
  final String name;
  final String description;
  final String type; // 'Paquete de servicios' | 'Descuento %' | 'Descuento fijo' | 'Beneficio adicional'
  final List<String> serviceNames;
  final double normalPrice; // suma de los servicios incluidos
  final double finalPrice; // precio promocional
  final DateTime startDate;
  final DateTime endDate;
  final String status; // 'Activa' | 'Programada' | 'Pausada' | 'Finalizada'
  final String conditions;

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
  });

  double get savings => (normalPrice - finalPrice).clamp(0, normalPrice);
  int get savingsPercent =>
      normalPrice <= 0 ? 0 : (savings / normalPrice * 100).round();

  PromotionModel copyWith({
    String? id,
    String? name,
    String? status,
    List<String>? serviceNames,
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
      );
}
