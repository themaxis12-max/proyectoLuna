import '../models/appointment_model.dart';
import '../models/appointment_status.dart';
import '../models/client_package_model.dart';
import '../models/staff_payment_model.dart';

/// Totales del reporte de caja de un periodo. Recibe las citas y los pagos
/// al personal YA filtrados por el periodo; no depende de la pantalla, así
/// que se puede probar.
class CashSummary {
  const CashSummary._({
    required this.finished,
    required this.pending,
    required this.cancelled,
    required this.inProgress,
    required this.totalAmount,
    required this.received,
    required this.balance,
    required this.cash,
    required this.transfer,
    required this.card,
    required this.expenses,
    required this.toValidate,
    required this.packageSales,
  });

  /// Regla del diseño: "Ingresos", "Dinero recibido" y el desglose por medio
  /// de pago salen de lo mismo, lo pagado en las citas vigentes (no
  /// canceladas) del periodo. Lo que no es efectivo ni transferencia, o no
  /// tiene medio registrado, cuenta como tarjeta. Los reembolsos restan.
  /// El efectivo de especialistas que la administración aún no confirma no
  /// entra a caja: se reporta aparte en [toValidate].
  /// Los paquetes vendidos en el periodo ([packageSales]) entran a caja al
  /// venderse (sus citas cuestan $0).
  factory CashSummary.of(
    Iterable<AppointmentModel> appointments,
    Iterable<StaffPaymentModel> staffPayments, {
    Iterable<ClientPackageModel> packageSales = const [],
  }) {
    int count(String s) => appointments.where((a) => a.status == s).length;
    final active = appointments
        .where((a) => a.status != AppointmentStatus.cancelled)
        .toList();
    final payments = active
        .expand((a) => a.payments)
        .where((p) => !p.pendingValidation)
        .toList();
    final sold = packageSales.where((p) => p.active).toList();
    double byMethod(String word) =>
        payments
            .where((p) => p.paymentMethod.toLowerCase().contains(word))
            .fold(0.0, (s, p) => s + p.signedAmount) +
        sold
            .where((p) => p.paymentMethod.toLowerCase().contains(word))
            .fold(0.0, (s, p) => s + p.price);
    final toValidate = active.fold(
      0.0,
      (s, a) => s + a.pendingValidationAmount,
    );
    final packages = sold.fold(0.0, (s, p) => s + p.price);
    final received = AppointmentModel.roundCents(
      active.fold(0.0, (s, a) => s + a.amountPaid) - toValidate + packages,
    );
    final cash = byMethod('efectivo');
    final transfer = byMethod('transfer');
    return CashSummary._(
      finished: count(AppointmentStatus.finished),
      pending:
          count(AppointmentStatus.pending) + count(AppointmentStatus.confirmed),
      cancelled: count(AppointmentStatus.cancelled),
      inProgress: count(AppointmentStatus.inProgress),
      totalAmount: active.fold(0.0, (s, a) => s + a.totalAmount),
      received: received,
      balance: active.fold(0.0, (s, a) => s + a.balanceDue),
      cash: cash,
      transfer: transfer,
      card: AppointmentModel.roundCents(received - cash - transfer),
      expenses: staffPayments.fold(0.0, (s, p) => s + p.amount),
      toValidate: AppointmentModel.roundCents(toValidate),
      packageSales: AppointmentModel.roundCents(packages),
    );
  }

  /// Venta de paquetes del periodo (ya incluida en lo recibido).
  final double packageSales;

  final int finished, pending, cancelled, inProgress;
  final double totalAmount, received, balance, cash, transfer, card, expenses;

  /// Efectivo cobrado por especialistas que falta confirmar.
  final double toValidate;

  /// Ingresos del periodo (lo recibido en las citas vigentes).
  double get income => received;

  /// Resultado: ingresos menos pagos al personal.
  double get result => income - expenses;
}
