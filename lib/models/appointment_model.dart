import 'payment_model.dart';

class AppointmentModel {
  final String id;
  final String clientName;
  final String clientPhone;
  final String clientEmail;
  final String clientAvatar;
  final String serviceName;
  final String serviceCategory;
  final int durationMinutes;
  final double totalAmount;
  final String workerName;
  final String workerAvatar;
  final DateTime date;
  final String time; // e.g. "09:30"
  final String
  status; // 'Confirmada', 'Pendiente', 'En curso', 'Finalizada', 'Cancelada'
  final double amountPaid;
  final String cabinNumber; // e.g. "Cabina 1", "Cabina 2 - Suite"
  final String notes;
  final String? cancellationReason;
  final List<PaymentModel> payments;
  final String? startedAt; // hora real de inicio, e.g. "10:31"
  final String? finishedAt; // hora real de término

  /// Id de la clienta en la base de datos (null en datos de demostración:
  /// entonces la cita enlaza con la clienta por nombre).
  final String? clientId;

  /// Ids de la especialista y del servicio en la base (null en datos de
  /// demostración). Distinguen a dos con el mismo nombre; si no coinciden
  /// con el nombre actual (se cambió la especialista o el servicio sin
  /// actualizar el id), manda el nombre.
  final String? workerId;
  final String? serviceId;

  /// Quedó sin especialista porque se aprobó un permiso sin sustituta: hay
  /// que asignarle otra. Se quita al cambiar la especialista.
  final bool needsReassignment;

  /// Paquete del cliente del que esta cita usa una sesión (null si no).
  final String? packageId;

  const AppointmentModel({
    required this.id,
    required this.clientName,
    required this.clientPhone,
    required this.clientEmail,
    required this.clientAvatar,
    required this.serviceName,
    required this.serviceCategory,
    required this.durationMinutes,
    required this.totalAmount,
    required this.workerName,
    required this.workerAvatar,
    required this.date,
    required this.time,
    required this.status,
    required this.amountPaid,
    required this.cabinNumber,
    required this.notes,
    this.cancellationReason,
    this.payments = const [],
    this.startedAt,
    this.finishedAt,
    this.clientId,
    this.workerId,
    this.serviceId,
    this.needsReassignment = false,
    this.packageId,
  });

  /// Efectivo cobrado por una especialista que la administración aún no
  /// confirma (cuenta para el saldo, no para la caja).
  double get pendingValidationAmount => payments
      .where((p) => p.pendingValidation)
      .fold(0.0, (s, p) => s + p.signedAmount);

  /// Anticipo sugerido (30 % del total, redondeado al peso). Única fuente
  /// de la regla: también la usa el formulario con valores aún sin guardar.
  static int depositFor(double total) => (total * 0.30).round();

  /// Indica si lo pagado cubre el anticipo sugerido de ese total.
  static bool meetsDepositFor(double paid, double total) =>
      paid >= depositFor(total);

  int get depositRequired => depositFor(totalAmount);
  bool get meetsDeposit => meetsDepositFor(amountPaid, totalAmount);

  /// Saldo redondeado a centavos: sumar abonos con decimales deja restos
  /// como 0.00000000000005 que no deben contar como deuda.
  double get balanceDue =>
      roundCents(totalAmount - amountPaid).clamp(0, totalAmount).toDouble();

  /// Redondea un monto a centavos.
  static double roundCents(double amount) => (amount * 100).round() / 100;

  AppointmentModel copyWith({
    String? id,
    String? clientName,
    String? clientPhone,
    String? clientEmail,
    String? clientAvatar,
    String? serviceName,
    String? serviceCategory,
    int? durationMinutes,
    double? totalAmount,
    String? workerName,
    String? workerAvatar,
    DateTime? date,
    String? time,
    String? status,
    double? amountPaid,
    String? cabinNumber,
    String? notes,
    String? cancellationReason,
    List<PaymentModel>? payments,
    String? startedAt,
    String? finishedAt,
    String? clientId,
    String? workerId,
    String? serviceId,
    bool? needsReassignment,
    String? packageId,
    bool clearPackage = false,
  }) {
    return AppointmentModel(
      id: id ?? this.id,
      clientName: clientName ?? this.clientName,
      clientPhone: clientPhone ?? this.clientPhone,
      clientEmail: clientEmail ?? this.clientEmail,
      clientAvatar: clientAvatar ?? this.clientAvatar,
      serviceName: serviceName ?? this.serviceName,
      serviceCategory: serviceCategory ?? this.serviceCategory,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      totalAmount: totalAmount ?? this.totalAmount,
      workerName: workerName ?? this.workerName,
      workerAvatar: workerAvatar ?? this.workerAvatar,
      date: date ?? this.date,
      time: time ?? this.time,
      status: status ?? this.status,
      amountPaid: amountPaid ?? this.amountPaid,
      cabinNumber: cabinNumber ?? this.cabinNumber,
      notes: notes ?? this.notes,
      cancellationReason: cancellationReason ?? this.cancellationReason,
      payments: payments ?? this.payments,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      clientId: clientId ?? this.clientId,
      workerId: workerId ?? this.workerId,
      serviceId: serviceId ?? this.serviceId,
      needsReassignment: needsReassignment ?? this.needsReassignment,
      packageId: clearPackage ? null : packageId ?? this.packageId,
    );
  }
}
