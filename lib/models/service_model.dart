class ServiceModel {
  final String id;
  final String name;
  final String category; // 'Masajes', 'Faciales', 'Rituales', 'Hidroterapia'
  final String description;
  final int durationMinutes;
  final double price;
  final bool isActive;
  final bool isPromotion;
  final double? originalPrice;
  final int? discountPercentage;

  const ServiceModel({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.durationMinutes,
    required this.price,
    this.isActive = true,
    this.isPromotion = false,
    this.originalPrice,
    this.discountPercentage,
  });

  double get advanceDeposit30 => price * 0.30;

  ServiceModel copyWith({
    String? id,
    String? name,
    String? category,
    String? description,
    int? durationMinutes,
    double? price,
    bool? isActive,
    bool? isPromotion,
    double? originalPrice,
    int? discountPercentage,
  }) {
    return ServiceModel(
      id: id ?? this.id,
      name: name ?? this.name,
      category: category ?? this.category,
      description: description ?? this.description,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      price: price ?? this.price,
      isActive: isActive ?? this.isActive,
      isPromotion: isPromotion ?? this.isPromotion,
      originalPrice: originalPrice ?? this.originalPrice,
      discountPercentage: discountPercentage ?? this.discountPercentage,
    );
  }
}
