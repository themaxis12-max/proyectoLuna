import '../../core/utils/spa_clock.dart';
import '../../core/utils/ids.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/schedule_request_model.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/hover_widgets.dart';
/// Tamaño mínimo de letra (accesibilidad): nada se dibuja más chico.
const double _minFont = 11;

/// Paleta del diseño Stitch aprobado ("Trabajador - Solicitar Horario Fuera").
abstract final class _P {
  static const surface = Color(0xFFF7F9FF);
  static const lowest = Colors.white;
  static const low = Color(0xFFEDF4FF);
  static const container = Color(0xFFE3EFFF);
  static const high = Color(0xFFDCEAFB);
  static const primary = Color(0xFF8B4850);
  static const secondary = Color(0xFF79545E);
  static const secondaryFixed = Color(0xFFFFD9E1);
  static const onSecondaryFixed = Color(0xFF2E131B);
  static const tertiary = Color(0xFF55603C);
  static const tertiaryFixed = Color(0xFFDBE8BA);
  static const onTertiaryFixed = Color(0xFF151F03);
  static const onTertiaryFixedVariant = Color(0xFF404B29);
  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
  static const outlineVariant = Color(0xFFD7C1C2);
}

TextStyle _sans(
  double size, {
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  double? height,
}) => GoogleFonts.plusJakartaSans(
  fontSize: size < _minFont ? _minFont : size,
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  height: height,
);

TextStyle _serif(double size) => GoogleFonts.playfairDisplay(
  fontSize: size < _minFont ? _minFont : size,
  color: _P.text,
  fontWeight: FontWeight.w600,
);

TextStyle _caption({
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w700,
}) => _sans(10, color: color, weight: weight, spacing: 0.5);

TextStyle _label() =>
    _sans(11, weight: FontWeight.w600, spacing: 0.6, color: _P.textVariant);

// Formatos de fecha fijos del historial: se crean una vez y no en cada fila.
final _dayFormat = DateFormat('d MMMM y', 'es_ES');
final _longDayFormat = DateFormat("EEEE, dd 'de' MMMM y", 'es_ES');
final _sentFormat = DateFormat("d MMMM y 'a las' HH:mm", 'es_ES');

/// Días de permiso disponibles al año según el diseño.
const _yearlyAllowance = 12;

const _types = [
  'Cita médica o procedimiento de salud',
  'Permiso de índole personal / Familiar',
  'Capacitación y Perfeccionamiento Spa',
  'Día o turno compensatorio acordado',
  'Causa de fuerza mayor / Imprevisto',
];

IconData _typeIcon(String type) {
  final t = type.toLowerCase();
  if (t.contains('médic') || t.contains('salud')) return Icons.medical_services_outlined;
  if (t.contains('capacit')) return Icons.school_outlined;
  if (t.contains('compensa')) return Icons.person_off_outlined;
  if (t.contains('personal') || t.contains('familiar')) return Icons.family_restroom;
  if (t.contains('fuerza mayor')) return Icons.report_problem_outlined;
  return Icons.event_busy_outlined;
}

/// Solicitud de horario fuera del especialista (diseño Stitch): formulario
/// con tipo, rango de fechas y jornada, más el historial de solicitudes con
/// la respuesta de la administración.
class WorkerRequestScreen extends StatefulWidget {
  const WorkerRequestScreen({super.key});

  @override
  State<WorkerRequestScreen> createState() => _WorkerRequestScreenState();
}

class _WorkerRequestScreenState extends State<WorkerRequestScreen> {
  final _reasonController = TextEditingController();
  String? _type;
  DateTime? _startDate;
  DateTime? _endDate;
  bool _allDay = true;
  TimeOfDay _startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay _endTime = const TimeOfDay(hour: 14, minute: 0);
  String _filter = 'Todas';

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  DateTime get _today {
    final n = SpaClock.now();
    return DateTime(n.year, n.month, n.day);
  }

  Future<void> _pickDate({required bool start}) async {
    final first = start ? _today : (_startDate ?? _today);
    final current = start ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current != null && !current.isBefore(first) ? current : first,
      firstDate: first,
      lastDate: DateUtils.addDaysToDate(_today, 365),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
        if (_endDate == null || _endDate!.isBefore(picked)) _endDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _pickTime({required bool start}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: start ? _startTime : _endTime,
    );
    if (picked == null) return;
    setState(() => start ? _startTime = picked : _endTime = picked);
  }

