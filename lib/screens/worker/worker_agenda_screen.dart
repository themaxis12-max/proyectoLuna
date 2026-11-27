import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/modals/appointment_modals.dart';
import '../../widgets/hover_widgets.dart';

/// Paleta del diseño Stitch aprobado ("Trabajador - Mi Agenda").
abstract final class _P {
  static const surface = Color(0xFFF7F9FF);
  static const lowest = Colors.white;
  static const low = Color(0xFFEDF4FF);
  static const container = Color(0xFFE3EFFF);
  static const high = Color(0xFFDCEAFB);
  static const highest = Color(0xFFD6E4F5);
  static const primary = Color(0xFF8B4850);
  static const secondary = Color(0xFF79545E);
  static const secondaryContainer = Color(0xFFFDCED9);
  static const onSecondaryContainer = Color(0xFF79555F);
  static const tertiary = Color(0xFF55603C);
  static const tertiaryContainer = Color(0xFF6D7953);
  static const tertiaryFixed = Color(0xFFDBE8BA);
  static const onTertiaryFixedVariant = Color(0xFF404B29);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
  static const outline = Color(0xFF857374);
  static const outlineVariant = Color(0xFFD7C1C2);
}

TextStyle _sans(
  double size, {
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  double? height,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  height: height,
);

TextStyle _serif(double size, {Color color = _P.text}) =>
    GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w600,
    );

