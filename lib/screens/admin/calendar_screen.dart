import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../models/schedule_request_model.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/modals/appointment_modals.dart';

/// Paleta local del calendario (diseño Stitch).
class _P {
  static const Color bg = Color(0xFFF4F7FB);
  static const Color headerBg = Color(0xFFF8FAFD);
  static const Color line = Color(0xFFE6EBF2);
  static const Color text = Color(0xFF1B2430);
  static const Color textSoft = Color(0xFF5B6472);
  // 5.4:1 sobre blanco y 5:1 sobre el fondo (antes #A3A8B3, 2.4:1).
  static const Color muted = Color(0xFF636B78);
  static const Color rose = AppColors.primary;
  static const Color pink = Color(0xFFFFDDE2);
  static const Color pinkSoft = Color(0xFFFFF5F6);
  static const Color blueSoft = Color(0xFFE1E9F8);
  static const Color navBg = Color(0xFFE9EFF9);
  static const Color greenSoft = Color(0xFFE3F1DF);
  static const Color greenText = Color(0xFF2E6B2E);
  // "Pendiente": 5.7:1 sobre su fondo (antes #C77700, 3.1:1).
  static const Color amber = Color(0xFF8A5300);
  static const Color amberSoft = Color(0xFFFFF1D6);
  static const Color olive = Color(0xFF4F5D33);
  static const Color hoverDay = Color(0xFFF8F4F1);
  static const Color hoverBorder = Color(0xFFD9C4BE);
}

TextStyle _serif(double size, {Color color = _P.text}) =>
    GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w600,
    );

