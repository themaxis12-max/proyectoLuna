import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../models/appointment_model.dart';
import '../../models/client_model.dart';
import '../../models/service_model.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';
import '../status_badge.dart';

class AppointmentModals {
  // --- MODAL: NUEVA RESERVACIÓN ---
  static void showNewAppointmentDialog(BuildContext context, SpaDataService spaData, {ClientModel? preselectedClient}) {
    showDialog(
      context: context,
      builder: (ctx) => _NewAppointmentDialog(spaData: spaData, preselectedClient: preselectedClient),
    );
  }

  // --- MODAL: REGISTRAR PAGO / ABONO ---
  static void showPaymentDialog(BuildContext context, SpaDataService spaData, AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (ctx) => _PaymentDialog(spaData: spaData, appointment: appointment),
    );
  }

  // --- MODAL: REAGENDAR CITA ---
  static void showRescheduleDialog(BuildContext context, SpaDataService spaData, AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (ctx) => _RescheduleDialog(spaData: spaData, appointment: appointment),
    );
  }

  // --- MODAL: CANCELAR CITA ---
  static void showCancelDialog(BuildContext context, SpaDataService spaData, AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (ctx) => _CancelDialog(spaData: spaData, appointment: appointment),
    );
  }

  // --- MODAL: VER DETALLE / EXPEDIENTE DE CITA ---
  static void showAppointmentDetail(BuildContext context, SpaDataService spaData, AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (ctx) => _AppointmentDetailDialog(appointment: appointment),
    );
  }
}

// -------------------------------------------------------------
// IMPLEMENTACIÓN: NUEVA CITA
// -------------------------------------------------------------
class _NewAppointmentDialog extends StatefulWidget {
  final SpaDataService spaData;
  final ClientModel? preselectedClient;

  const _NewAppointmentDialog({required this.spaData, this.preselectedClient});

  @override
  State<_NewAppointmentDialog> createState() => _NewAppointmentDialogState();
}

class _NewAppointmentDialogState extends State<_NewAppointmentDialog> {
  ClientModel? _selectedClient;
  ServiceModel? _selectedService;
  WorkerModel? _selectedWorker;
  DateTime _selectedDate = DateTime.now();
  String _selectedTime = '10:00';
  String _selectedCabin = 'Cabina 1';
  bool _registerDepositNow = true;
  String _paymentMethod = 'Transferencia';
  final _notesController = TextEditingController();

  final List<String> _timeSlots = [
    '09:00', '09:30', '10:00', '10:30', '11:00', '11:30',
    '12:00', '13:00', '14:00', '14:30', '15:00', '15:30',
    '16:00', '16:30', '17:00', '17:30', '18:00'
  ];

  final List<String> _cabins = [
    'Cabina 1',
    'Cabina 2',
    'Cabina 3 - Suite',
  ];

  final List<String> _paymentMethods = [
    'Transferencia',
    'POS Redelcom (Débito)',
    'Tarjeta Crédito',
    'Efectivo Caja',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.preselectedClient != null) {
      _selectedClient = widget.preselectedClient;
    } else if (widget.spaData.clients.isNotEmpty) {
      _selectedClient = widget.spaData.clients.first;
    }

    if (_services.isNotEmpty) {
      _selectedService = _services.first;
    }