  void _submit(SpaDataService spa, AuthService auth) {
    final reason = _reasonController.text.trim();
    String? error;
    if (_type == null) {
      error = 'Selecciona el tipo de permiso o ausencia.';
    } else if (_startDate == null || _endDate == null) {
      error = 'Indica la fecha de inicio y la fecha de término.';
    } else if (_endDate!.isBefore(_startDate!)) {
      error = 'La fecha de término no puede ser anterior a la de inicio.';
    } else if (!_allDay &&
        _endTime.hour * 60 + _endTime.minute <=
            _startTime.hour * 60 + _startTime.minute) {
      error = 'La hora de término debe ser posterior a la hora de inicio.';
    } else if (_startDate!.isBefore(_today)) {
      error = 'La fecha de inicio no puede ser anterior a hoy.';
    } else if (!_allDay &&
        DateUtils.isSameDay(_startDate, _today) &&
        hmOf(_startTime).compareTo(nowHm()) <= 0) {
      error = 'Para hoy, la hora de inicio debe ser posterior a la hora actual.';
    } else if (reason.isEmpty) {
      error = 'Describe el motivo detallado de la solicitud.';
    }
    if (error != null) {
      showWorkerToast(context, error);
      return;
    }

    final user = auth.currentUser;
    // La ficha de trabajador local enlaza la solicitud (id, foto y cargo).
    final worker = spa.workerForUser(id: user?.id, name: user?.name);
    final workerName = worker?.name ?? user?.name ?? '';
    // Con la base conectada la solicitud necesita la ficha: el id de la
    // cuenta no sirve como especialista y la solicitud no se guardaría.
    if (worker == null && spa.isConnected) {
      showWorkerToast(
        context,
        'Tu cuenta no está vinculada a tu ficha de especialista. '
        'Pide a la administración que la vincule para enviar solicitudes.',
      );
      return;
    }

    var request = ScheduleRequestModel(
      id: newId(),
      workerId: worker?.id ?? user?.id ?? '',
      workerName: workerName,
      workerAvatar:
          worker?.avatarUrl ??
          user?.avatarUrl ??
          'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
      workerRole: worker?.roleName ?? user?.specialty ?? 'Especialista Luna Spa',
      requestDate: _startDate!,
      endDate: _endDate,
      timeSlot: _allDay
          ? 'Jornada completa'
          : '${hmOf(_startTime)} - ${hmOf(_endTime)}',
      reasonCategory: _type!,
      justification: reason,
      status: 'Pendiente',
      createdAt: SpaClock.now(),
    );
    // No se duplican permisos: se rechaza si ya hay otra solicitud vigente
    // (pendiente o aprobada) que se cruza con estas fechas y horario.
    if (spa.hasOverlappingRequest(request)) {
      showWorkerToast(context, 'Ya tienes una solicitud para esas fechas.');
      return;
    }
    // La solicitud no bloquea ni mueve citas: solo informa a la
    // administración si hay atenciones dentro del periodo pedido.
    final conflict = spa.leaveConflicts(request).firstOrNull;
    if (conflict != null) {
      request = request.copyWith(
        hasConflict: true,
        conflictingAppointmentId: conflict.id,
        conflictingClientName: conflict.clientName,
        conflictingServiceName: '${conflict.serviceName} (${conflict.time})',
      );
    }
    spa.createScheduleRequest(request);

    setState(() {
      _type = null;
      _startDate = null;
      _endDate = null;
      _allDay = true;
      _reasonController.clear();
    });
    showWorkerToast(
      context,
      'Tu solicitud ha sido transmitida al equipo de Administración de Luna Spa. Recibirás respuesta por este portal una vez revisado el aforo.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spa = context.watch<SpaDataService>();
    final user = auth.currentUser;
    final worker = spa.workerForUser(id: user?.id, name: user?.name);
    final workerName = worker?.name ?? user?.name ?? '';

    // Por la ficha cuando se conoce: un cambio de nombre no oculta las
    // solicitudes.
    final mine = spa.scheduleRequests
        .where(
          (r) => worker != null
              ? r.workerId == worker.id
              : r.workerName == workerName,
        )
        .toList();
    final year = SpaClock.now().year;
    final usedDays = mine
        .where((r) => r.status == 'Aprobada' && r.requestDate.year == year)
        .fold<int>(0, (s, r) => s + r.dayCount);
    int count(String status) => mine.where((r) => r.status == status).length;
    final pending = count('Pendiente');

    final filters = [
      ('Todas', 'Todas (${mine.length})', null),
      ('Pendientes', 'Pendientes ($pending)', 'Pendiente'),
      ('Aprobadas', 'Aprobadas (${count('Aprobada')})', 'Aprobada'),
      ('Rechazadas', 'Rechazadas (${count('Rechazada')})', 'Rechazada'),
    ];
    final status = filters.firstWhere((f) => f.$1 == _filter).$3;
    final visible = mine
        .where((r) => status == null || r.status == status)
        .toList();

    return Container(
      color: _P.surface,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 900;
                final form = _form(spa, auth);
                final history = _history(filters, visible);
                return ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 20,
                  ),
                  children: [
                    _banner(year, usedDays, pending),
                    const SizedBox(height: 20),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 5, child: form),
                          const SizedBox(width: 20),
                          Expanded(flex: 7, child: history),
                        ],
                      )
                    else ...[
                      form,
                      const SizedBox(height: 20),
                      history,
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardBox({Color color = _P.lowest}) => BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(12),
    boxShadow: const [
      BoxShadow(color: Color(0x0D000000), blurRadius: 2, offset: Offset(0, 1)),
    ],
  );