TextStyle _sans(
  double size, {
  Color color = _P.text,
  FontWeight weight = FontWeight.w400,
  double? spacing,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
);

// Formatos de fecha fijos: se crean una vez y no en cada celda.
final _weekdayFormat = DateFormat('EEE', 'es_ES');
final _monthFormat = DateFormat('MMM', 'es_ES');

/// Colores del estado de una cita: (acento, fondo de la etiqueta).
(Color, Color) _statusColors(String status) => switch (status) {
  'Confirmada' => (_P.greenText, _P.greenSoft),
  'Pendiente' => (_P.amber, _P.amberSoft),
  'En curso' => (_P.rose, _P.pink),
  'Finalizada' => (_P.olive, const Color(0xFFE9EDE0)),
  _ => (_P.textSoft, _P.blueSoft),
};

enum _View { daily, weekly, monthly }

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  _View _view = _View.weekly;
  DateTime _date = DateUtils.dateOnly(SpaClock.now());
  String? _workerFilter; // null = todas
  String _query = '';
  final _searchController = TextEditingController();

  static const _hours = [
    '09:00',
    '10:00',
    '11:00',
    '12:00',
    '13:00',
    '14:00',
    '15:00',
    '16:00',
    '17:00',
    '18:00',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime get _weekStart => DateUtils.addDaysToDate(_date, 1 - _date.weekday);

  void _move(int dir) {
    setState(() {
      _date = switch (_view) {
        _View.daily => DateUtils.addDaysToDate(_date, dir),
        _View.weekly => DateUtils.addDaysToDate(_date, 7 * dir),
        _View.monthly => DateTime(_date.year, _date.month + dir, 1),
      };
    });
  }

  String get _rangeLabel {
    switch (_view) {
      case _View.daily:
        return capWords(
          DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(_date),
        );
      case _View.weekly:
        final start = _weekStart;
        final end = DateUtils.addDaysToDate(start, 6);
        String fmt(DateTime d) =>
            capWords(DateFormat('d MMM', 'es_ES').format(d)).replaceAll('.', '');
        return 'Semana ${fmt(start)} - ${fmt(end)} ${end.year}';
      case _View.monthly:
        return capWords(DateFormat('MMMM y', 'es_ES').format(_date));
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) setState(() => _date = DateUtils.dateOnly(picked));
  }

  bool _matchesQuery(AppointmentModel a) {
    if (_query.isEmpty) return true;
    final q = normalize(_query);
    return normalize(a.clientName).contains(q) ||
        normalize(a.serviceName).contains(q) ||
        normalize(a.workerName).contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final workers = spaData.workers
        .where((w) => _workerFilter == null || w.name == _workerFilter)
        .toList();
    final appointments =
        spaData.appointments
            .where(
              (a) =>
                  a.status != 'Cancelada' &&
                  (_workerFilter == null || a.workerName == _workerFilter) &&
                  _matchesQuery(a),
            )
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));

    return Container(
      color: _P.bg,
      child: Column(
        children: [
          const DesktopTopBar(),
          _buildHeader(spaData.workers),
          Expanded(
            child: switch (_view) {
              _View.daily => _DailyView(
                date: _date,
                hours: _hours,
                workers: workers,
                appointments: appointments,
                onOpen: (a) => AppointmentModals.showAppointmentDetail(
                  context,
                  spaData,
                  a,
                ),
              ),
              _View.weekly => _WeeklyView(
                weekStart: _weekStart,
                workers: workers,
                appointments: appointments,
                requests: spaData.scheduleRequests
                    .where((r) => r.status == 'Aprobada')
                    .toList(),
                onOpen: (a) => AppointmentModals.showAppointmentDetail(
                  context,
                  spaData,
                  a,
                ),
              ),
              _View.monthly => _MonthlyView(
                selected: _date,
                appointments: appointments,
                onSelect: (d) => setState(() => _date = d),
                onOpen: (a) => AppointmentModals.showAppointmentDetail(
                  context,
                  spaData,
                  a,
                ),
              ),
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Encabezado + controles
  // ---------------------------------------------------------------------------
  Widget _buildHeader(List<WorkerModel> allWorkers) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
      decoration: const BoxDecoration(
        color: _P.headerBg,
        border: Border(bottom: BorderSide(color: _P.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      children: [
                        Text('Calendario de citas', style: _serif(20)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEDEBF7),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.visibility_outlined,
                                size: 10,
                                color: _P.rose,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Modo Consulta',
                                style: _sans(8.5, color: _P.textSoft),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Consulta y planificación de agenda en tiempo real',
                      style: _sans(10, color: _P.textSoft),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _ViewSwitch(
                value: _view,
                onChanged: (v) => setState(() => _view = v),
              ),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final narrow = c.maxWidth < 760;
              final left = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _NavGroup(
                    onPrev: () => _move(-1),
                    onToday: () =>
                        setState(() => _date = DateUtils.dateOnly(SpaClock.now())),
                    onNext: () => _move(1),
                  ),
                  const SizedBox(width: 8),
                  _DateChip(label: _rangeLabel, onTap: _pickDate),
                ],
              );
              final right = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: 200, child: _searchField()),
                  const SizedBox(width: 10),
                  _workerDropdown(allWorkers),
                ],
              );
              // Wrap con spaceBetween: en una línea se ve igual que un Row, y
              // si no cabe baja los filtros a la línea siguiente.
              return Wrap(
                alignment: narrow
                    ? WrapAlignment.start
                    : WrapAlignment.spaceBetween,
                spacing: 10,
                runSpacing: 10,
                children: [left, right],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _searchField() {
    return SizedBox(
      height: 32,
      child: TextField(
        controller: _searchController,
        onChanged: (v) => setState(() => _query = v.trim()),
        style: _sans(10.5),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: _P.navBg,
          hintText: 'Buscar por cliente, servicio, especialista',
          hintStyle: _sans(10.5, color: _P.muted),
          prefixIcon: const Icon(Icons.search, size: 14, color: _P.textSoft),
          prefixIconConstraints: const BoxConstraints(minWidth: 30),
          contentPadding: const EdgeInsets.symmetric(vertical: 9),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: _P.rose),
          ),
        ),
      ),
    );
  }

  Widget _workerDropdown(List<WorkerModel> all) {
    final label = _workerFilter ?? 'Todas las especialistas (${all.length})';
    return PopupMenuButton<String?>(
      tooltip: 'Filtrar por especialista',
      position: PopupMenuPosition.under,
      onSelected: (v) => setState(() => _workerFilter = v),
      itemBuilder: (_) => [
        PopupMenuItem<String?>(
          value: null,
          child: Text(
            'Todas las especialistas (${all.length})',
            style: _sans(11),
          ),
        ),
        for (final w in all)
          PopupMenuItem<String?>(
            value: w.name,
            child: Text(w.name, style: _sans(11)),
          ),
      ],
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: _P.navBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.groups_outlined, size: 14, color: _P.text),
            const SizedBox(width: 6),
            Text(label, style: _sans(10.5, weight: FontWeight.w500)),
            const SizedBox(width: 6),
            const Icon(Icons.keyboard_arrow_down, size: 15, color: _P.text),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Controles
// =============================================================================
class _ViewSwitch extends StatelessWidget {
  const _ViewSwitch({required this.value, required this.onChanged});

  final _View value;
  final ValueChanged<_View> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = {
      _View.daily: 'Diario',
      _View.weekly: 'Semanal',
      _View.monthly: 'Mensual',
    };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: _P.navBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD9E2F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in labels.entries)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                onTap: () => onChanged(e.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: value == e.key ? _P.rose : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    e.value,
                    style: _sans(
                      10.5,
                      color: value == e.key ? Colors.white : _P.text,
                      weight: value == e.key
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavGroup extends StatelessWidget {
  const _NavGroup({
    required this.onPrev,
    required this.onToday,
    required this.onNext,
  });

  final VoidCallback onPrev;
  final VoidCallback onToday;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    Widget btn(Widget child, VoidCallback onTap) => InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        child: child,
      ),
    );
    return Container(
      height: 32,
      decoration: BoxDecoration(
        color: _P.navBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFD9E2F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          btn(const Icon(Icons.chevron_left, size: 15), onPrev),
          btn(
            Text('Hoy', style: _sans(10.5, weight: FontWeight.w500)),
            onToday,
          ),
          btn(const Icon(Icons.chevron_right, size: 15), onNext),
        ],
      ),
    );
  }
}

class _DateChip extends StatelessWidget {
  const _DateChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _P.pinkSoft,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFF0DADF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_today_outlined, size: 12, color: _P.rose),
            const SizedBox(width: 8),
            Text(label, style: _sans(11, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Piezas compartidas
// =============================================================================
class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.radius = 16});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    const palette = [
      Color(0xFF8E3B46),
      Color(0xFF55613A),
      Color(0xFF7A5560),
      Color(0xFF6E5F66),
    ];
    final color = palette[name.hashCode.abs() % palette.length];
    return CircleAvatar(
      radius: radius,
      backgroundColor: color,
      child: Text(
        initials(name),
        style: _sans(
          radius * 0.62,
          color: Colors.white,
          weight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _StatusTag extends StatelessWidget {
  const _StatusTag(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _statusColors(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status == 'En curso') ...[
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              status,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: _sans(7.5, color: fg, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

/// Celda vacía ("Disponible" / "Sin citas").
class _EmptySlot extends StatelessWidget {
  const _EmptySlot({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFCFCFD),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFEDEFF3)),
      ),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: _P.muted),
            const SizedBox(height: 4),
          ],
          Text(label, style: _sans(8, color: _P.muted)),
        ],
      ),
    );
  }
}

/// Tarjeta de cita con borde izquierdo del color de su estado.
class _AptCard extends StatelessWidget {
  const _AptCard({
    required this.apt,
    required this.onTap,
    this.compact = false,
  });

  final AppointmentModel apt;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final (accent, _) = _statusColors(apt.status);
    final range = '${apt.time} - ${addMinutes(apt.time, apt.durationMinutes)}';

    final body = compact
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      range,
                      style: _sans(
                        9.5,
                        color: _P.rose,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Flexible(child: _StatusTag(apt.status)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                apt.clientName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(10, weight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                apt.serviceName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(8.5, color: _P.textSoft),
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      apt.id.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(7, color: _P.textSoft),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _StatusTag(apt.status),
                ],
              ),
              Text(
                apt.clientName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(10, weight: FontWeight.w700),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      apt.serviceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(8.5, color: _P.textSoft),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(range, style: _sans(8.5, color: _P.textSoft)),
                ],
              ),
            ],
          );

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: _P.text.withValues(alpha: 0.06),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
            decoration: BoxDecoration(
              color: apt.status == 'En curso' ? _P.pinkSoft : null,
              border: Border(left: BorderSide(color: accent, width: 3)),
            ),
            child: body,
          ),
        ),
      ),
    );
  }
}