TextStyle _caption({Color color = _P.textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w700, spacing: 0.5);

int _start(AppointmentModel a) => SpaDataService.parseMinutes(a.time) ?? 0;

String _ref(AppointmentModel a) {
  final digits = a.id.replaceAll(RegExp(r'[^0-9]'), '');
  final tail = digits.length > 3 ? digits.substring(digits.length - 3) : digits;
  return 'Ref #CITA-$tail';
}

// Formato fijo de la cabecera semanal: se crea una vez y no en cada día.
final _weekDayFormat = DateFormat('EEE d', 'es_ES');

/// Agenda del especialista (diseño Stitch): turnos del día con inicio,
/// término y cobro de cada cita, vista semanal y panel de sesión actual.
class WorkerAgendaScreen extends StatefulWidget {
  const WorkerAgendaScreen({super.key});

  @override
  State<WorkerAgendaScreen> createState() => _WorkerAgendaScreenState();
}

class _WorkerAgendaScreenState extends State<WorkerAgendaScreen> {
  late DateTime _date;
  bool _weekly = false;

  DateTime get _today {
    final n = SpaClock.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _date = _today;
  }

  void _shift(int days) => setState(() {
    _date = DateUtils.addDaysToDate(_date, _weekly ? days * 7 : days);
  });

  // ---- Acciones -----------------------------------------------------------

  void _detail(SpaDataService spa, AppointmentModel a) =>
      AppointmentModals.showAppointmentDetail(context, spa, a);

  Future<void> _pay(
    SpaDataService spa,
    AppointmentModel a, {
    bool fromFinish = false,
  }) =>
      showDialog<void>(
        context: context,
        barrierColor: const Color(0xFF25323E).withValues(alpha: 0.6),
        builder: (_) =>
            _WorkerPaymentDialog(spa: spa, apt: a, fromFinish: fromFinish),
      );

  Future<void> _startFlow(SpaDataService spa, AppointmentModel a) async {
    final clock = '${nowHm()} hrs';
    final ok = await _confirm(
      icon: Icons.play_arrow,
      color: _P.secondary,
      title: 'Iniciar Cita',
      message:
          '¿Deseas dar inicio a esta sesión con el cliente en cabina? Se registrará la marca temporal actual y la cita pasará al estado En curso.',
      rows: [
        ('Servicio:', a.serviceName),
        ('Cliente:', a.clientName),
        ('Hora programada:', timeRange(a.time, a.durationMinutes)),
        ('Hora actual de inicio:', clock),
      ],
      confirmIcon: Icons.check,
      confirmLabel: 'Confirmar e Iniciar',
    );
    if (!ok || !mounted) return;
    // Mismas reglas que el resto de la app: el cambio pasa por changeStatus.
    final reason = spa.changeStatus(a.id, 'En curso');
    if (reason != null) {
      showWorkerToast(context, reason);
      return;
    }
    final time = _current(spa, a).startedAt ?? nowHm();
    showWorkerToast(
      context,
      'Cita ${_ref(a)} iniciada exitosamente a las $time hrs',
    );
  }

  /// Versión vigente de la cita (pudo cambiar mientras había un diálogo
  /// abierto).
  AppointmentModel _current(SpaDataService spa, AppointmentModel a) =>
      spa.appointments.where((x) => x.id == a.id).firstOrNull ?? a;

  Future<void> _finishFlow(SpaDataService spa, AppointmentModel a) async {
    a = _current(spa, a);
    if (a.balanceDue > 0) {
      showWorkerToast(
        context,
        'No se puede finalizar la atención: existe un saldo pendiente de ${money.format(a.balanceDue)}. Registra el pago para continuar.',
      );
      await _pay(spa, a, fromFinish: true);
      if (!mounted) return;
      // Como en el diseño: si con el pago quedó saldada y sigue En curso,
      // se continúa con la confirmación de término.
      a = _current(spa, a);
      if (a.status != 'En curso' || a.balanceDue > 0) return;
    }
    final clock = '${nowHm()} hrs';
    final ok = await _confirm(
      icon: Icons.task_alt,
      color: _P.primary,
      title: 'Finalizar Atención',
      message:
          'La sesión ha concluido exitosamente y el servicio se encuentra 100% Pagado (\$0 saldo).',
      rows: [
        ('Servicio:', a.serviceName),
        ('Cliente:', a.clientName),
        ('Hora de inicio real:', a.startedAt == null ? '--' : '${a.startedAt} hrs'),
        ('Hora de término:', clock),
        ('Estado de pago:', 'Pagado (\$0 Saldo)'),
      ],
      confirmIcon: Icons.done_all,
      confirmLabel: 'Confirmar y Finalizar',
    );
    if (!ok || !mounted) return;
    final reason = spa.changeStatus(a.id, 'Finalizada');
    if (reason != null) {
      showWorkerToast(context, reason);
      return;
    }
    final time = _current(spa, a).finishedAt ?? nowHm();
    showWorkerToast(
      context,
      'Cita finalizada con éxito a las $time hrs. Atención completada.',
    );
  }

  Future<bool> _confirm({
    required IconData icon,
    required Color color,
    required String title,
    required String message,
    required List<(String, String)> rows,
    required IconData confirmIcon,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.6),
      builder: (ctx) => Dialog(
        backgroundColor: _P.lowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(
                  color: _P.low,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 20, color: color),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(title, style: _serif(18))),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      color: _P.textVariant,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(message, style: _sans(13, height: 1.5)),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _P.low,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _P.outlineVariant.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        children: [
                          for (final r in rows)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                children: [
                                  Text(r.$1, style: _sans(13)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      r.$2,
                                      textAlign: TextAlign.right,
                                      overflow: TextOverflow.ellipsis,
                                      style: _sans(
                                        13,
                                        color: _P.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: Text(
                            'Cancelar',
                            style: _sans(12, weight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _Btn(
                          icon: confirmIcon,
                          label: confirmLabel,
                          bg: color,
                          fg: Colors.white,
                          onTap: () => Navigator.of(ctx).pop(true),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return result ?? false;
  }

  // ---- Construcción -------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spa = context.watch<SpaDataService>();
    final user = auth.currentUser;
    final worker = spa.workerForUser(id: user?.id, name: user?.name);
    final workerName = worker?.name ?? user?.name ?? '';
    final role = worker?.roleName ?? auth.currentUser?.roleDisplayName ?? '';

    final mine =
        spa.appointments
            .where((a) => a.workerName == workerName && a.status != 'Cancelada')
            .toList()
          ..sort((a, b) => _start(a).compareTo(_start(b)));
    final dayList = mine.where((a) => DateUtils.isSameDay(a.date, _date)).toList();
    final todayList = mine.where((a) => DateUtils.isSameDay(a.date, _today)).toList();
    final isToday = DateUtils.isSameDay(_date, _today);
    final minutes = dayList.fold<int>(0, (s, a) => s + a.durationMinutes);

    // Sesión actual: la de hoy o, si quedó abierta, una En curso de un día
    // anterior (para poder finalizarla).
    final current =
        todayList.where((a) => a.status == 'En curso').firstOrNull ??
        mine
            .where((a) => a.status == 'En curso' && a.date.isBefore(_today))
            .firstOrNull;
    final next = todayList.where((a) => a.status == 'Confirmada').firstOrNull;

    final weekStart = DateUtils.addDaysToDate(_date, 1 - _date.weekday);

    return Container(
      color: _P.surface,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final wide = box.maxWidth >= 980;
                final main = _weekly
                    ? _weekView(spa, mine, weekStart)
                    : _dayView(spa, dayList, isToday);
                final side = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _currentCard(spa, current),
                    const SizedBox(height: 14),
                    _nextCard(spa, next),
                  ],
                );
                return ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 20,
                  ),
                  children: [
                    _banner(workerName, role),
                    const SizedBox(height: 20),
                    _toolbar(dayList.length, minutes, isToday, weekStart),
                    const SizedBox(height: 20),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 9, child: main),
                          const SizedBox(width: 20),
                          Expanded(flex: 3, child: side),
                        ],
                      )
                    else ...[
                      main,
                      const SizedBox(height: 20),
                      side,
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

  Widget _card({required Widget child, EdgeInsets? padding, Color? color}) =>
      Container(
        padding: padding ?? const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color ?? _P.lowest,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0D000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: child,
      );

  Widget _banner(String workerName, String role) {
    final shortRole = role.split(' ').first;
    return _card(
      color: _P.low,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 14,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _P.highest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.calendar_month,
                  size: 22,
                  color: _P.primary,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'AGENDA DE ASIGNACIONES',
                        style: _caption(color: _P.primary),
                      ),
                      const SizedBox(width: 4),
                      const CircleAvatar(
                        radius: 2,
                        backgroundColor: _P.outlineVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        shortRole.isEmpty
                            ? workerName
                            : '$workerName · $shortRole',
                        style: _sans(10, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                  Text('Turnos y Rituales Asignados', style: _serif(22)),
                ],
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 576),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.info_outline,
                    size: 20,
                    color: _P.secondary,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'Panel de atención y cobro directo del especialista. Consulta en recepción ante cualquier requerimiento de jornada o cabina.',
                      style: _sans(13, height: 1.25),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(int count, int minutes, bool isToday, DateTime weekStart) {
    final label = _weekly
        ? 'Semana ${DateFormat('d MMM', 'es_ES').format(weekStart)} - ${DateFormat('d MMM y', 'es_ES').format(DateUtils.addDaysToDate(weekStart, 5))}'
        : capWords(DateFormat("d 'de' MMMM 'de' y", 'es_ES').format(_date));

    Widget navBtn(IconData icon, String tip, VoidCallback onTap) => Tooltip(
      message: tip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(icon, size: 18, color: _P.textVariant),
        ),
      ),
    );

    Widget tab(String text, IconData icon, bool selected, VoidCallback onTap) =>
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? _P.secondary : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18,
                  color: selected ? Colors.white : _P.textVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  text,
                  style: _sans(
                    12,
                    weight: FontWeight.w600,
                    color: selected ? Colors.white : _P.textVariant,
                  ),
                ),
              ],
            ),
          ),
        );

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 14,
      children: [
        _card(
          padding: const EdgeInsets.all(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _date = _today),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: _P.high,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Hoy',
                    style: _sans(12, color: _P.text, weight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              navBtn(Icons.chevron_left, 'Anterior', () => _shift(-1)),
              const SizedBox(width: 8),
              const Icon(Icons.event, size: 18, color: _P.primary),
              const SizedBox(width: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 190),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: _sans(15, color: _P.text, weight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              navBtn(Icons.chevron_right, 'Siguiente', () => _shift(1)),
            ],
          ),
        ),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 8,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: _P.high.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isToday ? 'CITAS ASIGNADAS HOY:' : 'CITAS ASIGNADAS:',
                    style: _caption(),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$count ${count == 1 ? 'Sesión' : 'Sesiones'}',
                    style: _sans(
                      15,
                      color: _P.primary,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('•', style: _sans(10, color: _P.outlineVariant)),
                  const SizedBox(width: 8),
                  Text(
                    '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m de atención',
                    style: _sans(13),
                  ),
                ],
              ),
            ),
            _card(
              padding: const EdgeInsets.all(4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  tab(
                    'Vista Diaria',
                    Icons.view_day_outlined,
                    !_weekly,
                    () => setState(() => _weekly = false),
                  ),
                  tab(
                    'Vista Semanal',
                    Icons.calendar_view_week,
                    _weekly,
                    () => setState(() => _weekly = true),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ---- Vista diaria -------------------------------------------------------

  Widget _dayView(SpaDataService spa, List<AppointmentModel> list, bool today) {
    Widget dot(Color c, String t, {double size = 10}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(t, style: _sans(10, weight: FontWeight.w600)),
      ],
    );

    final children = <Widget>[
      _card(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 14,
          runSpacing: 8,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      today ? 'JORNADA ACTIVA' : 'JORNADA',
                      style: _caption(color: _P.tertiary),
                    ),
                    Text(
                      capWords(DateFormat("EEEE, d 'de' MMMM", 'es_ES').format(_date)),
                      style: _serif(18),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _P.tertiaryFixed.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'Turno Mañana / Tarde',
                    style: _sans(
                      11,
                      color: _P.onTertiaryFixedVariant,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              runSpacing: 4,
              children: [
                dot(_P.secondary, 'En curso'),
                dot(_P.tertiaryContainer, 'Confirmada'),
                dot(_P.outlineVariant, 'Finalizada'),
                Text('|', style: _sans(12, color: _P.outlineVariant)),
                dot(const Color(0xFF10B981), 'Pagado', size: 8),
                dot(const Color(0xFFF59E0B), 'Saldo Pendiente', size: 8),
              ],
            ),
          ],
        ),
      ),
    ];

    if (list.isEmpty) {
      children.add(
        _card(
          padding: const EdgeInsets.all(32),
          child: Center(
            child: Text(
              'No tienes citas asignadas para este día.',
              style: _sans(13),
            ),
          ),
        ),
      );
    }

    for (var i = 0; i < list.length; i++) {
      final a = list[i];
      if (i > 0) {
        // Pausa de colación: primer hueco de 60 min o más al mediodía.
        final prevEnd = _start(list[i - 1]) + list[i - 1].durationMinutes;
        if (_start(a) - prevEnd >= 60 && prevEnd >= 12 * 60 && prevEnd <= 15 * 60) {
          children.add(_breakRow(prevEnd));
        }
      }
      children.add(_aptCard(spa, a, i + 1, today));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          children[i],
        ],
      ],
    );
  }

  Widget _breakRow(int from) => Container(
    margin: const EdgeInsets.symmetric(vertical: 4),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: _P.low.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _P.outlineVariant.withValues(alpha: 0.2)),
    ),
    child: Row(
      children: [
        const Icon(Icons.restaurant, size: 18, color: _P.textVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Hora de comida y descanso',
            style: _sans(15, weight: FontWeight.w600),
          ),
        ),
        Text(
          '${formatHm(from)} - ${formatHm(from + 60)} · 60 min',
          style: _sans(11, weight: FontWeight.w500),
        ),
      ],
    ),
  );

  Widget _statusBadge(String status) {
    final (Color bg, Color fg, IconData? icon) = switch (status) {
      'Finalizada' => (_P.container, _P.textVariant, Icons.check_circle_outline),
      'En curso' => (_P.secondaryContainer, _P.onSecondaryContainer, null),
      'Pendiente' => (const Color(0xFFFEF3C7), const Color(0xFF78350F), Icons.schedule),
      _ => (
        _P.tertiaryFixed.withValues(alpha: 0.6),
        _P.onTertiaryFixedVariant,
        Icons.task_alt,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 14, color: fg)
          else
            const CircleAvatar(radius: 4, backgroundColor: _P.secondary),
          const SizedBox(width: 5),
          Text(
            status,
            style: _sans(
              12,
              color: fg,
              weight: status == 'En curso' ? FontWeight.w700 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _payBadge(AppointmentModel a) {
    final (Color bg, Color fg, Color border, IconData icon, String text) =
        a.balanceDue <= 0
        ? (
            const Color(0xFFD1FAE5),
            const Color(0xFF065F46),
            const Color(0xFFA7F3D0),
            Icons.done,
            'Pagado',
          )
        : a.amountPaid > 0
        ? (
            const Color(0xFFFEF3C7),
            const Color(0xFF78350F),
            const Color(0xFFFDE68A),
            Icons.pending_outlined,
            'Parcial (${money.format(a.balanceDue)})',
          )
        : (
            const Color(0xFFFFE4E6),
            const Color(0xFF9F1239),
            const Color(0xFFFECDD3),
            Icons.error_outline,
            'Pendiente (${money.format(a.balanceDue)})',
          );
    return Tooltip(
      message: 'Saldo: ${money.format(a.balanceDue)}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(11, color: fg, weight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _aptCard(SpaDataService spa, AppointmentModel a, int turn, bool today) {
    final active = a.status == 'En curso';
    final done = a.status == 'Finalizada';
    final bar = active
        ? _P.secondary
        : done
        ? _P.outlineVariant
        : _P.tertiary;

    final actions = <Widget>[
      if (done)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.done_all, size: 14, color: _P.outline),
              const SizedBox(width: 4),
              Text(
                'Concluida',
                style: _sans(12, color: _P.outline, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      if (!done && a.balanceDue > 0)
        _Btn(
          icon: Icons.credit_card,
          label: 'Cobrar',
          bg: _P.primary.withValues(alpha: 0.1),
          fg: _P.primary,
          onTap: () => _pay(spa, a),
        ),
      // Una cita En curso de un día anterior también puede finalizarse.
      if (active)
        _Btn(
          icon: Icons.task_alt,
          label: 'Finalizar cita',
          bg: _P.primary,
          fg: Colors.white,
          onTap: () => _finishFlow(spa, a),
        ),
      if (a.status == 'Confirmada' && today)
        _Btn(
          icon: Icons.play_arrow,
          label: 'Iniciar cita',
          bg: _P.secondary,
          fg: Colors.white,
          onTap: () => _startFlow(spa, a),
        ),
      Tooltip(
        message: 'Ver ficha',
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _detail(spa, a),
          child: const Padding(
            padding: EdgeInsets.all(4),
            child: Icon(Icons.chevron_right, size: 18, color: _P.textVariant),
          ),
        ),
      ),
    ];

    return Opacity(
      opacity: done ? 0.8 : 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _detail(spa, a),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: _P.lowest,
            borderRadius: BorderRadius.circular(12),
            border: active
                ? Border.all(
                    color: _P.secondary.withValues(alpha: 0.4),
                    width: 2,
                  )
                : null,
            boxShadow: [
              BoxShadow(
                color: Color(active ? 0x1A000000 : 0x0D000000),
                blurRadius: active ? 6 : 2,
                offset: Offset(0, active ? 4 : 1),
              ),
            ],
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 6, color: bar),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 110,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                timeRange(a.time, a.durationMinutes),
                                style: _sans(
                                  15,
                                  color: active ? _P.primary : _P.text,
                                  weight: active
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Duración: ${a.durationMinutes} min',
                                style: _sans(
                                  10,
                                  color: active ? _P.primary : _P.textVariant,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              if (a.startedAt != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'Inicio: ${a.startedAt} hrs',
                                    style: _sans(10),
                                  ),
                                ),
                              if (a.finishedAt != null)
                                Text(
                                  'Fin: ${a.finishedAt} hrs',
                                  style: _sans(10),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 2,
                                children: [
                                  Text(
                                    a.serviceName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: _serif(18),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _P.high,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(_ref(a), style: _caption()),
                                  ),
                                  Text.rich(
                                    TextSpan(
                                      text: '· Cliente: ',
                                      children: [
                                        TextSpan(
                                          text: a.clientName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    style: _sans(
                                      12,
                                      color: _P.text,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    Icons.tune,
                                    size: 15,
                                    color: active ? _P.secondary : _P.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      a.notes,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _sans(13),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    alignment: WrapAlignment.end,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      _payBadge(a),
                                      _statusBadge(a.status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text.rich(
                                    TextSpan(
                                      text: 'Turno T-$turn',
                                      style: _sans(
                                        10,
                                        color: _P.outline,
                                        weight: FontWeight.w600,
                                      ),
                                      children: [
                                        TextSpan(
                                          text: '  •  ',
                                          style: _sans(
                                            12,
                                            color: _P.outlineVariant,
                                          ),
                                        ),
                                        TextSpan(
                                          text: money.format(a.totalAmount),
                                          style: _sans(
                                            12,
                                            color: _P.text,
                                            weight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: actions,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- Vista semanal ------------------------------------------------------

  Widget _weekView(
    SpaDataService spa,
    List<AppointmentModel> mine,
    DateTime weekStart,
  ) {
    final days = [for (var i = 0; i < 6; i++) DateUtils.addDaysToDate(weekStart, i)];
    List<AppointmentModel> of(DateTime d) =>
        mine.where((a) => DateUtils.isSameDay(a.date, d)).toList();

    Widget mini(AppointmentModel a) {
      final active = a.status == 'En curso';
      final done = a.status == 'Finalizada';
      return Opacity(
        opacity: done ? 0.8 : 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _detail(spa, a),
          child: Container(
            margin: const EdgeInsets.only(bottom: 4),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: active
                  ? _P.secondaryContainer
                  : done
                  ? _P.container
                  : _P.highest,
              borderRadius: BorderRadius.circular(8),
              border: active ? Border.all(color: _P.secondary) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        timeRange(a.time, a.durationMinutes),
                        overflow: TextOverflow.ellipsis,
                        style: _sans(10, weight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      money.format(
                        a.balanceDue > 0 ? a.balanceDue : a.totalAmount,
                      ),
                      style: _sans(
                        10,
                        color: _P.primary,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  a.serviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    11,
                    color: active ? _P.onSecondaryContainer : _P.text,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_ref(a)} · ${a.status}',
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          10,
                          color: active
                              ? _P.primary
                              : done
                              ? _P.outline
                              : _P.tertiary,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      a.balanceDue > 0 ? 'Saldo' : '✓',
                      style: _sans(
                        10,
                        color: a.balanceDue > 0
                            ? const Color(0xFFB45309)
                            : const Color(0xFF047857),
                        weight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    return _card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 800,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _P.low.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: const EdgeInsets.all(4),
                          decoration: DateUtils.isSameDay(d, _today)
                              ? BoxDecoration(
                                  color: _P.highest,
                                  borderRadius: BorderRadius.circular(6),
                                )
                              : null,
                          child: Column(
                            children: [
                              Text(
                                '${_weekDayFormat.format(d).replaceAll('.', '').toUpperCase()}${DateUtils.isSameDay(d, _today) ? ' (HOY)' : ''}',
                                style: _caption(
                                  color: DateUtils.isSameDay(d, _today)
                                      ? _P.primary
                                      : _P.textVariant,
                                ),
                              ),
                              Text(
                                '${of(d).length} ${of(d).length == 1 ? 'Cita' : 'Citas'}',
                                style: _sans(
                                  11,
                                  color: DateUtils.isSameDay(d, _today)
                                      ? _P.primary
                                      : _P.outline,
                                  weight: DateUtils.isSameDay(d, _today)
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 460),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final d in days)
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          padding: DateUtils.isSameDay(d, _today)
                              ? const EdgeInsets.all(4)
                              : EdgeInsets.zero,
                          decoration: DateUtils.isSameDay(d, _today)
                              ? BoxDecoration(
                                  color: _P.high.withValues(alpha: 0.3),
                                  borderRadius: BorderRadius.circular(8),
                                )
                              : null,
                          child: Column(children: of(d).map(mini).toList()),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---- Panel derecho ------------------------------------------------------

  Widget _currentCard(SpaDataService spa, AppointmentModel? a) {
    Widget field(String label, String value, {Color color = _P.text}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: _sans(10, weight: FontWeight.w600)),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _sans(12, color: color, weight: FontWeight.w700),
        ),
      ],
    );

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Sesión Actual',
                  style: _sans(15, color: _P.text, weight: FontWeight.w600),
                ),
              ),
              if (a != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _P.secondaryContainer,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircleAvatar(
                        radius: 3,
                        backgroundColor: _P.secondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Activa',
                        style: _caption(color: _P.onSecondaryContainer),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (a == null)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _P.low,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'No hay ninguna sesión en curso en este momento.',
                style: _sans(13),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _P.low,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _P.secondary.withValues(alpha: 0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Text(a.serviceName, style: _serif(18)),
                      _payBadge(a),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(child: field('Horario', timeRange(a.time, a.durationMinutes))),
                      Expanded(
                        child: field('Duración', '${a.durationMinutes} minutos'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: field('Cliente', a.clientName)),
                      Expanded(
                        child: field(
                          'Inicio Real',
                          a.startedAt == null ? '--' : '${a.startedAt} hrs',
                          color: _P.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: _P.lowest,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _P.outlineVariant.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.tune,
                              size: 14,
                              color: _P.secondary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'INDICACIÓN DE CABINA',
                                style: _caption(color: _P.secondary),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(a.notes, style: _sans(13, height: 1.5)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (a.balanceDue > 0) ...[
                    _Btn(
                      icon: Icons.credit_card,
                      label:
                          'Cobrar Saldo Pendiente (${money.format(a.balanceDue)})',
                      bg: _P.primary.withValues(alpha: 0.1),
                      fg: _P.primary,
                      expand: true,
                      onTap: () => _pay(spa, a),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _Btn(
                    icon: Icons.task_alt,
                    label: 'Finalizar Cita Actual',
                    bg: _P.primary,
                    fg: Colors.white,
                    expand: true,
                    bold: true,
                    onTap: () => _finishFlow(spa, a),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _nextCard(SpaDataService spa, AppointmentModel? a) => _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Próximo Ritual',
                style: _sans(15, color: _P.text, weight: FontWeight.w600),
              ),
            ),
            if (a != null)
              Text('${a.time} hrs', style: _caption(color: _P.tertiary)),
          ],
        ),
        const SizedBox(height: 14),
        if (a == null)
          Text('No quedan rituales confirmados para hoy.', style: _sans(13))
        else ...[
          Text(
            a.serviceName,
            style: _sans(15, color: _P.text, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              Text(
                '${timeRange(a.time, a.durationMinutes)} (${a.durationMinutes}m)',
                style: _sans(12, weight: FontWeight.w600),
              ),
              Text('•', style: _sans(12)),
              Text(
                _ref(a),
                style: _sans(12, color: _P.primary, weight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text.rich(
            TextSpan(
              text: 'Cliente: ',
              children: [
                TextSpan(
                  text: a.clientName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            style: _sans(12, color: _P.text),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: _P.low,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: _P.outlineVariant.withValues(alpha: 0.2),
              ),
            ),
            child: Text(a.notes, style: _sans(10, weight: FontWeight.w600)),
          ),
          const SizedBox(height: 12),
          _Btn(
            icon: Icons.play_arrow,
            label: 'Iniciar Ahora',
            bg: _P.high,
            fg: _P.text,
            expand: true,
            onTap: () => _startFlow(spa, a),
          ),
        ],
      ],
    ),
  );
}

class _Btn extends StatelessWidget {
  const _Btn({
    required this.icon,
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.expand = false,
    this.bold = false,
  });

  final IconData icon;
  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  final bool expand;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: fg),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: _sans(
                    12,
                    color: fg,
                    weight: bold ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Registrar Cobro / Abono" del especialista (diseño Stitch, Mi Agenda).
class _WorkerPaymentDialog extends StatefulWidget {
  const _WorkerPaymentDialog({
    required this.spa,
    required this.apt,
    required this.fromFinish,
  });

  final SpaDataService spa;
  final AppointmentModel apt;

  /// true cuando se abre al intentar finalizar con saldo pendiente.
  final bool fromFinish;

  @override
  State<_WorkerPaymentDialog> createState() => _WorkerPaymentDialogState();
}

class _WorkerPaymentDialogState extends State<_WorkerPaymentDialog> {
  static const _methods = [
    ('Tarjeta (POS)', 'Tarjeta', 'POS / Débito / Crédito', Icons.credit_card),
    ('Transferencia', 'Transferencia', 'Banco / App', Icons.sync_alt),
    ('Efectivo Caja', 'Efectivo', 'Billetes / Caja', Icons.payments_outlined),
  ];

  late final _amount = TextEditingController(
    text: moneyInput(widget.apt.balanceDue),
  );
  String _method = _methods.first.$1;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final apt = widget.apt;
    // Formato mexicano: "1,250.50" se lee como 1250.5.
    final amount = parseMoney(_amount.text);
    if (amount <= 0) {
      showWorkerToast(context, 'Por favor ingresa un monto válido mayor a cero');
      return;
    }
    if (amount > apt.balanceDue) {
      showWorkerToast(
        context,
        'El monto no puede superar el saldo pendiente de ${money.format(apt.balanceDue)}',
      );
      return;
    }
    final label = _methods.firstWhere((m) => m.$1 == _method).$2;
    final rejected = widget.spa.registerPayment(
      appointmentId: apt.id,
      amount: amount,
      paymentMethod: _method,
      type: amount >= apt.balanceDue ? 'Saldo Restante' : 'Abono',
      notes: 'Cobro registrado por la especialista en cabina.',
    );
    if (rejected != null) {
      showWorkerToast(context, rejected);
      return;
    }
    final toastContext = Navigator.of(context).context;
    Navigator.of(context).pop();
    showWorkerToast(
      toastContext,
      label.toLowerCase().contains('efectivo')
          ? 'Cobro de ${money.format(amount)} en efectivo registrado: queda '
                'por validar hasta que la administración confirme que llegó a caja.'
          : 'Pago de ${money.format(amount)} registrado exitosamente ($label).',
    );
  }

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(label, style: _sans(13)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: _sans(13, color: _P.text, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    return Dialog(
      backgroundColor: _P.lowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 512, maxHeight: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
              color: _P.low,
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: _P.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.point_of_sale,
                      size: 20,
                      color: _P.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Registrar Cobro / Abono', style: _serif(18)),
                        Text(
                          '${_ref(apt)} · ${apt.clientName}',
                          style: _caption(color: _P.primary),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    color: _P.textVariant,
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
                    if (widget.fromFinish)
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFFDE68A)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 20,
                              color: Color(0xFFB45309),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  text:
                                      'Finalización bloqueada por saldo pendiente: ',
                                  style: _sans(
                                    12,
                                    color: const Color(0xFF78350F),
                                    weight: FontWeight.w700,
                                  ),
                                  children: [
                                    TextSpan(
                                      text:
                                          'Para poder marcar la cita como finalizada, es obligatorio registrar el cobro del saldo restante de ${money.format(apt.balanceDue)}.',
                                      style: _sans(
                                        12,
                                        color: const Color(0xFF78350F),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _P.low,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _P.outlineVariant.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Column(
                        children: [
                          row('Cliente:', apt.clientName),
                          row('Servicio:', apt.serviceName),
                          row('Precio total:', money.format(apt.totalAmount)),
                          row(
                            'Pagado a la fecha:',
                            money.format(apt.amountPaid),
                          ),
                          const Divider(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Saldo Pendiente Actual',
                                  style: _sans(
                                    13,
                                    color: _P.text,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                money.format(apt.balanceDue),
                                style: _sans(
                                  18,
                                  color: _P.primary,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Monto a cobrar (MXN) *',
                      style: _sans(12, color: _P.text, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: _amount,
                      keyboardType: TextInputType.number,
                      style: _sans(15, color: _P.text, weight: FontWeight.w700),
                      decoration: InputDecoration(
                        prefixText: '\$ ',
                        hintText: 'Ej: 300',
                        isDense: true,
                        filled: true,
                        fillColor: _P.low,
                        prefixIcon: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 18,
                          color: _P.textVariant,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Autocompletado con el saldo total pendiente. Puedes ingresar un abono parcial.',
                      style: _sans(10, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Método de Cobro en Cabina / Recepción *',
                      style: _sans(12, color: _P.text, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        for (var i = 0; i < _methods.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () =>
                                  setState(() => _method = _methods[i].$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: _method == _methods[i].$1
                                      ? _P.primary.withValues(alpha: 0.08)
                                      : _P.lowest,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: _method == _methods[i].$1
                                        ? _P.primary
                                        : _P.outlineVariant.withValues(
                                            alpha: 0.5,
                                          ),
                                    width: _method == _methods[i].$1 ? 2 : 1,
                                  ),
                                ),
                                child: Column(
                                  children: [
                                    Icon(
                                      _methods[i].$4,
                                      size: 22,
                                      color: _method == _methods[i].$1
                                          ? _P.primary
                                          : _P.textVariant,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _methods[i].$2,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _sans(
                                        12,
                                        color: _P.text,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      _methods[i].$3,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _sans(10),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 14,
                          color: _P.textVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            'Selecciona obligatoriamente Tarjeta, Transferencia o Efectivo antes de confirmar.',
                            style: _sans(10, weight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text('HISTORIAL DE PAGOS DE LA CITA', style: _caption()),
                    const SizedBox(height: 4),
                    if (apt.payments.isEmpty)
                      Text('Sin movimientos aún.', style: _sans(12)),
                    for (final p in apt.payments)
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _P.low.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${p.paymentMethod} (${p.type})',
                                    style: _sans(
                                      12,
                                      color: _P.text,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    DateFormat('dd/MM/yyyy HH:mm').format(p.date),
                                    style: _sans(10),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '+${money.format(p.amount)}',
                              style: _sans(
                                12,
                                color: const Color(0xFF047857),
                                weight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancelar',
                      style: _sans(12, weight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _Btn(
                    icon: Icons.save_outlined,
                    label: 'Registrar Pago',
                    bg: _P.primary,
                    fg: Colors.white,
                    onTap: _submit,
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
