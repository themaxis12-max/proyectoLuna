class PaymentModel {
  final String id;
  final String appointmentId;
  final double amount;
  /// 'Transferencia', 'Tarjeta de débito', 'Tarjeta Crédito', 'Efectivo Caja'.
  final String paymentMethod;

  /// 'Anticipo 30%', 'Saldo Restante', 'Pago Completo', 'Reembolso'.
  final String type;
  final DateTime date;
  final String receiptNumber;
  final String? notes;

  /// Efectivo que registró una especialista y la administración aún no
  /// confirma. Cuenta para el saldo de la cita, pero no para la caja.
  final bool pendingValidation;

  const PaymentModel({
    required this.id,
    required this.appointmentId,
    required this.amount,
    required this.paymentMethod,
    required this.type,
    required this.date,
    required this.receiptNumber,
    this.notes,
    this.pendingValidation = false,
  });

  /// Devolución de dinero a la clienta (resta de lo pagado).
  bool get isRefund => type.toLowerCase().contains('reembolso');

  /// Monto con signo: los reembolsos restan.
  double get signedAmount => isRefund ? -amount : amount;

  PaymentModel copyWith({bool? pendingValidation}) => PaymentModel(
    id: id,
    appointmentId: appointmentId,
    amount: amount,
    paymentMethod: paymentMethod,
    type: type,
    date: date,
    receiptNumber: receiptNumber,
    notes: notes,
    pendingValidation: pendingValidation ?? this.pendingValidation,
  );
}