/// Bloque de horario aprobado (capacitación, descanso, permiso).
class _BlockCard extends StatelessWidget {
  const _BlockCard(this.req);

  final ScheduleRequestModel req;

  @override
  Widget build(BuildContext context) {
    final training = req.reasonCategory.toLowerCase().contains('capacit');
    final bg = training ? const Color(0xFFEFF5E6) : const Color(0xFFF0EEF0);
    final border = training ? const Color(0xFFC9D9B3) : const Color(0xFFD8D2D6);
    final fg = training ? _P.olive : const Color(0xFF6E5F66);
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                training ? Icons.school_outlined : Icons.hotel_outlined,
                size: 11,
                color: fg,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  req.reasonCategory,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(9, color: fg, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(req.timeSlot, style: _sans(8.5, color: _P.textSoft)),
          if (req.justification.isNotEmpty)
            Text(
              req.justification,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _sans(7.5, color: _P.muted),
            ),
        ],
      ),
    );
  }
}

class _GridCard extends StatelessWidget {
  const _GridCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _P.line),
      ),
      child: child,
    );
  }
}

// =============================================================================
// Vista semanal: especialistas x días
// =============================================================================
class _WeeklyView extends StatelessWidget {
  const _WeeklyView({
    required this.weekStart,
    required this.workers,
    required this.appointments,
    required this.requests,
    required this.onOpen,
  });

