import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import '../../core/utils/ids.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../models/client_model.dart';
import '../../models/client_package_model.dart';
import '../../models/promotion_model.dart';
import '../../models/service_model.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';
import '../discard_guard.dart';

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
const _tertiary = Color(0xFF55603C);
const _tertiaryFixed = Color(0xFFDBE8BA);

TextStyle _sans(
  double size, {
  Color color = _textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
);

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

  /// Paquete del cliente del que la cita usa una sesión (null: se cobra).
  String? _packageId;

  /// Promoción aplicada al precio (solo en citas nuevas y sin paquete: al
  /// editar, el precio acordado ya la incluye).
  String? _promoId;

  bool get _isEdit => widget.editing != null;

  /// Promociones vigentes para el servicio y la fecha elegidos.
  List<PromotionModel> get _promotions {
    final s = _service;
    if (_isEdit || s == null || _packageId != null) return const [];
    return widget.spa.applicablePromotionsFor(s.name, _date);
  }

  PromotionModel? get _promo =>
      _promotions.where((p) => p.id == _promoId).firstOrNull;

  /// Si la promoción elegida ya no aplica (otro servicio, otra fecha o se
  /// usó un paquete), se quita.
  void _checkPromo() {
    if (_promoId != null && _promo == null) {
      _promoId = null;
      if (!_isEdit) _resetDeposit();
    }
  }

  /// Paquetes del cliente con sesiones del servicio elegido (al editar,
  /// también el que la cita ya usa aunque se haya quedado sin sesiones).
  List<ClientPackageModel> get _usablePackages {
    final c = _client;
    final s = _service;
    if (c == null || s == null || _newClient) return const [];
    final usable = widget.spa.usablePackagesFor(c.id, s.name);
    final current = widget.editing?.packageId;
    if (current != null &&
        s.name == widget.editing?.serviceName &&
        usable.every((p) => p.id != current)) {
      final own = widget.spa.packages.where((p) => p.id == current).firstOrNull;
      if (own != null) return [own, ...usable];
    }
    return usable;
  }

  /// Si el paquete elegido ya no aplica (otro cliente u otro servicio), se
  /// quita.
  void _checkPackage() {
    if (_packageId != null &&
        _usablePackages.every((p) => p.id != _packageId)) {
      _packageId = null;
      if (!_isEdit) _resetDeposit();
    }
  }

  // Se calcula una sola vez: el servicio sustituto de abajo debe ser la misma
  // instancia en cada build para que el desplegable lo reconozca como valor.
  late final List<ServiceModel> _services = _buildServices();

  List<ServiceModel> _buildServices() {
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

  /// Especialistas activos autorizados para el servicio elegido (por nombre
  /// o por categoría). Al editar se conserva la especialista de la cita si
  /// sigue con el mismo servicio. La base rechaza asignar a alguien no
  /// autorizado, así que no se ofrecen las demás.
  List<WorkerModel> get _workers {
    final e = widget.editing;
    final s = _service;
    if (s == null) return const [];
    return widget.spa.workers
        .where(
          (w) =>
              (e != null &&
                  w.name == e.workerName &&
                  s.name == e.serviceName) ||
              (w.isActive &&
                  (w.specialties.contains(s.name) ||
                      w.specialties.contains(s.category))),
        )
        .toList();
  }

  /// Motivo por el que no hay opciones para elegir (null si las hay).
  String? get _emptyListHint {
    if (_services.isEmpty) {
      return 'No hay servicios activos. Regístralos en Servicios.';
    }
    if (_service != null && _workers.isEmpty) {
      return 'Ninguna especialista activa está autorizada para '
          '"${_service!.name}". Autorízala en Especialistas.';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final now = SpaClock.now();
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
      // Por id primero: con dos clientas del mismo nombre, el nombre solo
      // podría cambiar la cita de clienta sin querer.
      final clients = widget.spa.clients;
      _client =
          clients.where((c) => c.id == e.clientId).firstOrNull ??
          (e.clientId == null
              ? clients.where((c) => c.name == e.clientName).firstOrNull
              : null);
      _packageId = e.packageId;
    } else {
      _client = widget.preselectedClient;
      _service = services.firstOrNull;
      _worker = _workers.firstOrNull;
      _resetDeposit();
    }
    _initialState = _formState();
  }

  /// Foto de todo lo que la persona puede cambiar, para saber al cerrar si
  /// hay algo sin guardar.
  late final String _initialState;
  String _formState() => [
    _newClient,
    _client?.id,
    _service?.id,
    _worker?.id,
    _date,
    _time,
    _status,
    _depositReceived,
    _method,
    _packageId,
    _promoId,
    for (final c in [_name, _phone, _email, _deposit, _reference, _notes])
      c.text,
  ].join('|');

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _deposit, _reference, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Precio de la cita: el acordado si se edita sin cambiar de servicio, o
  /// el del catálogo.
  double get _price {
    final e = widget.editing;
    final s = _service;
    // Con una sesión de paquete la cita no se cobra (ya se pagó el paquete).
    if (_packageId != null) return 0;
    if (e != null &&
        s != null &&
        e.serviceName == s.name &&
        e.packageId == null) {
      return e.totalAmount;
    }
    final base = s?.price ?? 0;
    return _promo?.priceFor(base) ?? base;
  }

  /// Duración de la cita: la agendada si se edita sin cambiar de servicio
  /// (el catálogo pudo cambiar después), o la del catálogo.
  int get _duration {
    final e = widget.editing;
    final s = _service;
    if (e != null && s != null && e.serviceName == s.name) {
      return e.durationMinutes;
    }
    return s?.durationMinutes ?? 0;
  }

  /// Formato mexicano: "1,250.50" se lee como 1250.5.
  double get _depositValue => parseMoney(_deposit.text);

  void _resetDeposit() =>
      _deposit.text = AppointmentModel.depositFor(_price).toString();

  String get _timeText => hmOf(_time);

  String get _endText => addMinutes(_timeText, _duration);

  void _error(String message) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(message), backgroundColor: const Color(0xFFBA1A1A)),
  );

  void _save() {
    final spa = widget.spa;
    final e = widget.editing;
    final service = _service;
    final worker = _worker;
    if (service == null || worker == null) {
      _error(_emptyListHint ?? 'Selecciona el servicio y la especialista.');
      return;
    }

    // Cliente: existente o nuevo.
    String clientName, clientPhone, clientEmail, clientAvatar;
    ClientModel? created;
    // Un cliente nuevo tiene prioridad, también al editar.
    if (_newClient) {
      if (_name.text.trim().isEmpty || _phone.text.trim().isEmpty) {
        _error('Por favor ingresa nombre y teléfono del nuevo cliente.');
        return;
      }
      final typedName = normalize(_name.text.trim());
      final typedPhone = digitsOnly(_phone.text);
      final existing = widget.spa.clients
          .where(
            (c) =>
                normalize(c.name.trim()) == typedName ||
                (typedPhone.length >= 7 && digitsOnly(c.phone) == typedPhone),
          )
          .firstOrNull;
      if (existing != null) {
        _error(
          'Ya existe el cliente ${existing.name}'
          '${existing.phone.isEmpty ? '' : ' (${existing.phone})'}. '
          'Selecciónala de la lista en lugar de crearla de nuevo.',
        );
        return;
      }
      created = ClientModel(
        id: newId(),
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        avatarUrl:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120',
        status: 'Activa',
        totalVisits: 0,
        lastVisit: SpaClock.now(),
      );
      clientName = created.name;
      clientPhone = created.phone;
      clientEmail = created.email;
      clientAvatar = created.avatarUrl;
    } else if (_isEdit && _client == null) {
      clientName = e!.clientName;
      clientPhone = e.clientPhone;
      clientEmail = e.clientEmail;
      clientAvatar = e.clientAvatar;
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

    // Al editar sin cambiar de servicio se respeta el precio acordado,
    // aunque el del catálogo haya cambiado después.
    final total = _price;
    final paid = e?.amountPaid ?? 0;
    final deposit = _isEdit || _packageId != null ? 0.0 : _depositValue;
    // Solo cuenta el anticipo si se marcó como recibido.
    if (_depositReceived && deposit > total) {
      _error('El anticipo no puede superar el precio total del servicio.');
      return;
    }
    if (paid > total) {
      _error(
        'Lo pagado (${money.format(paid)}) supera el precio del nuevo servicio. '
        'Elige otro servicio o ajusta el pago.',
      );
      return;
    }
    final paidAfter = _isEdit ? paid : (_depositReceived ? deposit : 0.0);
    if (_status == 'Finalizada' && total - paidAfter > 0) {
      _error(
        'No se puede finalizar una cita con saldo pendiente. Liquidar el total primero o cambiar de estado.',
      );
      return;
    }
    // Como en el diseño, el anticipo del 30 % es solo sugerido: la
    // administradora puede confirmar con el monto acordado, incluso $0.

    // Horario: una cita nueva siempre se valida; una vigente, solo si
    // cambió de bloque. (Una cancelada ya no se reactiva: el formulario no
    // ofrece otro estado.)
    final isNewBlock = e == null;
    final scheduleChanged =
        e == null ||
        e.time != _timeText ||
        !DateUtils.isSameDay(e.date, _date) ||
        e.workerName != worker.name ||
        e.durationMinutes != _duration;
    var cabin = e?.cabinNumber ?? SpaDataService.cabins.first;
    final needsCheck =
        _status != 'Cancelada' &&
        (isNewBlock || (_status != 'Finalizada' && scheduleChanged));
    if (needsCheck) {
      // El diseño no pide cabina: se asigna la primera libre en ese bloque
      // (al editar se prefiere la que ya tenía).
      final slot = spa.checkSlot(
        date: _date,
        time: _timeText,
        durationMinutes: _duration,
        workerName: worker.name,
        ignoreId: e?.id,
        preferredCabin: e?.cabinNumber,
      );
      if (slot.error != null) {
        _error(slot.error!);
        return;
      }
      cabin = slot.cabin!;
    }

    if (created != null) spa.addClient(created);
    final typed = _notes.text.trim();
    var notes = typed.isEmpty ? 'Sin observaciones adicionales.' : typed;
    // La promoción queda anotada en la cita (en el detalle y en reportes).
    final promo = _promo;
    if (promo != null) {
      final saved = service.price - total;
      notes =
          '[Promoción: ${promo.name}'
          '${saved > 0 ? ', ahorro ${money.format(saved)}' : ''}'
          '${promo.type == 'Beneficio adicional' && promo.description.trim().isNotEmpty ? ' — ${promo.description.trim()}' : ''}'
          '] $notes';
    }
    final messenger = ScaffoldMessenger.of(context);
    // Iniciar o finalizar desde el formulario registra la hora real si aún
    // no la tenía.
    final startedAt = _status == 'En curso' && e?.startedAt == null
        ? nowHm()
        : null;
    final finishedAt = _status == 'Finalizada' && e?.finishedAt == null
        ? nowHm()
        : null;

    if (e != null) {
      spa.updateAppointment(
        e.copyWith(
          clientName: clientName,
          clientPhone: clientPhone,
          clientEmail: clientEmail,
          clientAvatar: clientAvatar,
          clientId: created?.id ?? _client?.id ?? e.clientId,
          serviceName: service.name,
          serviceCategory: service.category,
          durationMinutes: _duration,
          totalAmount: total,
          workerName: worker.name,
          workerAvatar: worker.avatarUrl,
          workerId: worker.id,
          serviceId: service.id,
          date: DateTime(_date.year, _date.month, _date.day),
          time: _timeText,
          status: _status,
          cabinNumber: cabin,
          notes: notes,
          startedAt: startedAt,
          finishedAt: finishedAt,
        ),
      );
      // Usar o dejar de usar una sesión de paquete (después de guardar la
      // cita, para que la base ya tenga el servicio nuevo).
      spa.setAppointmentPackage(e.id, _packageId);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Cita de $clientName actualizada exitosamente.'),
        ),
      );
      return;
    }

    final apt = AppointmentModel(
      id: newId(),
      clientName: clientName,
      clientPhone: clientPhone,
      clientEmail: clientEmail,
      clientAvatar: clientAvatar,
      clientId: created?.id ?? _client?.id,
      serviceName: service.name,
      serviceCategory: service.category,
      durationMinutes: _duration,
      totalAmount: total,
      workerName: worker.name,
      workerAvatar: worker.avatarUrl,
      workerId: worker.id,
      serviceId: service.id,
      date: DateTime(_date.year, _date.month, _date.day),
      time: _timeText,
      status: _status,
      amountPaid: 0,
      cabinNumber: cabin,
      notes: notes,
      startedAt: startedAt,
      finishedAt: finishedAt,
    );
    spa.addAppointment(apt);
    if (_packageId != null) spa.setAppointmentPackage(apt.id, _packageId);
    if (_depositReceived && deposit > 0) {
      final ref = _reference.text.trim();
      // El estado lo eligió la administradora: el pago no lo cambia.
      spa.registerPayment(
        appointmentId: apt.id,
        amount: deposit,
        paymentMethod: _method,
        type: deposit >= total ? 'Pago Completo' : 'Anticipo',
        notes: ref.isEmpty ? null : 'Comprobante: $ref',
        promote: false,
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

  /// Casilla para usar una sesión de un paquete del cliente (y cuál, si
  /// tiene varios). Con ella la cita queda en $0.
  Widget _packagePicker() {
    final options = _usablePackages;
    final serviceName = _service?.name ?? '';
    String label(ClientPackageModel p) {
      final left = p.remainingFor(serviceName);
      return '${p.name} (quedan $left de $serviceName)';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _tertiaryFixed.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _tertiaryFixed),
      ),
      child: Row(
        children: [
          Checkbox(
            value: _packageId != null,
            onChanged: (v) => setState(() {
              _packageId = v == true ? options.first.id : null;
              // Con paquete la cita no se cobra: no aplica una promoción.
              _checkPromo();
              if (!_isEdit) _resetDeposit();
            }),
          ),
          Expanded(
            child: options.length == 1 || _packageId == null
                ? Text(
                    'Usar sesión del paquete: ${label(options.first)}',
                    style: _sans(12, color: _text, weight: FontWeight.w600),
                  )
                : DropdownButton<String>(
                    value: _packageId,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    style: _sans(12, color: _text, weight: FontWeight.w600),
                    items: [
                      for (final p in options)
                        DropdownMenuItem(value: p.id, child: Text(label(p))),
                    ],
                    onChanged: (v) => setState(() => _packageId = v),
                  ),
          ),
          if (_packageId != null)
            Text(
              'Sin costo',
              style: _sans(12, color: _tertiary, weight: FontWeight.w700),
            ),
        ],
      ),
    );
  }

  /// Desplegable para aplicar una promoción vigente del servicio elegido.
  Widget _promoPicker() {
    final options = _promotions;
    final base = _service?.price ?? 0;
    String label(PromotionModel p) {
      final price = p.priceFor(base);
      return price < base
          ? '${p.name} — ${money.format(price)} (antes ${money.format(base)})'
          : '${p.name} — ${p.type}';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _tertiaryFixed.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _tertiaryFixed),
      ),
      child: Row(
        children: [
          const Icon(Icons.local_offer_outlined, size: 18, color: _tertiary),
          const SizedBox(width: 8),
          Text(
            'Aplicar promoción:',
            style: _sans(12, color: _text, weight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String?>(
              value: _promoId,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              style: _sans(12, color: _text, weight: FontWeight.w600),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Sin promoción'),
                ),
                for (final p in options)
                  DropdownMenuItem<String?>(
                    value: p.id,
                    child: Text(label(p), overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (v) => setState(() {
                _promoId = v;
                _resetDeposit();
              }),
            ),
          ),
        ],
      ),
    );
  }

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

  Widget _picker(
    String text,
    IconData icon,
    VoidCallback? onTap, {
    Color fill = _low,
  }) => InkWell(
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
        : (_price - (_depositReceived ? _depositValue : 0))
              .clamp(0, _price)
              .toDouble();

    return DiscardGuard(
      isDirty: () => _formState() != _initialState,
      child: _buildDialog(context, services, workers, e, balance),
    );
  }

  Widget _buildDialog(
    BuildContext context,
    List<ServiceModel> services,
    List<WorkerModel> workers,
    AppointmentModel? e,
    double balance,
  ) {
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
                    onPressed: () => Navigator.of(context).maybePop(),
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
                                onTap: () => setState(() {
                                  _newClient = !_newClient;
                                  _checkPackage();
                                }),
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
                              onChanged: (v) => setState(() {
                                _client = v;
                                _checkPackage();
                              }),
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
                                '${s.name} (${s.durationMinutes} min) — ${money.format(s.price)}',
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            _service = v;
                            _checkPackage();
                            _checkPromo();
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
                    if (_emptyListHint != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _emptyListHint!,
                        style: _sans(11, color: const Color(0xFFBA1A1A)),
                      ),
                    ],
                    // Paquete del cliente con sesiones de este servicio.
                    if (_usablePackages.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _packagePicker(),
                    ],
                    // Promociones vigentes del servicio (citas nuevas).
                    if (_promotions.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _promoPicker(),
                    ],
                    const SizedBox(height: 16),
                    _row([
                      _field(
                        'Fecha *',
                        _picker(
                          DateFormat('dd/MM/yyyy').format(_date),
                          Icons.calendar_today,
                          () async {
                            final now = SpaClock.now();
                            final today = DateTime(
                              now.year,
                              now.month,
                              now.day,
                            );
                            final first = _date.isBefore(today) ? _date : today;
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: first,
                              // Al editar una cita lejana, la fecha actual
                              // debe seguir dentro del rango.
                              lastDate: laterDate(
                                _date,
                                DateUtils.addDaysToDate(today, 180),
                              ),
                            );
                            if (picked != null) {
                              setState(() {
                                _date = picked;
                                _checkPromo();
                              });
                            }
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
                        _picker(
                          _endText,
                          Icons.lock_clock,
                          null,
                          fill: _container,
                        ),
                      ),
                    ]),
                    // Una cita nueva no elige estado: se agenda como
                    // Confirmada y se cambia después, al editarla.
                    if (_isEdit) ...[
                      const SizedBox(height: 16),
                      _field(
                        'Estado de Cita',
                        _select<String>(
                          value: _status,
                          // Solo los cambios que la base acepta desde el
                          // estado actual de la cita.
                          items: [
                            for (final s in SpaDataService.formStatusOptions(
                              widget.editing?.status,
                            ))
                              (
                                s,
                                s == 'Finalizada'
                                    ? 'Finalizada (Requiere saldo \$0)'
                                    : s,
                              ),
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
                    ],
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
                                money.format(_price),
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
                                  money.format((e?.amountPaid ?? 0)),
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
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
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
                                          padding: const EdgeInsets.only(
                                            top: 4,
                                          ),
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
                                money.format(balance),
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
                                      (
                                        'Transferencia',
                                        'Transferencia Bancaria',
                                      ),
                                      (
                                        'Tarjeta de débito',
                                        'Tarjeta de débito',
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
                                      'Ej. referencia SPEI o folio de terminal',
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
                    () => Navigator.of(context).maybePop(),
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
/// especialista. La cita queda Pendiente hasta registrar el pago.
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
    final now = SpaClock.now();
    _date = DateTime(now.year, now.month, now.day + 1);
    _service = widget.spa.services.where((s) => s.isActive).firstOrNull;
    _workerName = _options.firstOrNull?.name;
  }

  String get _timeText => hmOf(_time);

  /// Especialistas activos autorizados para el servicio (la base rechaza
  /// asignar a alguien no autorizado).
  List<WorkerModel> get _options {
    final s = _service;
    if (s == null) return const [];
    return widget.spa.workers
        .where(
          (w) =>
              w.isActive &&
              (w.specialties.contains(s.name) ||
                  w.specialties.contains(s.category)),
        )
        .toList();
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
    if (s == null) {
      fail('No hay servicios activos. Regístralos en Servicios.');
      return;
    }
    if (worker == null) {
      fail(
        _options.isEmpty
            ? 'Ninguna especialista activa está autorizada para "${s.name}". Autorízala en Especialistas.'
            : 'Selecciona el servicio y la especialista.',
      );
      return;
    }
    final slot = spa.checkSlot(
      date: _date,
      time: _timeText,
      durationMinutes: s.durationMinutes,
      workerName: worker.name,
    );
    if (slot.error != null) {
      fail(slot.error!);
      return;
    }
    final cabin = slot.cabin!;
    spa.addAppointment(
      AppointmentModel(
        id: newId(),
        clientId: c.id,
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
        workerId: worker.id,
        serviceId: s.id,
        date: DateTime(_date.year, _date.month, _date.day),
        time: _timeText,
        // Sin pago registrado queda Pendiente (regla del diseño).
        status: 'Pendiente',
        amountPaid: 0,
        cabinNumber: cabin,
        notes: 'Sin observaciones adicionales.',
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
    final c = widget.client;
    final services = widget.spa.services.where((s) => s.isActive).toList();
    final options = _options;
    if (!options.any((o) => o.name == _workerName)) {
      _workerName = options.firstOrNull?.name;
    }
    final clientInitials = initials(c.name);
    // Cabina que se muestra junto a cada especialista: la primera libre en
    // el bloque elegido (se calcula una sola vez por build).
    final s = _service;
    final cabin =
        (s == null
            ? null
            : widget.spa.freeCabin(
                date: _date,
                time: _timeText,
                durationMinutes: s.durationMinutes,
              )) ??
        SpaDataService.cabins.first;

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
                              clientInitials,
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
                              '${s.name} (${s.durationMinutes} min) - ${money.format(s.price)}',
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
                                  final now = SpaClock.now();
                                  final today = DateTime(
                                    now.year,
                                    now.month,
                                    now.day,
                                  );
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: _date,
                                    firstDate: today,
                                    lastDate: laterDate(
                                      _date,
                                      DateUtils.addDaysToDate(today, 180),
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
                        for (final w in options)
                          DropdownMenuItem(
                            value: w.name,
                            child: Text(
                              '$cabin - ${w.name}',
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
                              'La cita quedará pendiente en la Agenda de Luna Spa hasta registrar el pago.',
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
