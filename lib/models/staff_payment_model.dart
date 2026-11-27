/// Pago realizado a un especialista (honorario, comisión o bono). Alimenta
/// "Gastos de Personal" y el resultado financiero en Reportes.
class StaffPaymentModel {
  final String id;
  final String workerName;
  final String concept;
  final String method; // 'Transferencia' | 'Efectivo'
  final double amount;
  final DateTime date;
  final String status; // 'Pagado'

  const StaffPaymentModel({
    required this.id,
    required this.workerName,
    required this.concept,
    required this.method,
    required this.amount,
    required this.date,
    this.status = 'Pagado',
  });

  StaffPaymentModel copyWith({String? workerName}) => StaffPaymentModel(
    id: id,
    workerName: workerName ?? this.workerName,
    concept: concept,
    method: method,
    amount: amount,
    date: date,
    status: status,
  );
}
