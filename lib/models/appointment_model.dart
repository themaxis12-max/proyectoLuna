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
  final String status; // 'Confirmada', 'Pendiente', 'En curso', 'Finalizada', 'Cancelada'
  final double amountPaid;
  final String cabinNumber; // e.g. "Cabina 1", "Cabina 2 - Suite"
  final String notes;
  final String? cancellationReason;
  final List<PaymentModel> payments;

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
  });

  double get advanceDepositRequired => totalAmount * 0.30;
  double get balanceDue => (totalAmount - amountPaid).clamp(0, totalAmount);

  String get paymentStatus {
    if (balanceDue <= 0) {
      return 'Pagado';
    } else if (amountPaid >= advanceDepositRequired) {
      return 'Anticipo 30%';
    } else {
      return 'Pendiente';
    }
  }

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
    );
  }
}
