import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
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
  ) => _show(context, _DetailDialog(apt: appointment));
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
  fontSize: size,
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  decoration: decoration,
);

TextStyle _caption({Color color = _textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);

final _money = NumberFormat(r'$#,##0', 'es');

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String _dateLabel(DateTime d) =>
    '${d.day} ${_cap(DateFormat('MMM', 'es_ES').format(d).replaceAll('.', ''))} ${d.year}';

String _hm(int minutes) =>
    '${((minutes ~/ 60) % 24).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

String _block(String start, int duration) =>
    '$start - ${_hm((SpaDataService.parseMinutes(start) ?? 0) + duration)}';

String _initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => p[0].toUpperCase())
    .join();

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

Widget _button(String label, Color bg, Color fg, VoidCallback onTap) => Material(
  color: bg,
  borderRadius: BorderRadius.circular(8),
  child: InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(label, style: _sans(12, color: fg, weight: FontWeight.w600)),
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
    text: widget.apt.balanceDue.toStringAsFixed(0),
  );
  final _reference = TextEditingController();
  String _method = 'POS Redelcom (Débito)';

  @override
  void dispose() {
    _amount.dispose();
    _reference.dispose();
    super.dispose();
  }

  void _submit() {
    final apt = widget.apt;
    final messenger = ScaffoldMessenger.of(context);
    // En Chile se escribe "45.000": se dejan solo los dígitos.
    final amount =
        double.tryParse(_amount.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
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
            'El monto no puede superar el saldo pendiente de ${_money.format(apt.balanceDue)}',
          ),
        ),
      );
      return;
    }
    final ref = _reference.text.trim();
    widget.spa.registerPayment(
      appointmentId: apt.id,
      amount: amount,
      paymentMethod: _method,
      type: amount >= apt.balanceDue
          ? (apt.amountPaid <= 0 ? 'Pago Completo' : 'Saldo Restante')
          : (apt.amountPaid <= 0 ? 'Anticipo' : 'Abono'),
      notes: ref.isEmpty ? null : 'Comprobante: $ref',
    );
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Pago de ${_money.format(amount)} recibido para ${apt.clientName}.',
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
                _money.format(apt.balanceDue),
                style: _sans(16, color: _primary, weight: FontWeight.w700),
              ),
            ],
          ),
        ]),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _label('Monto a abonar (\$ CLP)')),
            InkWell(
              onTap: () => setState(
                () => _amount.text = apt.balanceDue.toStringAsFixed(0),
              ),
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
              value: 'POS Redelcom (Débito)',
              child: Text('Tarjeta Débito (POS Redelcom)'),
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
          decoration: _deco('Ej. Voucher #9910 o Transferencia Banco Chile'),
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
  static const _cabins = ['Cabina 1', 'Cabina 2', 'Cabina 3 - Suite'];

  late DateTime _date;
  late TimeOfDay _time;
  late String _worker = widget.apt.workerName;

  DateTime get _today {
    final n = DateTime.now();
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

  String get _timeText => _hm(_time.hour * 60 + _time.minute);

  /// Cabina libre para el nuevo bloque (se prefiere la que ya tenía).
  String? get _freeCabin {
    final apt = widget.apt;
    return [apt.cabinNumber, ..._cabins]
        .where(
          (c) =>
              widget.spa.findScheduleConflict(
                date: _date,
                time: _timeText,
                durationMinutes: apt.durationMinutes,
                workerName: '',
                cabin: c,
                ignoreId: apt.id,
              ) ==
              null,
        )
        .firstOrNull;
  }

  /// Motivo por el que el nuevo bloque no sirve, o null si está disponible.
  String? get _problem {
    final apt = widget.apt;
    final spa = widget.spa;
    final problem = spa.scheduleProblem(
      date: _date,
      time: _timeText,
      durationMinutes: apt.durationMinutes,
      workerName: _worker,
    );
    if (problem != null) return problem;
    final clash = spa.findScheduleConflict(
      date: _date,
      time: _timeText,
      durationMinutes: apt.durationMinutes,
      workerName: _worker,
      ignoreId: apt.id,
    );
    if (clash != null) {
      return '$_worker ya tiene la cita de ${clash.clientName} a las ${clash.time}.';
    }
    if (_freeCabin == null) return 'No hay cabinas disponibles en ese horario.';
    return null;
  }

  void _confirm() {
    final apt = widget.apt;
    final messenger = ScaffoldMessenger.of(context);
    final problem = _problem;
    if (problem != null) {
      messenger.showSnackBar(
        SnackBar(content: Text(problem), backgroundColor: _red),
      );
      return;
    }
    widget.spa.rescheduleAppointment(
      apt.id,
      _date,
      _timeText,
      workerName: _worker,
      cabin: _freeCabin,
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
          Expanded(child: Text(text, style: _sans(13, color: _text))),
          Icon(icon, size: 16, color: _textVariant),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    final workers = widget.spa.workers
        .where((w) => w.status == 'Activo' || w.name == apt.workerName)
        .toList();
    final problem = _problem;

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
                      '${_dateLabel(apt.date)}, ${_block(apt.time, apt.durationMinutes)}',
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
                        lastDate: _today.add(const Duration(days: 180)),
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
                      _block(_timeText, apt.durationMinutes),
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
    ('Solicitud del cliente con anticipación', 'Solicitud del cliente con anticipación'),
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
                  '${_dateLabel(apt.date)}, ${_block(apt.time, apt.durationMinutes)} (Esp: ${apt.workerName})',
                ),
                if (apt.amountPaid > 0)
                  line(
                    'Abonado:',
                    '${_money.format(apt.amountPaid)} (la devolución se gestiona aparte)',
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
  const _DetailDialog({required this.apt});

  final AppointmentModel apt;

  @override
  Widget build(BuildContext context) {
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
    Widget value(String t) =>
        Text(t, style: _sans(13, color: _text, weight: FontWeight.w600));
    Widget money(String label, double v, Color color, {bool strong = false}) =>
        Padding(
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
                _money.format(v),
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
                    _initials(apt.workerName),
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
              '${_dateLabel(apt.date)} • ${_block(apt.time, apt.durationMinutes)}',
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
              money('Precio Total Servicio:', apt.totalAmount, _text),
              money('Total efectivamente pagado:', apt.amountPaid, _tertiary),
              const Divider(height: 12, color: _border),
              money(
                'Saldo por Liquidar:',
                apt.balanceDue,
                _primary,
                strong: true,
              ),
              for (final p in apt.payments)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${DateFormat('dd/MM/yyyy').format(p.date)} • ${p.type} (${p.paymentMethod}) • ${p.receiptNumber}',
                          style: _caption(),
                        ),
                      ),
                      Text(
                        '+${_money.format(p.amount)}',
                        style: _caption(color: _tertiary),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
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
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Enviando comprobante de atención a la impresora térmica de recepción...',
              ),
            ),
          ),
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
        _button('Cerrar', _primary, Colors.white, () => Navigator.of(context).pop()),
      ],
    );
  }
}