  final DateTime weekStart;
  final List<WorkerModel> workers;
  final List<AppointmentModel> appointments;
  final List<ScheduleRequestModel> requests;
  final ValueChanged<AppointmentModel> onOpen;

  static const double _nameCol = 220;
  static const double _dayCol = 140;
  static const double _rowH = 146;

  @override
  Widget build(BuildContext context) {
    final days = List.generate(7, (i) => DateUtils.addDaysToDate(weekStart, i));
    final today = DateUtils.dateOnly(SpaClock.now());
    final weekEnd = days.last;

    // Se agrupan citas y permisos por (especialista, día) en una sola pasada,
    // en vez de recorrer todas las citas en cada celda.
    final aptsByCell = <(String, int), List<AppointmentModel>>{};
    final weekCount = <String, int>{};
    for (final a in appointments) {
      final day = DateUtils.dateOnly(a.date);
      if (!day.isBefore(weekStart) && !day.isAfter(weekEnd)) {
        weekCount[a.workerName] = (weekCount[a.workerName] ?? 0) + 1;
      }
      final i = days.indexWhere((d) => DateUtils.isSameDay(a.date, d));
      if (i != -1) (aptsByCell[(a.workerName, i)] ??= []).add(a);
    }
    final blocksByCell = <(String, int), List<ScheduleRequestModel>>{};
    for (final r in requests) {
      for (var i = 0; i < days.length; i++) {
        if (r.coversDay(days[i])) (blocksByCell[(r.workerName, i)] ??= []).add(r);
      }
    }
    List<AppointmentModel> aptsFor(WorkerModel w, int i) =>
        aptsByCell[(w.name, i)] ?? const [];
    List<ScheduleRequestModel> blocksFor(WorkerModel w, int i) =>
        blocksByCell[(w.name, i)] ?? const [];

    // La fila crece cuando un día tiene varias citas, para que ninguna
    // quede oculta dentro de la celda. Se calcula una vez por especialista.
    final rowHeights = <String, double>{
      for (final w in workers)
        w.name: () {
          var most = 0;
          for (var i = 0; i < days.length; i++) {
            final n = aptsFor(w, i).length + blocksFor(w, i).length;
            if (n > most) most = n;
          }
          final needed = 16.0 + most * 88 + (most > 1 ? (most - 1) * 6 : 0);
          return needed > _rowH ? needed : _rowH;
        }(),
    };
    double rowHeight(WorkerModel w) => rowHeights[w.name] ?? _rowH;

    Widget dayHeader(DateTime d) {
      final isToday = DateUtils.isSameDay(d, today);
      final dow = capWords(_weekdayFormat.format(d)).replaceAll('.', '');
      final label =
          '$dow  ${d.day} ${capWords(_monthFormat.format(d)).replaceAll('.', '')}';
      return Container(
        width: _dayCol,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isToday ? _P.pinkSoft : null,
          border: const Border(left: BorderSide(color: _P.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: _sans(
                  10.5,
                  color: isToday ? _P.rose : _P.text,
                  weight: FontWeight.w600,
                ),
              ),
            ),
            if (isToday)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: _P.rose,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  'HOY',
                  style: _sans(7, color: Colors.white, weight: FontWeight.w700),
                ),
              ),
          ],
        ),
      );
    }

    Widget workerCell(WorkerModel w) {
      final count = weekCount[w.name] ?? 0;
      return Container(
        width: _nameCol,
        height: rowHeight(w),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar(name: w.name),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(11.5, weight: FontWeight.w600),
                      ),
                      Text(
                        w.roleName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(8.5, color: _P.textSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Spacer(),
            const Divider(height: 12, color: _P.line),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Citas en semana:',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(8.5, color: _P.textSoft),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDEBF7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: _sans(8.5, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    Widget dayCell(WorkerModel w, int i) {
      final d = days[i];
      final apts = aptsFor(w, i);
      final blocks = blocksFor(w, i);
      final isToday = DateUtils.isSameDay(d, today);
      final items = <Widget>[
        for (final a in apts)
          _AptCard(apt: a, onTap: () => onOpen(a), compact: true),
        for (final b in blocks) _BlockCard(b),
      ];
      return Container(
        width: _dayCol,
        height: rowHeight(w),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: isToday ? _P.pinkSoft.withValues(alpha: 0.6) : null,
          border: const Border(left: BorderSide(color: _P.line)),
        ),
        child: items.isEmpty
            ? const SizedBox(
                height: 96,
                child: _EmptySlot(
                  label: 'Sin citas',
                  icon: Icons.event_available_outlined,
                ),
              )
            : SingleChildScrollView(
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 6),
                      items[i],
                    ],
                  ],
                ),
              ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: _GridCard(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cabecera
              Container(
                decoration: const BoxDecoration(
                  color: _P.headerBg,
                  border: Border(bottom: BorderSide(color: _P.line)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: _nameCol,
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 12,
                            color: _P.rose,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'ESPECIALISTA',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(
                                9,
                                weight: FontWeight.w700,
                                spacing: 0.4,
                              ),
                            ),
                          ),
                          Text(
                            'Semana (7d)',
                            style: _sans(8, color: _P.textSoft),
                          ),
                        ],
                      ),
                    ),
                    for (final d in days) dayHeader(d),
                  ],
                ),
              ),
              if (workers.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    'No hay especialistas para mostrar.',
                    style: _sans(11, color: _P.textSoft),
                  ),
                ),
              for (final w in workers)
                Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _P.line)),
                  ),
                  child: Row(
                    children: [
                      workerCell(w),
                      for (var i = 0; i < days.length; i++) dayCell(w, i),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Vista diaria: horas x especialistas
// =============================================================================
class _DailyView extends StatelessWidget {
  const _DailyView({
    required this.date,
    required this.hours,
    required this.workers,
    required this.appointments,
    required this.onOpen,
  });

  final DateTime date;
  final List<String> hours;
  final List<WorkerModel> workers;
  final List<AppointmentModel> appointments;
  final ValueChanged<AppointmentModel> onOpen;

  @override
  Widget build(BuildContext context) {
    final dayApts = appointments.where((a) => DateUtils.isSameDay(a.date, date)).toList();

    // Horas de la grilla: la jornada base, ampliada si hay citas que
    // empiezan antes o después.
    final base = [
      for (final h in hours) ?SpaDataService.parseMinutes(h),
    ].map((m) => m ~/ 60);
    var firstHour = base.isEmpty ? 9 : base.reduce((a, b) => a < b ? a : b);
    var lastHour = base.isEmpty ? 18 : base.reduce((a, b) => a > b ? a : b);
    for (final a in dayApts) {
      final m = SpaDataService.parseMinutes(a.time);
      if (m == null) continue;
      if (m ~/ 60 < firstHour) firstHour = m ~/ 60;
      if (m ~/ 60 > lastHour) lastHour = m ~/ 60;
    }
    final rowHours = [for (var h = firstHour; h <= lastHour; h++) h];

    Widget cell(Widget child, {double? width, bool first = false}) {
      final box = Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          border: first ? null : const Border(left: BorderSide(color: _P.line)),
        ),
        child: child,
      );
      return width != null
          ? SizedBox(width: width, child: box)
          : Expanded(child: box);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: _GridCard(
        child: Column(
          children: [
            Container(
              height: 38,
              decoration: const BoxDecoration(
                color: _P.headerBg,
                border: Border(bottom: BorderSide(color: _P.line)),
              ),
              child: Row(
                children: [
                  cell(
                    Center(
                      child: Text(
                        'HORA',
                        style: _sans(8.5, color: _P.textSoft),
                      ),
                    ),
                    width: 62,
                    first: true,
                  ),
                  for (final w in workers)
                    cell(
                      Row(
                        children: [
                          _Avatar(name: w.name, radius: 10),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              w.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(10.5, weight: FontWeight.w600),
                            ),
                          ),
                          Builder(
                            builder: (_) {
                              final n = dayApts
                                  .where((a) => a.workerName == w.name)
                                  .length;
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: n > 0 ? _P.pink : _P.blueSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '$n ${n == 1 ? 'cita' : 'citas'}',
                                  style: _sans(7.5, color: _P.textSoft),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            for (final h in rowHours)
              Builder(
                builder: (_) {
                  // Todas las citas que empiezan en esta hora, por
                  // especialista; la fila crece si alguna tiene varias.
                  final perWorker = [
                    for (final w in workers)
                      dayApts
                          .where(
                            (a) =>
                                a.workerName == w.name &&
                                SpaDataService.parseMinutes(a.time) != null &&
                                SpaDataService.parseMinutes(a.time)! ~/ 60 ==
                                    h,
                          )
                          .toList(),
                  ];
                  final slots = perWorker.fold(
                    1,
                    (m, l) => l.length > m ? l.length : m,
                  );
                  return Container(
                    height: 96.0 * slots,
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: _P.line)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        cell(
                          Center(
                            child: Text(
                              formatHm(h * 60),
                              style: _sans(9.5, weight: FontWeight.w600),
                            ),
                          ),
                          width: 62,
                          first: true,
                        ),
                        for (final match in perWorker)
                          cell(
                            match.isEmpty
                                ? const _EmptySlot(label: 'Disponible')
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (var i = 0; i < match.length; i++)
                                        Expanded(
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              top: i == 0 ? 0 : 5,
                                            ),
                                            child: _AptCard(
                                              apt: match[i],
                                              onTap: () => onOpen(match[i]),
                                            ),
                                          ),
                                        ),
                                      // Mantiene la altura de cada tarjeta
                                      // cuando otra columna tiene más citas.
                                      for (
                                        var i = match.length;
                                        i < slots;
                                        i++
                                      )
                                        const Spacer(),
                                    ],
                                  ),
                          ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// Vista mensual
// =============================================================================
class _MonthlyView extends StatelessWidget {
  const _MonthlyView({
    required this.selected,
    required this.appointments,
    required this.onSelect,
    required this.onOpen,
  });

  final DateTime selected;
  final List<AppointmentModel> appointments;
  final ValueChanged<DateTime> onSelect;
  final ValueChanged<AppointmentModel> onOpen;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(selected.year, selected.month, 1);
    final daysInMonth = DateTime(selected.year, selected.month + 1, 0).day;
    final leading = first.weekday - 1;
    final totalCells = ((leading + daysInMonth) / 7).ceil() * 7;
    final today = DateUtils.dateOnly(SpaClock.now());
    final monthLabel = capWords(DateFormat('MMMM y', 'es_ES').format(selected));

    // Citas por día contadas en una sola pasada.
    final perDay = <DateTime, int>{};
    for (final a in appointments) {
      final day = DateUtils.dateOnly(a.date);
      perDay[day] = (perDay[day] ?? 0) + 1;
    }
    int countFor(DateTime d) => perDay[d] ?? 0;

    final dayApts = appointments
        .where((a) => DateUtils.isSameDay(a.date, selected))
        .toList();
    final selectedLabel = capWords(
      DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(selected),
    );

    const weekdays = [
      'Lunes',
      'Martes',
      'Miércoles',
      'Jueves',
      'Viernes',
      'Sábado',
      'Domingo',
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GridCard(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_month_outlined,
                        size: 15,
                        color: _P.rose,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Calendario Mensual · $monthLabel',
                          style: _sans(12, weight: FontWeight.w600),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          'Haz clic en cualquier día para inspeccionar las citas agendadas',
                          textAlign: TextAlign.right,
                          style: _sans(8.5, color: _P.textSoft),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20, color: _P.line),
                  Container(
                    height: 26,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF3F4),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        for (final w in weekdays)
                          Expanded(
                            child: Center(
                              child: Text(
                                w,
                                style: _sans(9.5, color: _P.textSoft),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (var row = 0; row < totalCells ~/ 7; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        children: [
                          for (var col = 0; col < 7; col++)
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: col == 0 ? 0 : 6,
                                ),
                                child: Builder(
                                  builder: (_) {
                                    final dayNum = row * 7 + col - leading + 1;
                                    if (dayNum < 1 || dayNum > daysInMonth) {
                                      return _BlankDay(visible: dayNum < 1);
                                    }
                                    final d = DateTime(
                                      selected.year,
                                      selected.month,
                                      dayNum,
                                    );
                                    return _DayCell(
                                      day: dayNum,
                                      count: countFor(d),
                                      isToday: d == today,
                                      isSelected: DateUtils.isSameDay(d, selected),
                                      onTap: () => onSelect(d),
                                    );
                                  },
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
          const SizedBox(height: 14),
          _GridCard(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _P.pink,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Icon(
                          Icons.event_note_outlined,
                          size: 14,
                          color: _P.rose,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Citas del $selectedLabel',
                              style: _sans(12, weight: FontWeight.w600),
                            ),
                            Text(
                              'Haz clic en cualquier tarjeta para abrir la ficha de solo consulta',
                              style: _sans(8.5, color: _P.textSoft),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEDEBF7),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${dayApts.length} ${dayApts.length == 1 ? 'cita registrada' : 'citas registradas'}',
                          style: _sans(8.5, color: _P.textSoft),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22, color: _P.line),
                  if (dayApts.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      child: Center(
                        child: Text(
                          'No hay citas agendadas para este día.',
                          style: _sans(10, color: _P.textSoft),
                        ),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, c) {
                        final cols = c.maxWidth > 900
                            ? 3
                            : c.maxWidth > 560
                            ? 2
                            : 1;
                        final w = (c.maxWidth - (cols - 1) * 10) / cols;
                        return Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final a in dayApts)
                              SizedBox(
                                width: w,
                                child: _MonthAptTile(
                                  apt: a,
                                  onTap: () => onOpen(a),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BlankDay extends StatelessWidget {
  const _BlankDay({required this.visible});

  final bool visible;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 66,
      decoration: BoxDecoration(
        color: visible ? const Color(0xFFFAFBFD) : null,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

/// Día del calendario mensual: se resalta al pasar el cursor y al
/// seleccionarlo.
class _DayCell extends StatefulWidget {
  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
  });

  final int day;
  final int count;
  final bool isToday;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  State<_DayCell> createState() => _DayCellState();
}

class _DayCellState extends State<_DayCell> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.isSelected;
    final today = widget.isToday;

    final Color bg;
    final Color border;
    if (selected) {
      bg = _P.pinkSoft;
      border = _P.rose;
    } else if (_hover) {
      bg = _P.hoverDay;
      border = _P.hoverBorder;
    } else if (today) {
      bg = const Color(0xFFFFF9FA);
      border = const Color(0xFFE4B5BC);
    } else {
      bg = Colors.white;
      border = _P.line;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 66,
          padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: border, width: selected ? 1.3 : 1),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: _P.rose.withValues(alpha: 0.12),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    '${widget.day}',
                    style: _sans(
                      10,
                      color: today ? _P.rose : _P.text,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  if (today)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: _P.rose,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        'HOY',
                        style: _sans(
                          6.5,
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const Spacer(),
              if (widget.count > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _P.greenSoft,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    '${widget.count} ${widget.count == 1 ? 'cita' : 'citas'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      7.5,
                      color: _P.greenText,
                      weight: FontWeight.w600,
                    ),
                  ),
                )
              else
                Text('Sin citas', style: _sans(7, color: _P.muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthAptTile extends StatelessWidget {
  const _MonthAptTile({required this.apt, required this.onTap});

  final AppointmentModel apt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (accent, _) = _statusColors(apt.status);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _P.line),
          ),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accent, width: 3)),
            ),
            child: Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(apt.time, style: _sans(11, weight: FontWeight.w700)),
                    Text(
                      addMinutes(apt.time, apt.durationMinutes),
                      style: _sans(8.5, color: _P.textSoft),
                    ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        apt.clientName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(10.5, weight: FontWeight.w700),
                      ),
                      Text(
                        '${apt.serviceName} · ${apt.workerName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(8.5, color: _P.textSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusTag(apt.status),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
