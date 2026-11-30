import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../models/client_model.dart';
import '../../services/spa_data_service.dart';
import 'appointment_form_dialog.dart';

/// Diálogos de citas del diseño Stitch aprobado (pantalla Gestión de Citas):
/// reagendar, registrar pago, cancelar y detalles.
class AppointmentModals {
  static void _show(BuildContext context, Widget dialog) => showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (_) => dialog,
  );

  // --- MODAL: NUEVA CITA ---
  static void showNewAppointmentDialog(
    BuildContext context,
    SpaDataService spaData, {
    ClientModel? preselectedClient,
  }) => showAppointmentFormDialog(
    context,
    spaData,
    preselectedClient: preselectedClient,
  );

  // --- MODAL: REGISTRAR PAGO / ABONO ---
  static void showPaymentDialog(
    BuildContext context,
    SpaDataService spaData,
    AppointmentModel appointment,
  ) => _show(context, _PaymentDialog(spa: spaData, apt: appointment));

  // --- MODAL: REAGENDAR CITA ---
  static void showRescheduleDialog(
    BuildContext context,
    SpaDataService spaData,
    AppointmentModel appointment,
  ) => _show(context, _RescheduleDialog(spa: spaData, apt: appointment));

  // --- MODAL: CANCELAR CITA ---
  static void showCancelDialog(
    BuildContext context,
    SpaDataService spaData,
    AppointmentModel appointment,
  ) => _show(context, _CancelDialog(spa: spaData, apt: appointment));

  // --- MODAL: DETALLES DE LA CITA ---
  static void showAppointmentDetail(
    BuildContext context,
    SpaDataService spaData,
    AppointmentModel appointment,
  ) => _show(context, _DetailDialog(spa: spaData, aptId: appointment.id));

  // --- MODAL: REEMBOLSO ---
  static void showRefundDialog(
    BuildContext context,
    SpaDataService spaData,
    AppointmentModel appointment,
  ) => _show(context, _RefundDialog(spa: spaData, apt: appointment));

  // --- MODAL: COMPROBANTE ---
  static void showReceipt(BuildContext context, AppointmentModel appointment) =>
      _show(context, _ReceiptDialog(apt: appointment));
}

// ---- Estilo compartido ----------------------------------------------------

const _border = Color(0xFFEAE2E1);
const _low = Color(0xFFEDF4FF);
const _high = Color(0xFFDCEAFB);
const _primary = Color(0xFF8B4850);
const _tertiary = Color(0xFF55603C);
const _tertiaryFixed = Color(0xFFDBE8BA);
const _text = Color(0xFF0F1D29);
const _textVariant = Color(0xFF534344);
const _red = Color(0xFFB91C1C);

TextStyle _sans(
  double size, {
  Color color = _textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  TextDecoration? decoration,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  decoration: decoration,
);

TextStyle _caption({Color color = _textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);

String _dateLabel(DateTime d) =>
    '${d.day} ${capFirst(DateFormat('MMM', 'es_ES').format(d).replaceAll('.', ''))} ${d.year}';

InputDecoration _deco(String? hint) => InputDecoration(
  hintText: hint,
  hintStyle: _sans(13),
  isDense: true,
  filled: true,
  fillColor: _low,
  hoverColor: Colors.transparent,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: _border),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: _border),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: _primary),
  ),
);

Widget _label(String text) => Padding(
  padding: const EdgeInsets.only(bottom: 4),
  child: Text(text, style: _sans(11, weight: FontWeight.w600, spacing: 0.3)),
);

Widget _button(String label, Color bg, Color fg, VoidCallback onTap) =>
    Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: _sans(12, color: fg, weight: FontWeight.w600),
          ),
        ),
      ),
    );

Widget _infoBox(List<Widget> children) => Container(
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: _low,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: _border),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);

