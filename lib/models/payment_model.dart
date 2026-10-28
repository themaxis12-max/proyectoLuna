class PaymentModel {
  final String id;
  final String appointmentId;
  final double amount;
  final String paymentMethod; // 'Transferencia', 'POS Redelcom (Débito)', 'Tarjeta Crédito', 'Efectivo Caja'
  final String type; // 'Anticipo 30%', 'Saldo Restante', 'Pago Completo'
  final DateTime date;
  final String receiptNumber;
  final String? notes;

  const PaymentModel({
    required this.id,
    required this.appointmentId,
    required this.amount,
    required this.paymentMethod,
    required this.type,
    required this.date,
    required this.receiptNumber,
    this.notes,
  });
}