    if (_workers.isNotEmpty) {
      _selectedWorker = _workers.first;
    }
  }

  // Solo servicios activos y especialistas disponibles pueden agendarse.
  List<ServiceModel> get _services =>
      widget.spaData.services.where((s) => s.isActive).toList();
  List<WorkerModel> get _workers =>
      widget.spaData.workers.where((w) => w.status == 'Activo').toList();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _saveAppointment() {
    if (_selectedClient == null || _selectedService == null || _selectedWorker == null) {
      return;
    }

    final total = _selectedService!.price;
    final advanceRequired = _selectedService!.advanceDeposit30;

    final clash = widget.spaData.findScheduleConflict(
      date: _selectedDate,
      time: _selectedTime,
      durationMinutes: _selectedService!.durationMinutes,
      workerName: _selectedWorker!.name,
      cabin: _selectedCabin,
    );
    if (clash != null) {
      final sameWorker = clash.workerName == _selectedWorker!.name;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sameWorker
                ? '${_selectedWorker!.name} ya tiene una cita a las ${clash.time} (${clash.clientName}). Elige otro horario.'
                : '$_selectedCabin está ocupada a las ${clash.time} por ${clash.clientName}. Elige otra cabina u horario.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    // La cita nace sin pagos: el anticipo se registra abajo con
    // registerPayment, que suma el monto y la confirma. (Antes se sumaba dos
    // veces y la cita quedaba con el 60 % abonado.)
    final newApt = AppointmentModel(
      id: 'apt-${DateTime.now().millisecondsSinceEpoch}',
      clientName: _selectedClient!.name,
      clientPhone: _selectedClient!.phone,
      clientEmail: _selectedClient!.email,
      clientAvatar: _selectedClient!.avatarUrl,
      serviceName: _selectedService!.name,
      serviceCategory: _selectedService!.category,
      durationMinutes: _selectedService!.durationMinutes,
      totalAmount: total,
      workerName: _selectedWorker!.name,
      workerAvatar: _selectedWorker!.avatarUrl,
      date: DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day),
      time: _selectedTime,
      status: 'Pendiente',
      amountPaid: 0,
      cabinNumber: _selectedCabin,
      notes: _notesController.text.trim().isEmpty ? 'Reservación programada desde panel administrativo.' : _notesController.text.trim(),
    );

    widget.spaData.addAppointment(newApt);

    if (_registerDepositNow) {
      widget.spaData.registerPayment(
        appointmentId: newApt.id,
        amount: advanceRequired,
        paymentMethod: _paymentMethod,
        type: 'Anticipo 30%',
        notes: 'Anticipo inicial requerido del 30% al agendar.',
      );
    }

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Reservación creada con éxito para ${_selectedClient!.name}.'),
        backgroundColor: AppColors.tertiary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);
    final servicePrice = _selectedService?.price ?? 0;
    final deposit30 = _selectedService?.advanceDeposit30 ?? 0;
    final balancePending = servicePrice - (_registerDepositNow ? deposit30 : 0);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nueva Reservación',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Agendar cita, asignar cabina y registrar anticipo del 30%',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 28),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Client selection
                      Text(
                        'Clienta',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<ClientModel>(
                        value: _selectedClient,
                        items: widget.spaData.clients.map((c) {
                          return DropdownMenuItem(
                            value: c,
                            child: Text('${c.name} (${c.phone})'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedClient = val),
                        decoration: const InputDecoration(prefixIcon: Icon(Icons.person_outline, size: 18)),
                      ),
                      const SizedBox(height: 16),

                      // Service selection
                      Text(
                        'Servicio / Tratamiento',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 6),
                      DropdownButtonFormField<ServiceModel>(
                        value: _selectedService,
                        items: _services.map((s) {
                          return DropdownMenuItem(
                            value: s,
                            child: Text('${s.name} (${s.durationMinutes} min) - ${currency.format(s.price)}'),
                          );
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedService = val),
                        decoration: const InputDecoration(prefixIcon: Icon(Icons.spa_outlined, size: 18)),
                      ),
                      const SizedBox(height: 16),

                      // Specialist & Cabin in 2 columns
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Especialista / Terapeuta',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<WorkerModel>(
                                  value: _selectedWorker,
                                  items: _workers.map((w) {
                                    return DropdownMenuItem(
                                      value: w,
                                      child: Text(w.name),
                                    );
                                  }).toList(),
                                  onChanged: (val) => setState(() => _selectedWorker = val),
                                  decoration: const InputDecoration(prefixIcon: Icon(Icons.badge_outlined, size: 18)),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cabina Asignada',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  value: _selectedCabin,
                                  items: _cabins.map((cab) {
                                    return DropdownMenuItem(value: cab, child: Text(cab));
                                  }).toList(),
                                  onChanged: (val) => setState(() => _selectedCabin = val ?? _selectedCabin),
                                  decoration: const InputDecoration(prefixIcon: Icon(Icons.meeting_room_outlined, size: 18)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Date & Time
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Fecha',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                InkWell(
                                  onTap: () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: _selectedDate,
                                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                                      lastDate: DateTime.now().add(const Duration(days: 90)),
                                    );
                                    if (picked != null) {
                                      setState(() => _selectedDate = picked);
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: AppColors.border),
                                      borderRadius: BorderRadius.circular(8),
                                      color: Colors.white,
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textSecondary),
                                        const SizedBox(width: 8),
                                        Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Hora',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                DropdownButtonFormField<String>(
                                  value: _selectedTime,
                                  items: _timeSlots.map((t) {
                                    return DropdownMenuItem(value: t, child: Text(t));
                                  }).toList(),
                                  onChanged: (val) => setState(() => _selectedTime = val ?? _selectedTime),
                                  decoration: const InputDecoration(prefixIcon: Icon(Icons.access_time, size: 18)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Financial summary & 30% advance deposit section
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Resumen Financiero',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: AppColors.tertiaryContainer,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Regla: Anticipo 30%',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.tertiary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Total del Servicio:', style: GoogleFonts.plusJakartaSans(fontSize: 13)),
                                Text(currency.format(servicePrice), style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Anticipo 30% requerido:', style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.primary)),
                                Text(currency.format(deposit30), style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary)),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Saldo restante al asistir:', style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textSecondary)),
                                Text(currency.format(balancePending), style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                              ],
                            ),
                            const Divider(height: 20),
                            Row(
                              children: [
                                Checkbox(
                                  value: _registerDepositNow,
                                  activeColor: AppColors.primary,
                                  onChanged: (val) => setState(() => _registerDepositNow = val ?? false),
                                ),
                                Expanded(
                                  child: Text(
                                    'Registrar anticipo del 30% (${currency.format(deposit30)}) ahora mismo',
                                    style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                            if (_registerDepositNow) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Text('Método de pago:', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DropdownButtonFormField<String>(
                                      value: _paymentMethod,
                                      isDense: true,
                                      items: _paymentMethods.map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 12)))).toList(),
                                      onChanged: (val) => setState(() => _paymentMethod = val ?? _paymentMethod),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Notes
                      Text('Notas y requerimientos especiales', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(hintText: 'Aromas preferidos, alergias, requerimientos de cabina...'),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const Text('Confirmar Reservación'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: _saveAppointment,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// IMPLEMENTACIÓN: REGISTRAR PAGO
// -------------------------------------------------------------
class _PaymentDialog extends StatefulWidget {
  final SpaDataService spaData;
  final AppointmentModel appointment;

  const _PaymentDialog({required this.spaData, required this.appointment});

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late TextEditingController _amountController;
  final _receiptController = TextEditingController();
  final _notesController = TextEditingController();
  String _paymentMethod = 'POS Redelcom (Débito)';
  String _paymentType = 'Saldo Restante';

  @override
  void initState() {
    super.initState();
    // Pre-fill with remaining balance
    _amountController = TextEditingController(text: widget.appointment.balanceDue.toStringAsFixed(0));
    if (widget.appointment.amountPaid == 0) {
      _paymentType = 'Anticipo 30%';
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _receiptController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _applyQuickAmount(double amount, String type) {
    setState(() {
      _amountController.text = amount.toStringAsFixed(0);
      _paymentType = type;
    });
  }

  void _submitPayment() {
    // En Chile se escribe "45.000": se quitan puntos, comas y espacios antes
    // de convertir (antes "45.000" se leía como 45 pesos).
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    final amount = double.tryParse(digits) ?? 0.0;
    if (amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Por favor ingresa un monto válido mayor a 0.')),
      );
      return;
    }
    final balance = widget.appointment.balanceDue;
    if (amount > balance) {
      final currency = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            balance <= 0
                ? 'Esta cita ya está pagada en su totalidad.'
                : 'El monto supera el saldo pendiente (${currency.format(balance)}).',
          ),
        ),
      );
      return;
    }

    widget.spaData.registerPayment(
      appointmentId: widget.appointment.id,
      amount: amount,
      paymentMethod: _paymentMethod,
      type: _paymentType,
      notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
    );

    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Pago de \$${amount.toStringAsFixed(0)} registrado exitosamente.'),
        backgroundColor: AppColors.tertiary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Registrar Pago / Abono',
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Cita #${widget.appointment.id.substring(widget.appointment.id.length - 4)} • ${widget.appointment.clientName}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 24),

              // Balances breakdown
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Servicio:', style: GoogleFonts.plusJakartaSans(fontSize: 12.5)),
                        Text(widget.appointment.serviceName, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Total Importe:', style: GoogleFonts.plusJakartaSans(fontSize: 12.5)),
                        Text(currency.format(widget.appointment.totalAmount), style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Abonado previamente:', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.tertiary)),
                        Text(currency.format(widget.appointment.amountPaid), style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.tertiary)),
                      ],
                    ),
                    const Divider(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Saldo Pendiente:', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700)),
                        Text(
                          currency.format(widget.appointment.balanceDue),
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: widget.appointment.balanceDue > 0 ? AppColors.primary : AppColors.tertiary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Quick preset buttons (e.g. Saldar Saldo Pendiente or 30% Anticipo)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: () => _applyQuickAmount(widget.appointment.balanceDue, 'Saldo Restante'),
                      child: Text('Saldar Saldo (${currency.format(widget.appointment.balanceDue)})', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      onPressed: () => _applyQuickAmount(widget.appointment.advanceDepositRequired, 'Anticipo 30%'),
                      child: Text('Abonar 30% (${currency.format(widget.appointment.advanceDepositRequired)})', style: const TextStyle(fontSize: 12)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Monto a pagar input
              Text('Monto a recibir (\$ CLP)', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  prefixText: '\$ ',
                  prefixIcon: Icon(Icons.attach_money, size: 18),
                ),
              ),
              const SizedBox(height: 14),

              // Forma de pago
              Text('Medio de Pago', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _paymentMethod,
                items: [
                  'Transferencia',
                  'POS Redelcom (Débito)',
                  'Tarjeta Crédito',
                  'Efectivo Caja',
                ].map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (val) => setState(() => _paymentMethod = val ?? _paymentMethod),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.payment, size: 18)),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.receipt_long_outlined, size: 18),
                    label: const Text('Confirmar Cobro'),
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: _submitPayment,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// IMPLEMENTACIÓN: REAGENDAR CITA
// -------------------------------------------------------------
class _RescheduleDialog extends StatefulWidget {
  final SpaDataService spaData;
  final AppointmentModel appointment;

  const _RescheduleDialog({required this.spaData, required this.appointment});

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  late DateTime _newDate;
  late String _newTime;

  final List<String> _slots = [
    '09:00', '09:30', '10:00', '10:30', '11:00', '11:30',
    '12:00', '13:00', '14:00', '14:30', '15:00', '15:30',
    '16:00', '16:30', '17:00', '17:30', '18:00'
  ];

  DateTime get _today {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  @override
  void initState() {
    super.initState();
    // La fecha propuesta nunca puede quedar antes de hoy: el selector de
    // fecha se cierra con error si la fecha inicial es anterior a la mínima.
    final proposed = widget.appointment.date.add(const Duration(days: 1));
    final d = DateTime(proposed.year, proposed.month, proposed.day);
    _newDate = d.isBefore(_today) ? _today : d;
    _newTime = _slots.contains(widget.appointment.time)
        ? widget.appointment.time
        : _slots.first;
  }

  void _confirmReschedule() {
    final clash = widget.spaData.findScheduleConflict(
      date: _newDate,
      time: _newTime,
      durationMinutes: widget.appointment.durationMinutes,
      workerName: widget.appointment.workerName,
      cabin: widget.appointment.cabinNumber,
      ignoreId: widget.appointment.id,
    );
    if (clash != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Ese horario choca con la cita de ${clash.clientName} a las ${clash.time}. Elige otro.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    widget.spaData.rescheduleAppointment(widget.appointment.id, _newDate, _newTime);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cita reagendada para el ${DateFormat('dd/MM/yyyy').format(_newDate)} a las $_newTime.'),
        backgroundColor: AppColors.tertiary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Reagendar Cita',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Clienta: ${widget.appointment.clientName} • ${widget.appointment.serviceName}',
                style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textSecondary),
              ),
              const Divider(height: 24),

              Text('Fecha actual: ${DateFormat('dd/MM/yyyy').format(widget.appointment.date)} a las ${widget.appointment.time}',
                  style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textMuted)),
              const SizedBox(height: 16),

              Text('Nueva Fecha', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _newDate,
                    firstDate: _today,
                    lastDate: _today.add(const Duration(days: 90)),
                  );
                  if (picked != null) {
                    setState(() => _newDate = picked);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_month, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(DateFormat('dd/MM/yyyy').format(_newDate)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Text('Nuevo Horario', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _newTime,
                items: _slots.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
                onChanged: (val) => setState(() => _newTime = val ?? _newTime),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.access_time, size: 18)),
              ),
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                    onPressed: _confirmReschedule,
                    child: const Text('Guardar Cambio'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// IMPLEMENTACIÓN: CANCELAR CITA
// -------------------------------------------------------------
class _CancelDialog extends StatefulWidget {
  final SpaDataService spaData;
  final AppointmentModel appointment;

  const _CancelDialog({required this.spaData, required this.appointment});

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  String _reason = 'Solicitud de la clienta por cambio de planes';
  final _customReasonController = TextEditingController();

  final List<String> _presetReasons = [
    'Solicitud de la clienta por cambio de planes',
    'Incompatibilidad de horario o imprevisto de salud',
    'Falta de pago de anticipo requerido del 30%',
    'Permiso o fuerza mayor de la especialista asignada',
    'Otro motivo personalizado',
  ];

  @override
  void dispose() {
    _customReasonController.dispose();
    super.dispose();
  }

  void _confirmCancel() {
    final finalReason = _reason == 'Otro motivo personalizado'
        ? _customReasonController.text.trim().isEmpty
            ? 'Cancelada sin motivo especificado'
            : _customReasonController.text.trim()
        : _reason;

    widget.spaData.cancelAppointment(widget.appointment.id, finalReason);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Cita cancelada y cabina liberada.'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cancelar Reservación',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Esta acción liberará la cabina y el horario de ${widget.appointment.workerName}.',
                style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textSecondary),
              ),
              const Divider(height: 24),

              Text('Motivo de Cancelación', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                value: _reason,
                items: _presetReasons.map((r) => DropdownMenuItem(value: r, child: Text(r, style: const TextStyle(fontSize: 13)))).toList(),
                onChanged: (val) => setState(() => _reason = val ?? _reason),
              ),
              if (_reason == 'Otro motivo personalizado') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _customReasonController,
                  decoration: const InputDecoration(hintText: 'Describe el motivo específico...'),
                ),
              ],
              const SizedBox(height: 24),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Volver'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                    onPressed: _confirmCancel,
                    child: const Text('Confirmar Cancelación'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -------------------------------------------------------------
// IMPLEMENTACIÓN: DETALLE Y EXPEDIENTE DE CITA
// -------------------------------------------------------------
class _AppointmentDetailDialog extends StatelessWidget {
  final AppointmentModel appointment;

  const _AppointmentDetailDialog({required this.appointment});

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Expediente de Cita',
                            style: GoogleFonts.playfairDisplay(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 10),
                          StatusBadge(label: appointment.status),
                        ],
                      ),
                      Text(
                        'ID: ${appointment.id} • ${appointment.cabinNumber}',
                        style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const Divider(height: 28),

              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Client Section
                      Text('INFORMACIÓN DE LA CLIENTA', style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundImage: NetworkImage(appointment.clientAvatar),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(appointment.clientName, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700)),
                                Text('${appointment.clientPhone} • ${appointment.clientEmail}', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Service Section
                      Text('SERVICIO Y ESPECIALISTA', style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(appointment.serviceName, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600)),
                                Text('${appointment.durationMinutes} minutos', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                              ],
                            ),
                            const Divider(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Especialista a cargo:', style: GoogleFonts.plusJakartaSans(fontSize: 12.5)),
                                Row(
                                  children: [
                                    CircleAvatar(radius: 10, backgroundImage: NetworkImage(appointment.workerAvatar)),
                                    const SizedBox(width: 6),
                                    Text(appointment.workerName, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Fecha y Hora:', style: GoogleFonts.plusJakartaSans(fontSize: 12.5)),
                                Text('${DateFormat('dd/MM/yyyy').format(appointment.date)} a las ${appointment.time}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Payments and Financials
                      Text('ESTADO FINANCIERO & PAGOS', style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Total Importe', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.textSecondary)),
                                  Text(currency.format(appointment.totalAmount), style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w700)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Abonado', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.tertiary)),
                                  Text(currency.format(appointment.amountPaid), style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.tertiary)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Saldo Pendiente', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.primary)),
                                  Text(currency.format(appointment.balanceDue), style: GoogleFonts.playfairDisplay(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.primary)),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (appointment.payments.isNotEmpty) ...[
                        Text('Historial de Transacciones:', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(height: 6),
                        ...appointment.payments.map((p) => Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(color: AppColors.surfaceContainerLow, borderRadius: BorderRadius.circular(6)),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${p.type} (${p.paymentMethod}) - ${p.receiptNumber}', style: GoogleFonts.plusJakartaSans(fontSize: 12)),
                              Text(currency.format(p.amount), style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.tertiary)),
                            ],
                          ),
                        )),
                      ],

                      const SizedBox(height: 16),
                      Text('NOTAS & OBSERVACIONES', style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                      const SizedBox(height: 6),
                      Text(appointment.notes, style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textPrimary)),

                      if (appointment.cancellationReason != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: AppColors.errorContainer, borderRadius: BorderRadius.circular(8)),
                          child: Row(
                            children: [
                              const Icon(Icons.cancel_outlined, color: AppColors.error, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('Motivo de cancelación: ${appointment.cancellationReason}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.error, fontWeight: FontWeight.w500)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cerrar Expediente'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