/// Marco común: cabecera con icono, título y subtítulo, cuerpo y pie.
class _Shell extends StatelessWidget {
  const _Shell({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.body,
    required this.footer,
    this.maxWidth = 448,
    this.iconFilled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Widget> body;
  final List<Widget> footer;
  final double maxWidth;
  final bool iconFilled;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _border)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconFilled ? _primary : const Color(0xFFF7E9EB),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      icon,
                      size: 22,
                      color: iconFilled ? Colors.white : _primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(
                            15,
                            color: _text,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(subtitle, style: _caption()),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    color: _textVariant,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: body,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _border)),
              ),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: footer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---- Insignias de estado (mismas reglas que la tabla de citas) -------------

Widget _pill(
  String text,
  Color bg,
  Color fg, {
  Color? border,
  Widget? leading,
  double radius = 99,
  bool strike = false,
}) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
  decoration: BoxDecoration(
    color: bg,
    borderRadius: BorderRadius.circular(radius),
    border: border == null ? null : Border.all(color: border),
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (leading != null) ...[leading, const SizedBox(width: 5)],
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _sans(
            11.5,
            color: fg,
            weight: FontWeight.w600,
            decoration: strike ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    ],
  ),
);

Widget _statusPill(String status) {
  Widget dot(Color c) => CircleAvatar(radius: 3, backgroundColor: c);
  return switch (status) {
    'Confirmada' => _pill(
      status,
      _tertiaryFixed,
      const Color(0xFF283618),
      leading: dot(_tertiary),
    ),
    'En curso' => _pill(
      status,
      const Color(0xFFF7E9EB),
      _primary,
      border: const Color(0xFFF2CED4),
      leading: dot(_primary),
    ),
    'Pendiente' => _pill(
      status,
      const Color(0xFFFEF3C7),
      const Color(0xFF78350F),
      border: const Color(0xFFFDE68A),
      leading: dot(const Color(0xFFF59E0B)),
    ),
    'Finalizada' => _pill(
      status,
      const Color(0xFFE3EFFF),
      const Color(0xFF25323E),
      leading: dot(const Color(0xFF64748B)),
    ),
    _ => _pill(
      status,
      const Color(0xFFFEF2F2),
      _red,
      border: const Color(0xFFFECACA),
      leading: dot(const Color(0xFFEF4444)),
      strike: true,
    ),
  };
}

Widget _paymentPill(AppointmentModel a) {
  Widget icon(IconData i, Color c) => Icon(i, size: 13, color: c);
  if (a.status == 'Cancelada') {
    return _pill(
      'Cancelado',
      const Color(0xFFF3F4F6),
      const Color(0xFF6B7280),
      radius: 6,
    );
  }
  if (a.amountPaid <= 0) {
    return _pill(
      'Sin anticipo',
      const Color(0xFFFEE2E2),
      const Color(0xFF991B1B),
      border: const Color(0xFFFECACA),
      radius: 6,
      leading: icon(Icons.pending_outlined, const Color(0xFF991B1B)),
    );
  }
  if (a.balanceDue <= 0) {
    return _pill(
      'Pagado',
      _tertiaryFixed,
      const Color(0xFF151F03),
      radius: 6,
      leading: icon(Icons.check_circle_outline, const Color(0xFF151F03)),
    );
  }
  final pct = a.totalAmount <= 0 ? 0 : a.amountPaid / a.totalAmount;
  return pct >= 0.28 && pct <= 0.35
      ? _pill(
          'Anticipo registrado',
          const Color(0xFFFEF3C7),
          const Color(0xFF78350F),
          border: const Color(0xFFFDE68A),
          radius: 6,
          leading: icon(
            Icons.account_balance_wallet_outlined,
            const Color(0xFF78350F),
          ),
        )
      : _pill(
          'Pago parcial',
          const Color(0xFFF7E9EB),
          _primary,
          border: const Color(0xFFF2CED4),
          radius: 6,
          leading: icon(Icons.payments_outlined, _primary),
        );
}

