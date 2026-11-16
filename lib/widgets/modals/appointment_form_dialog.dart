import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../models/appointment_model.dart';
import '../../models/client_model.dart';
import '../../models/service_model.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';

/// Formulario "Nueva cita de atención" / "Editar cita" del diseño Stitch
/// aprobado (pantalla Gestión de Citas).
void showAppointmentFormDialog(
  BuildContext context,
  SpaDataService spa, {
  AppointmentModel? editing,
  ClientModel? preselectedClient,
}) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.4),
    builder: (_) => _AppointmentFormDialog(
      spa: spa,
      editing: editing,
      preselectedClient: preselectedClient,
    ),
  );
}

const _border = Color(0xFFEAE2E1);
const _low = Color(0xFFEDF4FF);
const _container = Color(0xFFE3EFFF);
const _high = Color(0xFFDCEAFB);
const _primary = Color(0xFF8B4850);
const _text = Color(0xFF0F1D29);
const _textVariant = Color(0xFF534344);
const _cabins = ['Cabina 1', 'Cabina 2', 'Cabina 3 - Suite'];

TextStyle _sans(
  double size, {
  Color color = _textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
}) => GoogleFonts.plusJakartaSans(
  fontSize: size,
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
);

final _money = NumberFormat(r'$#,##0', 'es');

class _AppointmentFormDialog extends StatefulWidget {
  const _AppointmentFormDialog({
    required this.spa,
    this.editing,
    this.preselectedClient,
  });

  final SpaDataService spa;
  final AppointmentModel? editing;
  final ClientModel? preselectedClient;

  @override
  State<_AppointmentFormDialog> createState() => _AppointmentFormDialogState();
}

