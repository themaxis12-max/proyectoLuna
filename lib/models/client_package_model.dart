/// Un servicio dentro de un paquete vendido: cuántas sesiones incluye y
/// cuántas ya se usaron.
class PackageItem {
  const PackageItem({
    required this.serviceId,
    required this.serviceName,
    required this.sessions,
    this.used = 0,
  });

  final String serviceId;
  final String serviceName;
  final int sessions;
  final int used;

  int get remaining => (sessions - used).clamp(0, sessions);

  PackageItem withUsed(int used) => PackageItem(
    serviceId: serviceId,
    serviceName: serviceName,
    sessions: sessions,
    used: used,
  );
}

/// Paquete de servicios vendido a un cliente. Guarda lo que incluía al
/// venderse: si después cambia la promoción, lo vendido no cambia.
class ClientPackageModel {
  const ClientPackageModel({
    required this.id,
    required this.clientId,
    required this.name,
    required this.price,
    required this.paymentMethod,
    required this.soldAt,
    required this.items,
    this.promotionId,
    this.active = true,
  });

  final String id;
  final String clientId;
  final String? promotionId;
  final String name;
  final double price;
  final String paymentMethod;
  final DateTime soldAt;
  final List<PackageItem> items;
  final bool active;

  /// Sesiones que le quedan del servicio [serviceName] (0 si no lo incluye).
  int remainingFor(String serviceName) =>
      items.where((i) => i.serviceName == serviceName).firstOrNull?.remaining ??
      0;

  int get totalRemaining => items.fold(0, (s, i) => s + i.remaining);

  /// Sigue activo y le queda al menos una sesión.
  bool get usable => active && totalRemaining > 0;

  ClientPackageModel copyWith({List<PackageItem>? items, bool? active}) =>
      ClientPackageModel(
        id: id,
        clientId: clientId,
        promotionId: promotionId,
        name: name,
        price: price,
        paymentMethod: paymentMethod,
        soldAt: soldAt,
        items: items ?? this.items,
        active: active ?? this.active,
      );
}