// -------------------------------------------------------------
// REGISTRAR PAGO / ABONO
// -------------------------------------------------------------
class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.spa, required this.apt});

  final SpaDataService spa;
  final AppointmentModel apt;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final _amount = TextEditingController(
    text: moneyInput(widget.apt.balanceDue),
  );
  final _reference = TextEditingController();
  String _method = 'Tarjeta de débito';

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _submit() {
    final apt = widget.apt;
    final messenger = ScaffoldMessenger.of(context);
    // Formato mexicano: "1,250.50" se lee como 1250.5.
    final amount = parseMoney(_amount.text);
    if (amount <= 0) {
      messenger.showSnackBar(
        const SnackBar(content: Text('El monto debe ser superior a \$0')),
      );
      return;
    }
    if (amount > apt.balanceDue) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'El monto no puede superar el saldo pendiente de ${money.format(apt.balanceDue)}',
          ),
        ),
      );
      return;
    }
    final ref = _reference.text.trim();
    final rejected = widget.spa.registerPayment(
      appointmentId: apt.id,
      amount: amount,
      paymentMethod: _method,
      type: amount >= apt.balanceDue
          ? (apt.amountPaid <= 0 ? 'Pago Completo' : 'Saldo Restante')
          : (apt.amountPaid <= 0 ? 'Anticipo' : 'Abono'),
      notes: ref.isEmpty ? null : 'Comprobante: $ref',
    );
    if (rejected != null) {
      messenger.showSnackBar(SnackBar(content: Text(rejected)));
      return;
    }
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Pago de ${money.format(amount)} recibido para ${apt.clientName}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    return _Shell(
      icon: Icons.add_card,
      title: 'Registrar pago / Abono',
      subtitle: 'Abono o liquidación de la atención',
      body: [
        _infoBox([
          Text(
            '${apt.clientName} (${apt.clientPhone.isEmpty ? 'Sin teléfono' : apt.clientPhone})',
            style: _sans(12, color: _text, weight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '${apt.serviceName} (${apt.durationMinutes} min) • Especialista: ${apt.workerName}',
            style: _caption(),
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: _border),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text('Saldo pendiente:', style: _sans(13))),
              Text(
                money.format(apt.balanceDue),
                style: _sans(16, color: _primary, weight: FontWeight.w700),
              ),
            ],
          ),
        ]),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _label('Monto a abonar (MXN)')),
            InkWell(
              onTap: () =>
                  setState(() => _amount.text = moneyInput(apt.balanceDue)),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Liquidar saldo total',
                  style: _sans(11, color: _primary, weight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
        TextField(
          controller: _amount,
          keyboardType: TextInputType.number,
          style: _sans(16, color: _text, weight: FontWeight.w700),
          decoration: _deco(null),
        ),
        const SizedBox(height: 16),
        _label('Medio de pago'),
        DropdownButtonFormField<String>(
          initialValue: _method,
          isExpanded: true,
          decoration: _deco(null),
          style: _sans(13, color: _text),
          icon: const Icon(Icons.expand_more, size: 18, color: _textVariant),
          items: const [
            DropdownMenuItem(
              value: 'Tarjeta de débito',
              child: Text('Tarjeta de débito'),
            ),
            DropdownMenuItem(
              value: 'Tarjeta Crédito',
              child: Text('Tarjeta Crédito'),
            ),
            DropdownMenuItem(
              value: 'Transferencia',
              child: Text('Transferencia Bancaria'),
            ),
            DropdownMenuItem(
              value: 'Efectivo Caja',
              child: Text('Efectivo Caja'),
            ),
          ],
          onChanged: (v) => _method = v ?? _method,
        ),
        const SizedBox(height: 16),
        _label('Comprobante / Referencia (Opcional)'),
        TextField(
          controller: _reference,
          style: _sans(13, color: _text),
          decoration: _deco('Ej. folio 9910 o referencia SPEI'),
        ),
      ],
      footer: [
        _button('Cancelar', _high, _text, () => Navigator.of(context).pop()),
        _button('Confirmar pago', _primary, Colors.white, _submit),
      ],
    );
  }
}

// -------------------------------------------------------------
// REAGENDAR CITA
// -------------------------------------------------------------
class _RescheduleDialog extends StatefulWidget {
  const _RescheduleDialog({required this.spa, required this.apt});

  final SpaDataService spa;
  final AppointmentModel apt;

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  late DateTime _date;
  late TimeOfDay _time;
  late String _worker = widget.apt.workerName;