  // ---- Encabezado ---------------------------------------------------------

  Widget _banner(int year, int usedDays, int pending) {
    Widget stat(IconData icon, Color bg, Color fg, String label, String value, Color valueColor) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 18, color: fg),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: _caption()),
                  Text(
                    value,
                    style: _sans(15, color: valueColor, weight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardBox(color: _P.low),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 20,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 672),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.event_busy_outlined,
                      size: 18,
                      color: _P.primary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'GESTIÓN DE DISPONIBILIDAD & LICENCIAS',
                        style: _sans(
                          10,
                          color: _P.primary,
                          weight: FontWeight.w700,
                          spacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text('Solicitar Horario Fuera', style: _serif(26)),
                const SizedBox(height: 4),
                Text(
                  'Registra descansos previstos, citas médicas o actividades profesionales fuera del spa. Recuerda planificar con antelación para que la administración reorganice el flujo de cabinas sin fricciones.',
                  style: _sans(13, height: 1.54),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D000000),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                stat(
                  Icons.event_available,
                  _P.tertiaryFixed,
                  _P.onTertiaryFixed,
                  'DÍAS UTILIZADOS $year',
                  '$usedDays de $_yearlyAllowance días',
                  _P.text,
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: _P.outlineVariant.withValues(alpha: 0.3),
                ),
                stat(
                  Icons.pending_actions,
                  _P.secondaryFixed,
                  _P.onSecondaryFixed,
                  'EN REVISIÓN',
                  '$pending ${pending == 1 ? 'solicitud' : 'solicitudes'}',
                  _P.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- Formulario ---------------------------------------------------------

  Widget _field({required String label, required Widget child, Widget? trailing}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label.toUpperCase(), style: _label())),
              ?trailing,
            ],
          ),
          const SizedBox(height: 4),
          child,
        ],
      );

  Widget _pickerBox({
    required String text,
    required bool placeholder,
    required IconData icon,
    required VoidCallback onTap,
    Color color = _P.low,
    double height = 40,
  }) => InkWell(
    borderRadius: BorderRadius.circular(4),
    onTap: onTap,
    child: Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: _sans(13, color: placeholder ? _P.textVariant : _P.text),
            ),
          ),
          Icon(icon, size: 16, color: _P.text),
        ],
      ),
    ),
  );

  Widget _form(SpaDataService spa, AuthService auth) {
    String date(DateTime? d) =>
        d == null ? 'dd/mm/aaaa' : DateFormat('dd/MM/yyyy').format(d);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const CircleAvatar(radius: 5, backgroundColor: _P.primary),
              const SizedBox(width: 4),
              Expanded(child: Text('Nueva Solicitud', style: _serif(18))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: _P.high,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'FORMULARIO OFICIAL',
                  style: _caption(weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _field(
            label: 'Tipo de Permiso o Ausencia',
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: _P.low,
                borderRadius: BorderRadius.circular(4),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _type,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.arrow_drop_down,
                    size: 20,
                    color: _P.textVariant,
                  ),
                  hint: Text(
                    'Selecciona una opción...',
                    style: _sans(13, color: _P.text),
                  ),
                  style: _sans(13, color: _P.text),
                  items: [
                    for (final t in _types)
                      DropdownMenuItem(
                        value: t,
                        child: Text(t, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _type = v),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  label: 'Fecha Inicio',
                  child: _pickerBox(
                    text: date(_startDate),
                    placeholder: _startDate == null,
                    icon: Icons.calendar_today,
                    onTap: () => _pickDate(start: true),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _field(
                  label: 'Fecha Término',
                  child: _pickerBox(
                    text: date(_endDate),
                    placeholder: _endDate == null,
                    icon: Icons.calendar_today,
                    onTap: () => _pickDate(start: false),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _allDay = !_allDay),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _P.low.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: Checkbox(
                      value: _allDay,
                      activeColor: _P.primary,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => setState(() => _allDay = v ?? true),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jornada completa',
                      style: _sans(13, color: _P.text, weight: FontWeight.w500),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      _allDay ? 'Sin restricción horaria' : 'Horario parcial',
                      textAlign: TextAlign.right,
                      style: _caption(weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!_allDay) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _P.low.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _field(
                      label: 'Hora de Inicio',
                      child: _pickerBox(
                        text: hmOf(_startTime),
                        placeholder: false,
                        icon: Icons.schedule,
                        color: _P.lowest,
                        height: 36,
                        onTap: () => _pickTime(start: true),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _field(
                      label: 'Hora de Término',
                      child: _pickerBox(
                        text: hmOf(_endTime),
                        placeholder: false,
                        icon: Icons.schedule,
                        color: _P.lowest,
                        height: 36,
                        onTap: () => _pickTime(start: false),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _field(
            label: 'Motivo Detallado de la Solicitud',
            trailing: Text(
              'Máx. 300 caracteres',
              style: _caption(weight: FontWeight.w600),
            ),
            child: TextField(
              controller: _reasonController,
              maxLines: 4,
              maxLength: 300,
              style: _sans(13, color: _P.text, height: 1.54),
              decoration: InputDecoration(
                counterText: '',
                filled: true,
                fillColor: _P.low,
                hoverColor: Colors.transparent,
                contentPadding: const EdgeInsets.all(8),
                hintMaxLines: 4,
                hintText:
                    'Describe brevemente la razón de tu ausencia (ej. curso de drenaje linfático o cita médica)...',
                hintStyle: _sans(13, height: 1.54),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(4),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _P.high.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, size: 20, color: _P.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AVISO DE PROTOCOLO INTERNO',
                        style: _sans(
                          11,
                          color: _P.text,
                          weight: FontWeight.w700,
                          spacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tu solicitud será enviada a la administración de Luna Spa para su revisión. No bloquea horarios ni altera citas de forma automática. La aprobación o rechazo final corresponde a la Administradora.',
                        style: _sans(
                          10,
                          weight: FontWeight.w600,
                          spacing: 0.4,
                          height: 1.625,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Material(
            color: _P.primary,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _submit(spa, auth),
              child: SizedBox(
                height: 44,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.send_outlined, size: 20, color: Colors.white),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Enviar solicitud a Administración',
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          15,
                          color: Colors.white,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---- Historial ----------------------------------------------------------

  Widget _history(
    List<(String, String, String?)> filters,
    List<ScheduleRequestModel> visible,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardBox(),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.history_toggle_off,
                    size: 22,
                    color: _P.secondary,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Historial de Mis Solicitudes',
                      style: _serif(18),
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _P.low,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Wrap(
                  children: [
                    for (final f in filters)
                      InkWell(
                        borderRadius: BorderRadius.circular(4),
                        onTap: () => setState(() => _filter = f.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: _filter == f.$1
                              ? BoxDecoration(
                                  color: _P.lowest,
                                  borderRadius: BorderRadius.circular(4),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x0D000000),
                                      blurRadius: 2,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                )
                              : null,
                          child: Text(
                            f.$2,
                            style: _sans(
                              11,
                              spacing: 0.3,
                              color: _filter == f.$1
                                  ? _P.primary
                                  : _P.textVariant,
                              weight: _filter == f.$1
                                  ? FontWeight.w600
                                  : FontWeight.w500,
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
        for (final r in visible) ...[
          const SizedBox(height: 14),
          _requestCard(r),
        ],
        if (visible.isEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: _P.lowest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 24,
                  backgroundColor: _P.container,
                  child: Icon(
                    Icons.filter_alt_off_outlined,
                    size: 24,
                    color: _P.textVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'No hay solicitudes en esta categoría',
                  textAlign: TextAlign.center,
                  style: _sans(15, color: _P.text, weight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  'Puedes cambiar el filtro superior para ver el registro completo.',
                  textAlign: TextAlign.center,
                  style: _sans(13),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _requestCard(ScheduleRequestModel r) {
    final approved = r.status == 'Aprobada';
    final rejected = r.status == 'Rechazada';
    final bar = approved
        ? _P.tertiary
        : rejected
        ? _P.error
        : const Color(0xFFFBBF24);
    final iconColor = approved
        ? _P.tertiary
        : rejected
        ? _P.secondary
        : _P.primary;

    final (Color sBg, Color sFg, Color sDot) = approved
        ? (
            _P.tertiaryFixed.withValues(alpha: 0.6),
            _P.onTertiaryFixedVariant,
            _P.tertiary,
          )
        : rejected
        ? (_P.errorContainer, _P.onErrorContainer, _P.error)
        : (
            const Color(0xFFFFFBEB),
            const Color(0xFF78350F),
            const Color(0xFFF59E0B),
          );
    final (Color eBg, Color eFg, IconData eIcon, String eText) = approved
        ? (
            _P.tertiaryFixed.withValues(alpha: 0.3),
            _P.tertiary,
            Icons.verified_outlined,
            'Evaluado por Administración',
          )
        : rejected
        ? (
            _P.high,
            _P.textVariant,
            Icons.assignment_turned_in_outlined,
            'Evaluado por Administración',
          )
        : (
            _P.high,
            _P.textVariant,
            Icons.shield_outlined,
            'En revisión por Admin',
          );

    final allDay = SpaDataService.parseTimeRange(r.timeSlot) == null;
    final String dateText;
    if (r.dayCount > 1) {
      dateText =
          '${capWords(_dayFormat.format(r.requestDate))} - ${capWords(_dayFormat.format(r.lastDay))} (${r.dayCount} días)';
    } else if (approved && allDay) {
      dateText =
          '${capWords(_dayFormat.format(r.requestDate))} (1 Día Completo)';
    } else {
      dateText = capWords(
        _longDayFormat.format(r.requestDate),
      );
    }
    final range = SpaDataService.parseTimeRange(r.timeSlot);
    final timeText = range == null
        ? 'Jornada Completa Spa'
        : '${formatHm(range.$1)} - ${formatHm(range.$2)} hrs';

    final response =
        r.adminResponse ??
        (approved && r.reassignedWorkerName != null
            ? 'Autorizado por Dirección. Cobertura de turno cubierta por Especialista ${r.reassignedWorkerName}.'
            : null);

    Widget spec(IconData icon, String label, String value) => Row(
      children: [
        Icon(icon, size: 18, color: _P.textVariant),
        const SizedBox(width: 4),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: _caption(weight: FontWeight.w600)),
              Text(
                value,
                style: _sans(13, color: _P.text, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ],
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _cardBox(),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: bar),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 20, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _typeIcon(r.reasonCategory),
                              size: 22,
                              color: iconColor,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.reasonCategory,
                                    style: _sans(
                                      15,
                                      color: _P.text,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  if (r.createdAt != null)
                                    Text(
                                      'Enviado: ${capWords(_sentFormat.format(r.createdAt!))}',
                                      style: _caption(weight: FontWeight.w600),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: sBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(radius: 3, backgroundColor: sDot),
                                  const SizedBox(width: 6),
                                  Text(
                                    r.status,
                                    style: _sans(
                                      11,
                                      color: sFg,
                                      weight: FontWeight.w600,
                                      spacing: 0.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: eBg,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(eIcon, size: 13, color: eFg),
                                  const SizedBox(width: 4),
                                  Text(
                                    eText,
                                    style: _caption(
                                      color: eFg,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _P.low.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: spec(
                              Icons.calendar_today,
                              approved
                                  ? (r.dayCount > 1 || allDay
                                        ? 'Período Aprobado'
                                        : 'Período')
                                  : rejected
                                  ? 'Fecha Denegada'
                                  : 'Fecha Solicitada',
                              dateText,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: spec(
                              Icons.schedule,
                              approved || rejected ? 'Horario' : 'Horario Fuera',
                              timeText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      rejected ? 'MOTIVO SOLICITADO' : 'MOTIVO REGISTRADO',
                      style: _caption(),
                    ),
                    const SizedBox(height: 4),
                    Text(r.justification, style: _sans(13, height: 1.54)),
                    if (response != null && !rejected) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _P.low,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.check_circle_outline,
                              size: 18,
                              color: _P.tertiary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  text: 'Respuesta de Administración: ',
                                  style: _sans(
                                    13,
                                    color: _P.text,
                                    weight: FontWeight.w600,
                                    height: 1.54,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: response,
                                      style: _sans(13, height: 1.54),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (response != null && rejected) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _P.errorContainer.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(
                                Icons.feedback_outlined,
                                size: 18,
                                color: _P.error,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'NOTA DE RESPUESTA ADMINISTRATIVA',
                                    style: _caption(color: _P.error),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    response,
                                    style: _sans(
                                      13,
                                      color: _P.text,
                                      height: 1.625,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