class _AppointmentFormDialogState extends State<_AppointmentFormDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _deposit = TextEditingController();
  final _reference = TextEditingController();
  final _notes = TextEditingController();

  bool _newClient = false;
  ClientModel? _client;
  ServiceModel? _service;
  WorkerModel? _worker;
  late DateTime _date;
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);
  String _status = 'Confirmada';
  bool _depositReceived = true;
  String _method = 'Transferencia';

  bool get _isEdit => widget.editing != null;

  List<ServiceModel> get _services {
    final list = widget.spa.services.where((s) => s.isActive).toList();
    final e = widget.editing;
    // Al editar se conserva el servicio de la cita aunque ya no esté activo.
    if (e != null && list.every((s) => s.name != e.serviceName)) {
      list.insert(
        0,
        ServiceModel(
          id: 'srv-actual',
          name: e.serviceName,
          category: e.serviceCategory,
          description: '',
          durationMinutes: e.durationMinutes,
          price: e.totalAmount,
        ),
      );
    }
    return list;
  }

  /// Especialistas activos; si alguno está autorizado para el servicio
  /// elegido (por nombre o por categoría), solo se ofrecen los autorizados.
  List<WorkerModel> get _workers {
    final e = widget.editing;
    final active = widget.spa.workers
        .where((w) => w.status == 'Activo' || w.name == e?.workerName)
        .toList();
    final s = _service;
    if (s == null) return active;
    final authorized = active
        .where(
          (w) =>
              w.name == e?.workerName ||
              w.specialties.contains(s.name) ||
              w.specialties.contains(s.category),
        )
        .toList();
    return authorized.isEmpty ? active : authorized;
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day);
    final e = widget.editing;
    final services = _services;
    final workers = _workers;
    if (e != null) {
      _date = e.date;
      final m = SpaDataService.parseMinutes(e.time) ?? 600;
      _time = TimeOfDay(hour: m ~/ 60, minute: m % 60);
      _status = e.status;
      _notes.text = e.notes;
      _service = services.where((s) => s.name == e.serviceName).firstOrNull;
      _worker = workers.where((w) => w.name == e.workerName).firstOrNull;
      _client = widget.spa.clients
          .where((c) => c.name == e.clientName)
          .firstOrNull;
    } else {
      _client = widget.preselectedClient;
      _service = services.firstOrNull;
      _worker = _workers.firstOrNull;
      _resetDeposit();
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _deposit, _reference, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _price => _service?.price ?? 0;

  /// "19.500" se lee como 19500.
  double get _depositValue =>
      double.tryParse(_deposit.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  void _resetDeposit() =>
      _deposit.text = (_price * 0.30).round().toString();

  String get _timeText =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  String get _endText {
    final end = _time.hour * 60 + _time.minute + (_service?.durationMinutes ?? 0);
    return '${((end ~/ 60) % 24).toString().padLeft(2, '0')}:${(end % 60).toString().padLeft(2, '0')}';
  }

  void _error(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: const Color(0xFFBA1A1A)),
  );

  void _save() {
    final spa = widget.spa;
    final e = widget.editing;
    final service = _service;
    final worker = _worker;
    if (service == null || worker == null) {
      _error('Selecciona el servicio y la especialista.');
      return;
    }

    // Cliente: existente o nuevo.
    String clientName, clientPhone, clientEmail, clientAvatar;
    ClientModel? created;
    if (_isEdit && _client == null) {
      clientName = e!.clientName;
      clientPhone = e.clientPhone;
      clientEmail = e.clientEmail;
      clientAvatar = e.clientAvatar;
    } else if (_newClient) {
      if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
        _error('Por favor ingresa nombre y teléfono del nuevo cliente.');
        return;
      }
      created = ClientModel(
        id: 'c-${DateTime.now().millisecondsSinceEpoch}',
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        avatarUrl:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120',
        status: 'Activa',
        totalVisits: 0,
        lastVisit: DateTime.now(),
      );
      clientName = created.name;
      clientPhone = created.phone;
      clientEmail = created.email;
      clientAvatar = created.avatarUrl;
    } else {
      final c = _client;
      if (c == null) {
        _error('Por favor selecciona un cliente de la lista.');
        return;
      }
      clientName = c.name;
      clientPhone = c.phone;
      clientEmail = c.email;
      clientAvatar = c.avatarUrl;
    }

    final total = service.price;
    final paid = e?.amountPaid ?? 0;
    final deposit = _isEdit ? 0.0 : _depositValue;
    if (deposit > total) {
      _error('El anticipo no puede superar el precio total del servicio.');
      return;
    }
    final paidAfter = _isEdit
        ? paid
        : (_depositReceived ? deposit : 0.0);
    if (_status == 'Finalizada' && total - paidAfter > 0) {
      _error(
        'No se puede finalizar una cita con saldo pendiente. Liquidar el total primero o cambiar de estado.',
      );
      return;
    }

    // Horario: solo se valida si la cita queda vigente y cambió de bloque.
    final scheduleChanged =
        e == null ||
        e.time != _timeText ||
        e.date.year != _date.year ||
        e.date.month != _date.month ||
        e.date.day != _date.day ||
        e.workerName != worker.name ||
        e.durationMinutes != service.durationMinutes;
    var cabin = e?.cabinNumber ?? _cabins.first;
    final active = _status != 'Cancelada' && _status != 'Finalizada';
    if (active && scheduleChanged) {
      final problem = spa.scheduleProblem(
        date: _date,
        time: _timeText,
        durationMinutes: service.durationMinutes,
        workerName: worker.name,
      );
      if (problem != null) {
        _error(problem);
        return;
      }
      final clash = spa.findScheduleConflict(
        date: _date,
        time: _timeText,
        durationMinutes: service.durationMinutes,
        workerName: worker.name,
        ignoreId: e?.id,
      );
      if (clash != null) {
        _error(
          '${worker.name} ya tiene una cita a las ${clash.time} (${clash.clientName}). Elige otro horario.',
        );
        return;
      }
      // El diseño no pide cabina: se asigna la primera libre en ese bloque.
      final free = [if (e != null) e.cabinNumber, ..._cabins].where(
        (c) =>
            spa.findScheduleConflict(
              date: _date,
              time: _timeText,
              durationMinutes: service.durationMinutes,
              workerName: '',
              cabin: c,
              ignoreId: e?.id,
            ) ==
            null,
      );
      if (free.isEmpty) {
        _error('No hay cabinas disponibles en ese horario. Elige otro.');
        return;
      }
      cabin = free.first;
    }

    if (created != null) spa.addClient(created);
    final notes = _notes.text.trim();
    final messenger = ScaffoldMessenger.of(context);

    if (e != null) {
      spa.updateAppointment(
        e.copyWith(
          clientName: clientName,
          clientPhone: clientPhone,
          clientEmail: clientEmail,
          clientAvatar: clientAvatar,
          serviceName: service.name,
          serviceCategory: service.category,
          durationMinutes: service.durationMinutes,
          totalAmount: total,
          amountPaid: paid > total ? total : paid,
          workerName: worker.name,
          workerAvatar: worker.avatarUrl,
          date: DateTime(_date.year, _date.month, _date.day),
          time: _timeText,
          status: _status,
          cabinNumber: cabin,
          notes: notes,
        ),
      );
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text('Cita de $clientName actualizada exitosamente.')),
      );
      return;
    }

    final apt = AppointmentModel(
      id: 'apt-${DateTime.now().millisecondsSinceEpoch}',
      clientName: clientName,
      clientPhone: clientPhone,
      clientEmail: clientEmail,
      clientAvatar: clientAvatar,
      serviceName: service.name,
      serviceCategory: service.category,
      durationMinutes: service.durationMinutes,
      totalAmount: total,
      workerName: worker.name,
      workerAvatar: worker.avatarUrl,
      date: DateTime(_date.year, _date.month, _date.day),
      time: _timeText,
      status: _status,
      amountPaid: 0,
      cabinNumber: cabin,
      notes: notes,
    );
    spa.addAppointment(apt);
    if (_depositReceived && deposit > 0) {
      final ref = _reference.text.trim();
      spa.registerPayment(
        appointmentId: apt.id,
        amount: deposit,
        paymentMethod: _method,
        type: deposit >= total ? 'Pago Completo' : 'Anticipo',
        notes: ref.isEmpty ? null : 'Comprobante: $ref',
      );
    }
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Cita de $clientName agendada para el ${DateFormat('dd/MM/yyyy').format(_date)}.',
        ),
      ),
    );
  }

  // ---- Piezas de interfaz -------------------------------------------------

  InputDecoration _deco(String? hint, {Color fill = _low}) => InputDecoration(
    hintText: hint,
    hintStyle: _sans(13),
    isDense: true,
    filled: true,
    fillColor: fill,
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

  Widget _label(String text, {double size = 11}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text,
      style: _sans(size, weight: FontWeight.w600, spacing: 0.3),
    ),
  );

  Widget _field(String label, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [_label(label), child],
  );

  Widget _select<T>({
    required T? value,
    required List<(T, String)> items,
    required ValueChanged<T?> onChanged,
    String? hint,
    Color fill = _low,
  }) => DropdownButtonFormField<T>(
    // La clave fuerza a reconstruir el campo cuando cambian las opciones o
    // el valor se ajusta desde el código.
    key: ValueKey('${items.length}-${identityHashCode(value)}'),
    initialValue: value,
    isExpanded: true,
    decoration: _deco(null, fill: fill),
    style: _sans(13, color: _text),
    hint: hint == null ? null : Text(hint, style: _sans(13)),
    icon: const Icon(Icons.expand_more, size: 18, color: _textVariant),
    items: [
      for (final i in items)
        DropdownMenuItem(
          value: i.$1,
          child: Text(i.$2, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );

  Widget _picker(String text, IconData icon, VoidCallback? onTap, {Color fill = _low}) =>
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(13, color: _text),
                ),
              ),
              Icon(icon, size: 16, color: _textVariant),
            ],
          ),
        ),
      );

  Widget _row(List<Widget> children) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) const SizedBox(width: 12),
        Expanded(child: children[i]),
      ],
    ],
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

  Widget _moneyBox(String label, Widget child) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _sans(10, weight: FontWeight.w600, spacing: 0.4)),
        const SizedBox(height: 4),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final services = _services;
    final workers = _workers;
    final e = widget.editing;
    final paid = e?.amountPaid ?? 0;
    final balance = _isEdit
        ? (_price - paid).clamp(0, _price).toDouble()
        : (_price - _depositValue).clamp(0, _price).toDouble();

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 672, maxHeight: 760),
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
                      color: _primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _isEdit ? Icons.edit_outlined : Icons.calendar_month,
                      size: 22,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isEdit ? 'Editar cita' : 'Nueva cita de atención',
                          style: _sans(
                            15,
                            color: _text,
                            weight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _isEdit
                              ? 'Modifica los datos de la atención'
                              : 'Completa los datos para agendar el servicio',
                          style: _sans(
                            10,
                            weight: FontWeight.w600,
                            spacing: 0.4,
                          ),
                        ),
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
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _low,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'CLIENTE',
                                  style: _sans(
                                    11,
                                    weight: FontWeight.w700,
                                    spacing: 0.8,
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: () =>
                                    setState(() => _newClient = !_newClient),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _newClient
                                          ? Icons.person_search_outlined
                                          : Icons.person_add_alt,
                                      size: 16,
                                      color: _primary,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _newClient
                                          ? 'Seleccionar cliente existente'
                                          : '+ Registrar nuevo cliente',
                                      style: _sans(
                                        11,
                                        color: _primary,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (!_newClient)
                            _select<ClientModel>(
                              value: _client,
                              fill: Colors.white,
                              hint: _isEdit && _client == null
                                  ? '${e!.clientName} — ${e.clientPhone}'
                                  : 'Selecciona un cliente frecuente...',
                              items: [
                                for (final c in widget.spa.clients)
                                  (c, '${c.name} — ${c.phone}'),
                              ],
                              onChanged: (v) => setState(() => _client = v),
                            )
                          else ...[
                            _row([
                              _field(
                                'Nombre Completo *',
                                TextField(
                                  controller: _name,
                                  style: _sans(13, color: _text),
                                  decoration: _deco(
                                    'Ej. Camila Valverde',
                                    fill: Colors.white,
                                  ),
                                ),
                              ),
                              _field(
                                'Teléfono *',
                                TextField(
                                  controller: _phone,
                                  style: _sans(13, color: _text),
                                  decoration: _deco(
                                    '+56 9 ...',
                                    fill: Colors.white,
                                  ),
                                ),
                              ),
                            ]),
                            const SizedBox(height: 10),
                            _field(
                              'Correo Electrónico',
                              TextField(
                                controller: _email,
                                style: _sans(13, color: _text),
                                decoration: _deco(
                                  'cliente@correo.cl',
                                  fill: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _row([
                      _field(
                        'Servicio *',
                        _select<ServiceModel>(
                          value: _service,
                          items: [
                            for (final s in services)
                              (
                                s,
                                '${s.name} (${s.durationMinutes} min) — ${_money.format(s.price)}',
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            _service = v;
                            if (!_isEdit) _resetDeposit();
                            // El especialista debe estar autorizado para el
                            // servicio recién elegido.
                            final allowed = _workers;
                            if (!allowed.contains(_worker)) {
                              _worker = allowed.firstOrNull;
                            }
                          }),
                        ),
                      ),
                      _field(
                        'Especialista asignada *',
                        _select<WorkerModel>(
                          value: _worker,
                          items: [
                            for (final w in workers)
                              (w, '${w.name} (${w.roleName})'),
                          ],
                          onChanged: (v) => setState(() => _worker = v),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    _row([
                      _field(
                        'Fecha *',
                        _picker(
                          DateFormat('dd/MM/yyyy').format(_date),
                          Icons.calendar_today,
                          () async {
                            final now = DateTime.now();
                            final today = DateTime(now.year, now.month, now.day);
                            final first = _date.isBefore(today) ? _date : today;
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: first,
                              lastDate: today.add(const Duration(days: 180)),
                            );
                            if (picked != null) setState(() => _date = picked);
                          },
                        ),
                      ),
                      _field(
                        'Hora Inicio *',
                        _picker(_timeText, Icons.schedule, () async {
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: _time,
                          );
                          if (picked != null) setState(() => _time = picked);
                        }),
                      ),
                      _field(
                        'Hora Término (Calculada)',
                        _picker(_endText, Icons.lock_clock, null, fill: _container),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    _field(
                      'Estado de Cita',
                      _select<String>(
                        value: _status,
                        items: const [
                          ('Confirmada', 'Confirmada'),
                          ('En curso', 'En curso'),
                          ('Pendiente', 'Pendiente'),
                          ('Finalizada', 'Finalizada (Requiere saldo \$0)'),
                          ('Cancelada', 'Cancelada'),
                        ],
                        onChanged: (v) =>
                            setState(() => _status = v ?? _status),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Nota: Sólo las citas con saldo pendiente \$0 pueden marcarse como Finalizada.',
                      style: _sans(10, weight: FontWeight.w600, spacing: 0.4),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _low.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'ESTRUCTURA FINANCIERA',
                                  style: _sans(
                                    11,
                                    weight: FontWeight.w700,
                                    spacing: 0.8,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDBE8BA),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'Anticipo sugerido: 30%',
                                  style: _sans(
                                    10,
                                    color: const Color(0xFF283618),
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _row([
                            _moneyBox(
                              'Precio total servicio',
                              Text(
                                _money.format(_price),
                                style: _sans(
                                  16,
                                  color: _text,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (_isEdit)
                              _moneyBox(
                                'Abonado a la fecha',
                                Text(
                                  _money.format(paid),
                                  style: _sans(
                                    16,
                                    color: const Color(0xFF55603C),
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              )
                            else
                              _moneyBox(
                                'Anticipo (\$)',
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    TextField(
                                      controller: _deposit,
                                      keyboardType: TextInputType.number,
                                      onChanged: (_) => setState(() {}),
                                      style: _sans(
                                        13,
                                        color: _text,
                                        weight: FontWeight.w600,
                                      ),
                                      decoration: _deco(null),
                                    ),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: InkWell(
                                        onTap: () => setState(_resetDeposit),
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'Recalcular 30%',
                                            style: _sans(
                                              10,
                                              color: _primary,
                                              weight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            _moneyBox(
                              'Saldo Pendiente',
                              Text(
                                _money.format(balance),
                                style: _sans(
                                  16,
                                  color: _primary,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ]),
                          if (!_isEdit) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Anticipo sugerido: 30 %. Puedes modificar el importe según lo acordado con el cliente (o fijar \$0 si no se ha recibido pago aún).',
                              style: _sans(
                                10,
                                weight: FontWeight.w600,
                                spacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Divider(height: 1, color: _border),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => setState(
                                () => _depositReceived = !_depositReceived,
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 32,
                                    child: Checkbox(
                                      value: _depositReceived,
                                      activeColor: _primary,
                                      onChanged: (v) => setState(
                                        () => _depositReceived = v ?? false,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Registrar anticipo como recibido ahora',
                                      style: _sans(
                                        13,
                                        color: _text,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_depositReceived) ...[
                              const SizedBox(height: 8),
                              _row([
                                _field(
                                  'Método de pago del anticipo',
                                  _select<String>(
                                    value: _method,
                                    fill: Colors.white,
                                    items: const [
                                      ('Transferencia', 'Transferencia Bancaria'),
                                      (
                                        'POS Redelcom (Débito)',
                                        'Tarjeta Débito (POS Redelcom)',
                                      ),
                                      ('Tarjeta Crédito', 'Tarjeta Crédito'),
                                      ('Efectivo Caja', 'Efectivo Caja'),
                                    ],
                                    onChanged: (v) =>
                                        setState(() => _method = v ?? _method),
                                  ),
                                ),
                                _field(
                                  'Comprobante / N° Transacción (Opcional)',
                                  TextField(
                                    controller: _reference,
                                    style: _sans(13, color: _text),
                                    decoration: _deco(
                                      'Ej. TRF-88192 o Voucher POS',
                                      fill: Colors.white,
                                    ),
                                  ),
                                ),
                              ]),
                            ],
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _field(
                      'Notas u Observaciones de la atención',
                      TextField(
                        controller: _notes,
                        maxLines: 2,
                        style: _sans(13, color: _text),
                        decoration: _deco(
                          'Alergias a aceites esenciales, preferencias de aromaterapia o puntualidad...',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _border)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _button(
                    'Cancelar',
                    _high,
                    _text,
                    () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  _button('Guardar cita', _primary, Colors.white, _save),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Nueva Cita para Cliente" (agendamiento rápido del diseño Stitch, pantalla
/// Clientes): cliente preseleccionado, servicio, fecha, hora y cabina con
/// especialista. La cita queda confirmada de inmediato.
void showQuickBookingDialog(
  BuildContext context,
  SpaDataService spa,
  ClientModel client,
) {
  showDialog<void>(
    context: context,
    barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
    builder: (_) => _QuickBookingDialog(spa: spa, client: client),
  );
}

class _QuickBookingDialog extends StatefulWidget {
  const _QuickBookingDialog({required this.spa, required this.client});

  final SpaDataService spa;
  final ClientModel client;

  @override
  State<_QuickBookingDialog> createState() => _QuickBookingDialogState();
}

class _QuickBookingDialogState extends State<_QuickBookingDialog> {
  ServiceModel? _service;
  late DateTime _date;
  TimeOfDay _time = const TimeOfDay(hour: 11, minute: 0);
  String? _workerName;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _date = DateTime(now.year, now.month, now.day + 1);
    _service = widget.spa.services.where((s) => s.isActive).firstOrNull;
    _workerName = _options.firstOrNull?.$1.name;
  }

  String get _timeText =>
      '${_time.hour.toString().padLeft(2, '0')}:${_time.minute.toString().padLeft(2, '0')}';

  /// Cabina libre en el bloque elegido (null si están todas ocupadas).
  String? get _freeCabin {
    final s = _service;
    if (s == null) return null;
    return _cabins
        .where(
          (c) =>
              widget.spa.findScheduleConflict(
                date: _date,
                time: _timeText,
                durationMinutes: s.durationMinutes,
                workerName: '',
                cabin: c,
              ) ==
              null,
        )
        .firstOrNull;
  }

  /// Especialistas activos autorizados para el servicio, con su cabina.
  List<(WorkerModel, String)> get _options {
    final s = _service;
    final active = widget.spa.workers.where((w) => w.status == 'Activo');
    final authorized = s == null
        ? active.toList()
        : active
              .where(
                (w) =>
                    w.specialties.contains(s.name) ||
                    w.specialties.contains(s.category),
              )
              .toList();
    final list = authorized.isEmpty ? active.toList() : authorized;
    final cabin = _freeCabin ?? _cabins.first;
    return [for (final w in list) (w, cabin)];
  }

  void _confirm() {
    final spa = widget.spa;
    final c = widget.client;
    final s = _service;
    final messenger = ScaffoldMessenger.of(context);
    void fail(String m) => messenger.showSnackBar(
      SnackBar(content: Text(m), backgroundColor: const Color(0xFFBA1A1A)),
    );
    final worker = spa.workers.where((w) => w.name == _workerName).firstOrNull;
    if (s == null || worker == null) {
      fail('Selecciona el servicio y el especialista.');
      return;
    }
    final problem = spa.scheduleProblem(
      date: _date,
      time: _timeText,
      durationMinutes: s.durationMinutes,
      workerName: worker.name,
    );
    if (problem != null) {
      fail(problem);
      return;
    }
    final clash = spa.findScheduleConflict(
      date: _date,
      time: _timeText,
      durationMinutes: s.durationMinutes,
      workerName: worker.name,
    );
    if (clash != null) {
      fail(
        '${worker.name} ya tiene una cita a las ${clash.time} (${clash.clientName}). Elige otro horario.',
      );
      return;
    }
    final cabin = _freeCabin;
    if (cabin == null) {
      fail('No hay cabinas disponibles en ese horario. Elige otro.');
      return;
    }
    spa.addAppointment(
      AppointmentModel(
        id: 'apt-${DateTime.now().millisecondsSinceEpoch}',
        clientName: c.name,
        clientPhone: c.phone,
        clientEmail: c.email,
        clientAvatar: c.avatarUrl,
        serviceName: s.name,
        serviceCategory: s.category,
        durationMinutes: s.durationMinutes,
        totalAmount: s.price,
        workerName: worker.name,
        workerAvatar: worker.avatarUrl,
        date: DateTime(_date.year, _date.month, _date.day),
        time: _timeText,
        status: 'Confirmada',
        amountPaid: 0,
        cabinNumber: cabin,
        notes: '',
      ),
    );
    Navigator.of(context).pop();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Cita agendada con éxito para ${c.name} el ${DateFormat('dd/MM/yyyy').format(_date)} a las $_timeText.',
        ),
      ),
    );
  }

  InputDecoration get _deco => InputDecoration(
    isDense: true,
    filled: true,
    fillColor: _low,
    hoverColor: Colors.transparent,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide.none,
    ),
  );

  Widget _label(String text, {bool required = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text.rich(
      TextSpan(
        text: text,
        style: _sans(11, color: _text, weight: FontWeight.w600),
        children: [
          if (required)
            TextSpan(
              text: ' *',
              style: _sans(11, color: const Color(0xFFBA1A1A)),
            ),
        ],
      ),
    ),
  );

  Widget _picker(String text, IconData icon, VoidCallback onTap) => InkWell(
    borderRadius: BorderRadius.circular(8),
    onTap: onTap,
    child: Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: _low,
        borderRadius: BorderRadius.circular(8),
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
    final c = widget.client;
    final services = widget.spa.services.where((s) => s.isActive).toList();
    final options = _options;
    if (!options.any((o) => o.$1.name == _workerName)) {
      _workerName = options.firstOrNull?.$1.name;
    }
    final initials = c.name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: _low),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _low)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AGENDAMIENTO RÁPIDO',
                          style: _sans(
                            10,
                            color: _primary,
                            weight: FontWeight.w600,
                            spacing: 0.4,
                          ),
                        ),
                        Text(
                          'Nueva Cita para Cliente',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: _text,
                          ),
                        ),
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
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _low.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _low),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: const Color(0xFFFDCED9),
                            child: Text(
                              initials,
                              style: _sans(
                                13,
                                color: const Color(0xFF79555F),
                                weight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Cliente preseleccionado',
                                  style: _sans(10, weight: FontWeight.w600),
                                ),
                                Text(
                                  c.name,
                                  style: _sans(
                                    15,
                                    color: _text,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  c.phone,
                                  style: _sans(10, weight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    _label('Servicio de Spa', required: true),
                    DropdownButtonFormField<ServiceModel>(
                      initialValue: _service,
                      isExpanded: true,
                      decoration: _deco,
                      style: _sans(13, color: _text),
                      items: [
                        for (final s in services)
                          DropdownMenuItem(
                            value: s,
                            child: Text(
                              '${s.name} (${s.durationMinutes} min) - ${_money.format(s.price)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _service = v),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _label('Fecha', required: true),
                              _picker(
                                DateFormat('dd/MM/yyyy').format(_date),
                                Icons.calendar_today,
                                () async {
                                  final now = DateTime.now();
                                  final today = DateTime(
                                    now.year,
                                    now.month,
                                    now.day,
                                  );
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _date,
                                    firstDate: today,
                                    lastDate: today.add(
                                      const Duration(days: 180),
                                    ),
                                  );
                                  if (picked != null) {
                                    setState(() => _date = picked);
                                  }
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
                              _label('Hora Inicio', required: true),
                              _picker(_timeText, Icons.schedule, () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: _time,
                                );
                                if (picked != null) {
                                  setState(() => _time = picked);
                                }
                              }),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _label('Cabina y Especialista'),
                    DropdownButtonFormField<String>(
                      key: ValueKey('${options.length}-$_workerName'),
                      initialValue: _workerName,
                      isExpanded: true,
                      decoration: _deco,
                      style: _sans(13, color: _text),
                      items: [
                        for (final o in options)
                          DropdownMenuItem(
                            value: o.$1.name,
                            child: Text(
                              '${o.$2} - ${o.$1.name}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() => _workerName = v),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDBE8BA),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event_available,
                            size: 18,
                            color: Color(0xFF151F03),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'La cita quedará confirmada e integrada inmediatamente en la Agenda de Luna Spa.',
                              style: _sans(
                                10,
                                color: const Color(0xFF151F03),
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: _low)),
              ),
              child: Wrap(
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancelar',
                      style: _sans(12, color: _text, weight: FontWeight.w600),
                    ),
                  ),
                  Material(
                    color: _primary,
                    borderRadius: BorderRadius.circular(8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: _confirm,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.event_available,
                              size: 18,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Confirmar y Agendar',
                              style: _sans(
                                13,
                                color: Colors.white,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