  DateTime get _today {
    final n = SpaClock.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    // El selector de fecha falla si la inicial queda antes de la mínima.
    final d = widget.apt.date;
    final day = DateTime(d.year, d.month, d.day);
    _date = day.isBefore(_today) ? _today : day;
    final m = SpaDataService.parseMinutes(widget.apt.time) ?? 600;
    _time = TimeOfDay(hour: m ~/ 60, minute: m % 60);
  }

  String get _timeText => hmOf(_time);

  /// Revisión del nuevo bloque: motivo del rechazo en `error`, o la cabina
  /// libre en `cabin` (se prefiere la que ya tenía).
  ({String? error, String? cabin}) get _slot => widget.spa.checkSlot(
    date: _date,
    time: _timeText,
    durationMinutes: widget.apt.durationMinutes,
    workerName: _worker,
    ignoreId: widget.apt.id,
    preferredCabin: widget.apt.cabinNumber,
  );

  void _confirm() {
    final apt = widget.apt;
    final messenger = ScaffoldMessenger.of(context);
    final slot = _slot;
    if (slot.error != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(slot.error!), backgroundColor: _red),
      );
      return;
    }
    widget.spa.rescheduleAppointment(
      apt.id,
      _date,
      _timeText,
      workerName: _worker,
      cabin: slot.cabin,
    );
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Cita de ${apt.clientName} reagendada con éxito para el ${_dateLabel(_date)} a las $_timeText hrs.',
        ),
      ),
    );
  }

  Widget _picker(String text, IconData icon, VoidCallback onTap) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _low,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: _sans(13, color: _text)),
          ),
          Icon(icon, size: 16, color: _textVariant),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    // Solo especialistas autorizadas para el servicio de la cita (la base
    // rechaza reasignarla a otra).
    final workers = widget.spa.workers
        .where(
          (w) =>
              w.name == apt.workerName ||
              (w.isActive &&
                  (w.specialties.contains(apt.serviceName) ||
                      w.specialties.contains(apt.serviceCategory))),
        )
        .toList();
    // Si la especialista de la cita ya no existe se ofrece igual: el
    // desplegable falla si su valor no está entre las opciones.
    final missingWorker = workers.every((w) => w.name != apt.workerName);
    final problem = _slot.error;

    return _Shell(
      icon: Icons.edit_calendar_outlined,
      title: 'Reagendar Cita',
      subtitle: 'Selecciona una nueva fecha y horario',
      body: [
        _infoBox([
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      apt.clientName,
                      style: _sans(13, color: _text, weight: FontWeight.w700),
                    ),
                    Text(apt.clientPhone, style: _caption()),
                  ],
                ),
              ),
              _pill(
                '${apt.durationMinutes} min',
                _tertiaryFixed,
                const Color(0xFF283618),
                leading: const Icon(
                  Icons.schedule,
                  size: 13,
                  color: Color(0xFF283618),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: _border),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              text: 'Servicio: ',
              style: _sans(12, color: _text, weight: FontWeight.w600),
              children: [
                TextSpan(
                  text: '${apt.serviceName} (${apt.durationMinutes} min)',
                  style: _sans(12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              text: 'Horario actual: ',
              style: _sans(12, color: _text, weight: FontWeight.w600),
              children: [
                TextSpan(
                  text:
                      '${_dateLabel(apt.date)}, ${timeRange(apt.time, apt.durationMinutes)}',
                  style: _sans(12),
                ),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 16),
        _label('Especialista'),
        DropdownButtonFormField<String>(
          initialValue: _worker,
          isExpanded: true,
          decoration: _deco(null),
          style: _sans(13, color: _text),
          icon: const Icon(Icons.expand_more, size: 18, color: _textVariant),
          items: [
            if (missingWorker)
              DropdownMenuItem(
                value: apt.workerName,
                child: Text(apt.workerName, overflow: TextOverflow.ellipsis),
              ),
            for (final w in workers)
              DropdownMenuItem(
                value: w.name,
                child: Text(
                  '${w.name} (${w.roleName})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => _worker = v ?? _worker),
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('Nueva Fecha *'),
                  _picker(
                    DateFormat('dd/MM/yyyy').format(_date),
                    Icons.calendar_today,
                    () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: _today,
                        lastDate: laterDate(
                          _date,
                          DateUtils.addDaysToDate(_today, 180),
                        ),
                      );
                      if (picked != null) setState(() => _date = picked);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _label('Nueva Hora Inicio *'),
                  _picker(_timeText, Icons.schedule, () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _time,
                    );
                    if (picked != null) setState(() => _time = picked);
                  }),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _infoBox([
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Nuevo bloque propuesto', style: _caption()),
                    Text(
                      timeRange(_timeText, apt.durationMinutes),
                      style: _sans(15, color: _text, weight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              Icon(
                problem == null
                    ? Icons.check_circle_outline
                    : Icons.error_outline,
                size: 16,
                color: problem == null ? _tertiary : _red,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  problem ?? 'Horario disponible',
                  textAlign: TextAlign.right,
                  style: _sans(
                    11,
                    color: problem == null ? _tertiary : _red,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ]),
      ],
      footer: [
        _button('Cancelar', _high, _text, () => Navigator.of(context).pop()),
        _button('Confirmar nueva fecha', _primary, Colors.white, _confirm),
      ],
    );
  }
}

// -------------------------------------------------------------
// CANCELAR CITA
// -------------------------------------------------------------
class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.spa, required this.apt});

  final SpaDataService spa;
  final AppointmentModel apt;

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  static const _reasons = [
    (
      'Solicitud del cliente con anticipación',
      'Solicitud del cliente con anticipación',
    ),
    ('Inasistencia / No show', 'Inasistencia / No show'),
    ('Emergencia médica de la especialista', 'Emergencia de especialista'),
    ('Reagendamiento para otra semana', 'Reagendamiento para otra fecha'),
    ('Otro motivo administrativo', 'Otro motivo administrativo'),
  ];
  String _reason = _reasons.first.$1;

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    Widget line(String label, String value, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Text.rich(
        TextSpan(
          text: '$label ',
          style: _sans(11, weight: FontWeight.w500, spacing: 0.3),
          children: [
            TextSpan(
              text: value,
              style: _sans(
                11,
                color: _text,
                weight: bold ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 448),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Icon(
                    Icons.event_busy_outlined,
                    size: 24,
                    color: _red,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Cancelar cita de atención',
                style: _sans(15, color: _text, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Esta acción liberará el horario de la especialista en la agenda del spa, conservando el registro con estado cancelada para auditoría.',
                style: _sans(13),
              ),
              const SizedBox(height: 14),
              _infoBox([
                line('Cliente:', apt.clientName, bold: true),
                line('Servicio:', apt.serviceName),
                line(
                  'Horario:',
                  '${_dateLabel(apt.date)}, ${timeRange(apt.time, apt.durationMinutes)} (Esp: ${apt.workerName})',
                ),
                if (apt.amountPaid > 0)
                  line(
                    'Abonado:',
                    '${money.format(apt.amountPaid)} (la devolución se gestiona aparte)',
                  ),
              ]),
              const SizedBox(height: 14),
              _label('Motivo de cancelación'),
              DropdownButtonFormField<String>(
                initialValue: _reason,
                isExpanded: true,
                decoration: _deco(null),
                style: _sans(13, color: _text),
                icon: const Icon(
                  Icons.expand_more,
                  size: 18,
                  color: _textVariant,
                ),
                items: [
                  for (final r in _reasons)
                    DropdownMenuItem(value: r.$1, child: Text(r.$2)),
                ],
                onChanged: (v) => _reason = v ?? _reason,
              ),
              const SizedBox(height: 16),
              const Divider(height: 1, color: _border),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                runSpacing: 8,
                children: [
                  _button(
                    'Descartar',
                    _high,
                    _text,
                    () => Navigator.of(context).pop(),
                  ),
                  _button('Confirmar cancelación', _red, Colors.white, () {
                    final messenger = ScaffoldMessenger.of(context);
                    widget.spa.cancelAppointment(apt.id, _reason);
                    Navigator.of(context).pop();
                    messenger.showSnackBar(
                      SnackBar(
                        content: Text(
                          'Cita de ${apt.clientName} cancelada. Horario liberado en agenda.',
                        ),
                      ),
                    );
                  }),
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
// DETALLES DE LA CITA
// -------------------------------------------------------------
class _DetailDialog extends StatelessWidget {
  const _DetailDialog({required this.spa, required this.aptId});

  final SpaDataService spa;
  final String aptId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Se reconstruye al validar un cobro o registrar un reembolso.
    listenable: spa,
    builder: (context, _) {
      final apt = spa.appointments.where((a) => a.id == aptId).firstOrNull;
      if (apt == null) {
        return _Shell(
          icon: Icons.receipt_long_outlined,
          title: 'Cita no disponible',
          subtitle: 'Se eliminó o ya no tienes acceso a ella.',
          body: const [],
          footer: [
            _button(
              'Cerrar',
              _primary,
              Colors.white,
              () => Navigator.of(context).pop(),
            ),
          ],
        );
      }
      return _content(context, apt);
    },
  );

  Widget _content(BuildContext context, AppointmentModel apt) {
    final admin = spa.adminSession;
    void notify(String? error, String ok) =>
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error ?? ok),
            backgroundColor: error == null ? null : _red,
          ),
        );
    Widget block(String label, Widget child) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _low,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: _caption()),
          const SizedBox(height: 4),
          child,
        ],
      ),
    );
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
    Widget value(String t) => Text(
      t,
      style: _sans(13, color: _text, weight: FontWeight.w600),
    );
    Widget moneyRow(
      String label,
      double v,
      Color color, {
      bool strong = false,
    }) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: _sans(
                13,
                color: strong ? _text : _textVariant,
                weight: strong ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          Text(
            money.format(v),
            style: _sans(
              strong ? 15 : 13,
              color: color,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );

    return _Shell(
      icon: Icons.receipt_long_outlined,
      iconFilled: false,
      maxWidth: 512,
      title: 'Cita • ${apt.clientName}',
      subtitle: 'Expediente consolidado de atención',
      body: [
        pair(
          block(
            'Cliente',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                value(apt.clientName),
                Text(
                  apt.clientPhone.isEmpty ? 'Sin teléfono' : apt.clientPhone,
                  style: _caption(),
                ),
              ],
            ),
          ),
          block(
            'Especialista',
            Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: _primary,
                  child: Text(
                    initials(apt.workerName),
                    style: _sans(
                      9,
                      color: Colors.white,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: value(apt.workerName)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        pair(
          block(
            'Servicio Agendado',
            value('${apt.serviceName} (${apt.durationMinutes} min)'),
          ),
          block(
            'Fecha y Horario',
            value(
              '${_dateLabel(apt.date)} • ${timeRange(apt.time, apt.durationMinutes)}',
            ),
          ),
        ),
        const SizedBox(height: 12),
        pair(
          block(
            'Estado de Atención',
            Align(
              alignment: Alignment.centerLeft,
              child: _statusPill(apt.status),
            ),
          ),
          block(
            'Estado de Pago',
            Align(alignment: Alignment.centerLeft, child: _paymentPill(apt)),
          ),
        ),
        const SizedBox(height: 12),
        block(
          'Liquidación Financiera',
          Column(
            children: [
              moneyRow('Precio Total Servicio:', apt.totalAmount, _text),
              moneyRow(
                'Total efectivamente pagado:',
                apt.amountPaid,
                _tertiary,
              ),
              const Divider(height: 12, color: _border),
              moneyRow(
                'Saldo por Liquidar:',
                apt.balanceDue,
                _primary,
                strong: true,
              ),
              for (final p in apt.payments)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${DateFormat('dd/MM/yyyy').format(p.date)} • ${p.type} (${p.paymentMethod}) • ${p.receiptNumber}',
                          style: _caption(),
                        ),
                      ),
                      if (p.pendingValidation) ...[
                        _pendingCashPill(),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        '${p.isRefund ? '−' : '+'}${money.format(p.amount)}',
                        style: _caption(color: p.isRefund ? _red : _tertiary),
                      ),
                    ],
                  ),
                ),
              // La administración confirma el efectivo que cobró la
              // especialista (o lo rechaza si no llegó a caja).
              for (final p in apt.payments.where((p) => p.pendingValidation))
                if (admin)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      children: [
                        _button(
                          'Rechazar ${money.format(p.amount)}',
                          const Color(0xFFFEE2E2),
                          _red,
                          () => notify(
                            spa.resolveCashPayment(p.id, approve: false),
                            'Cobro rechazado: la cita vuelve a tener ese saldo.',
                          ),
                        ),
                        _button(
                          'Confirmar efectivo recibido',
                          _tertiaryFixed,
                          _tertiary,
                          () => notify(
                            spa.resolveCashPayment(p.id, approve: true),
                            'Cobro confirmado.',
                          ),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
        if (apt.packageId != null) ...[
          const SizedBox(height: 12),
          block(
            'Paquete',
            Text(
              'Esta cita usa una sesión del paquete '
              '${spa.packages.where((p) => p.id == apt.packageId).firstOrNull?.name ?? 'del cliente'}.',
              style: _sans(13, color: _text),
            ),
          ),
        ],
        const SizedBox(height: 12),
        block(
          'Notas Administrativas',
          Text(
            apt.notes.isEmpty ? 'Sin notas especiales registradas.' : apt.notes,
            style: _sans(13, color: _text),
          ),
        ),
        if (apt.cancellationReason != null) ...[
          const SizedBox(height: 12),
          block(
            'Motivo de cancelación',
            Text(apt.cancellationReason!, style: _sans(13, color: _red)),
          ),
        ],
      ],
      footer: [
        if (admin && apt.amountPaid > 0)
          _button(
            'Registrar reembolso',
            const Color(0xFFFEE2E2),
            _red,
            () => AppointmentModals.showRefundDialog(context, spa, apt),
          ),
        // Vista previa del comprobante (todavía no se imprime).
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => AppointmentModals.showReceipt(context, apt),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.print_outlined, size: 16, color: _textVariant),
                const SizedBox(width: 6),
                Text(
                  'Imprimir comprobante',
                  style: _sans(11, weight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ),
        _button(
          'Cerrar',
          _primary,
          Colors.white,
          () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

// -------------------------------------------------------------
// COBRO POR VALIDAR
// -------------------------------------------------------------

/// Insignia del efectivo que cobró una especialista y la administración aún
/// no confirma.
Widget _pendingCashPill() => Tooltip(
  message:
      'Efectivo cobrado por la especialista: la administración debe '
      'confirmar que llegó a caja.',
  child: _pill(
    'Por validar',
    const Color(0xFFFEF3C7),
    const Color(0xFF78350F),
    border: const Color(0xFFFDE68A),
    radius: 6,
    leading: const Icon(
      Icons.hourglass_top_rounded,
      size: 13,
      color: Color(0xFF78350F),
    ),
  ),
);

// -------------------------------------------------------------
// REEMBOLSO
// -------------------------------------------------------------
class _RefundDialog extends StatefulWidget {
  const _RefundDialog({required this.spa, required this.apt});

  final SpaDataService spa;
  final AppointmentModel apt;

  @override
  State<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<_RefundDialog> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  String _method = 'Efectivo Caja';
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = parseMoney(_amount.text);
    if (_reason.text.trim().isEmpty) {
      setState(() => _error = 'Escribe el motivo del reembolso.');
      return;
    }
    final error = widget.spa.registerRefund(
      appointmentId: widget.apt.id,
      amount: amount,
      paymentMethod: _method,
      notes: 'Motivo: ${_reason.text.trim()}',
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Reembolso de ${money.format(amount)} registrado para '
          '${widget.apt.clientName}.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    return _Shell(
      icon: Icons.undo_rounded,
      title: 'Registrar reembolso',
      subtitle: 'Devolución de dinero a ${apt.clientName}',
      body: [
        _infoBox([
          Row(
            children: [
              Expanded(child: Text('Cobrado en esta cita:', style: _sans(13))),
              Text(
                money.format(apt.amountPaid),
                style: _sans(16, color: _primary, weight: FontWeight.w700),
              ),
            ],
          ),
        ]),
        const SizedBox(height: 16),
        _label('Monto a devolver (MXN)'),
        TextField(
          controller: _amount,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: _sans(16, color: _text, weight: FontWeight.w700),
          decoration: _deco('0.00'),
        ),
        const SizedBox(height: 16),
        _label('Medio de devolución'),
        DropdownButtonFormField<String>(
          initialValue: _method,
          isExpanded: true,
          decoration: _deco(null),
          style: _sans(13, color: _text),
          items: const [
            DropdownMenuItem(value: 'Efectivo Caja', child: Text('Efectivo')),
            DropdownMenuItem(
              value: 'Transferencia',
              child: Text('Transferencia Bancaria'),
            ),
            DropdownMenuItem(
              value: 'Tarjeta de débito',
              child: Text('Tarjeta (contracargo)'),
            ),
          ],
          onChanged: (v) => _method = v ?? _method,
        ),
        const SizedBox(height: 16),
        _label('Motivo *'),
        TextField(
          controller: _reason,
          style: _sans(13, color: _text),
          decoration: _deco('Ej. cancelación con anticipo pagado'),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: _sans(12, color: _red)),
        ],
      ],
      footer: [
        _button('Cancelar', _high, _text, () => Navigator.of(context).pop()),
        _button('Registrar reembolso', _red, Colors.white, _submit),
      ],
    );
  }
}

// -------------------------------------------------------------
// COMPROBANTE (vista previa; todavía no se imprime)
// -------------------------------------------------------------
class _ReceiptDialog extends StatelessWidget {
  const _ReceiptDialog({required this.apt});

  final AppointmentModel apt;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {bool strong = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: _sans(12, color: strong ? _text : _textVariant),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: _sans(
                strong ? 14 : 12,
                color: _text,
                weight: strong ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
    final now = SpaClock.now();
    return _Shell(
      icon: Icons.receipt_long_outlined,
      iconFilled: false,
      maxWidth: 400,
      title: 'Comprobante de atención',
      subtitle: 'Vista previa • la impresión aún no está disponible',
      body: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Luna Spa',
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: _primary,
                ),
              ),
              Text(
                'Comprobante de atención',
                textAlign: TextAlign.center,
                style: _sans(12),
              ),
              Text(
                'Emitido: ${DateFormat('dd/MM/yyyy HH:mm').format(now)}',
                textAlign: TextAlign.center,
                style: _sans(11),
              ),
              const Divider(height: 24, color: _border),
              row('Cliente', apt.clientName),
              row('Servicio', apt.serviceName),
              row('Especialista', apt.workerName),
              row(
                'Fecha',
                '${_dateLabel(apt.date)} • '
                    '${timeRange(apt.time, apt.durationMinutes)}',
              ),
              row('Estado', apt.status),
              const Divider(height: 20, color: _border),
              for (final p in apt.payments)
                row(
                  '${DateFormat('dd/MM').format(p.date)} ${p.type} '
                      '(${p.paymentMethod})'
                      '${p.pendingValidation ? ' • por validar' : ''}',
                  '${p.isRefund ? '−' : ''}${money.format(p.amount)}',
                ),
              if (apt.payments.isEmpty) row('Pagos', 'Sin pagos registrados'),
              const Divider(height: 20, color: _border),
              row('Total del servicio', money.format(apt.totalAmount)),
              row('Pagado', money.format(apt.amountPaid)),
              row('Saldo', money.format(apt.balanceDue), strong: true),
              const SizedBox(height: 14),
              Text(
                'Gracias por su visita.',
                textAlign: TextAlign.center,
                style: _sans(12, color: _text),
              ),
            ],
          ),
        ),
      ],
      footer: [
        _button(
          'Cerrar',
          _primary,
          Colors.white,
          () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
