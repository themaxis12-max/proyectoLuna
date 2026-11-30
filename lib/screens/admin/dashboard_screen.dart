import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/modals/appointment_modals.dart';

/// Paleta local del "Inicio / Resumen Operativo" (diseño Stitch).
class _P {
  static const Color bg = Color(0xFFF4F7FB);
  static const Color card = Colors.white;
  static const Color soft = Color(0xFFEEF3FB); // azul muy claro
  static const Color softBlue = Color(0xFFE1E9F8);
  static const Color text = Color(0xFF1B2430);
  static const Color textSoft = Color(0xFF5B6472);
  static const Color rose = AppColors.primary;
  static const Color pink = Color(0xFFFFDDE2);
  static const Color pinkSoft = Color(0xFFFFEEF0);
  static const Color olive = Color(0xFF4F5D33);
  static const Color greenSoft = Color(0xFFDDE9C9);
  static const Color greenText = Color(0xFF3F5A2A);
  static const Color line = Color(0xFFE8EDF3);
  static const Color red = Color(0xFFC0392B);
}

TextStyle _serif(double size, {Color color = _P.text, FontWeight? weight}) =>
    GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: weight ?? FontWeight.w500,
    );

TextStyle _sans(
  double size, {
  Color color = _P.textSoft,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  FontStyle? style,
  double? height,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  fontStyle: style,
  height: height,
);

class DashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;

  const DashboardScreen({super.key, this.onNavigateTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _filters = [
    ('Todas', null),
    ('En curso', 'En curso'),
    ('Confirmadas', 'Confirmada'),
    ('Pendientes', 'Pendiente'),
    ('Finalizadas', 'Finalizada'),
    ('Canceladas', 'Cancelada'),
  ];

  String _selectedFilter = 'Todas';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final auth = context.watch<AuthService>();
    final now = SpaClock.now();
    final today = DateTime(now.year, now.month, now.day);
    bool isToday(DateTime d) => DateUtils.isSameDay(d, now);

    final todayAppointments =
        spaData.appointments.where((a) => isToday(a.date)).toList()
          ..sort((a, b) => a.time.compareTo(b.time));

    int countStatus(String status) =>
        todayAppointments.where((a) => a.status == status).length;

    final statusFilter = _filters.firstWhere((f) => f.$1 == _selectedFilter).$2;
    final query = normalize(_search.trim());
    final filtered = todayAppointments.where((a) {
      if (statusFilter != null && a.status != statusFilter) return false;
      if (query.isEmpty) return true;
      return normalize(a.clientName).contains(query) ||
          normalize(a.serviceName).contains(query) ||
          normalize(a.workerName).contains(query);
    }).toList();

    final upcoming =
        spaData.appointments
            .where(
              (a) =>
                  !a.date.isBefore(DateUtils.addDaysToDate(today, 1)) &&
                  a.status != 'Cancelada',
            )
            .toList()
          ..sort((a, b) {
            final byDate = a.date.compareTo(b.date);
            return byDate != 0 ? byDate : a.time.compareTo(b.time);
          });

    final inProgress = todayAppointments
        .where((a) => a.status == 'En curso')
        .toList();
    final pendingRequests = spaData.scheduleRequests
        .where((r) => r.status == 'Pendiente')
        .toList();
    final firstName = (auth.currentUser?.name ?? 'Elena').split(' ').first;

    return Container(
      color: _P.bg,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WelcomeCard(firstName: firstName),
                  const SizedBox(height: 16),
                  _buildKpis(
                    // Las canceladas no cuentan como citas del día.
                    total: todayAppointments
                        .where((a) => a.status != 'Cancelada')
                        .length,
                    completed: countStatus('Finalizada'),
                    pending: countStatus('Pendiente'),
                    inProgress: inProgress,
                    pendingRequests: pendingRequests.length,
                    // Igual que Solicitudes: el conflicto se recalcula con
                    // la agenda actual, no con el detectado al crearla.
                    conflicts: pendingRequests
                        .where(spaData.hasLeaveConflict)
                        .length,
                  ),
                  // Cobros en efectivo por confirmar y citas sin
                  // especialista tras un permiso: requieren a la
                  // administración.
                  _AttentionCard(spa: spaData),
                  const SizedBox(height: 16),
                  _buildTodayCard(
                    context,
                    spaData,
                    todayAppointments,
                    filtered,
                  ),
                  const SizedBox(height: 16),
                  _buildUpcomingCard(upcoming.take(3).toList()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KPIs
  // ---------------------------------------------------------------------------
  Widget _buildKpis({
    required int total,
    required int completed,
    required int pending,
    required List<AppointmentModel> inProgress,
    required int pendingRequests,
    required int conflicts,
  }) {
    final active = inProgress.isNotEmpty ? inProgress.first : null;

    final cards = [
      _KpiCard(
        title: 'CITAS DE HOY',
        icon: Icons.calendar_month_outlined,
        iconBg: _P.softBlue,
        iconColor: const Color(0xFF34506F),
        value: '$total',
        valueLabel: 'programadas',
        footer: Row(
          children: [
            Container(
              width: 5,
              height: 5,
              decoration: const BoxDecoration(
                color: _P.greenText,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
            // Con la letra mínima de 12 px pueden no caber los dos textos
            // completos: se recortan en vez de desbordarse.
            Flexible(
              child: Text(
                '$completed completadas',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(8.5, color: _P.text, weight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            const Spacer(),
            Flexible(
              child: Text(
                '$pending pendientes',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: _sans(8.5, color: _P.text, weight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
      _KpiCard(
        title: 'SERVICIOS EN CURSO',
        icon: Icons.spa_outlined,
        iconBg: _P.pink,
        iconColor: _P.rose,
        value: '${inProgress.length}',
        valueColor: _P.rose,
        valueLabel: 'en atención ahora',
        footer: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.spa_outlined, size: 10, color: _P.textSoft),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                active == null
                    ? 'Sin cabinas en atención por el momento'
                    : '${inProgress.length} cita activa • ${active.serviceName} (${active.workerName})',
                style: _sans(8, color: _P.text, height: 1.3),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      _KpiCard(
        title: 'SOLICITUDES DE HORARIO',
        icon: Icons.notifications_active_outlined,
        iconBg: _P.greenSoft,
        iconColor: _P.greenText,
        value: '$pendingRequests',
        valueColor: _P.olive,
        valueLabel: 'por revisar',
        footer: Row(
          children: [
            Expanded(
              child: Text(
                '$conflicts con conflicto de turno',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(8.5, color: _P.text, weight: FontWeight.w500),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: _LinkText(
                label: 'Revisar bandeja →',
                onTap: () => widget.onNavigateTab?.call(6),
              ),
            ),
          ],
        ),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 760) {
          return Column(
            children: [
              for (final card in cards) ...[card, const SizedBox(height: 12)],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 14),
              Expanded(child: cards[1]),
              const SizedBox(width: 14),
              Expanded(child: cards[2]),
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Atenciones programadas hoy
  // ---------------------------------------------------------------------------
  Widget _buildTodayCard(
    BuildContext context,
    SpaDataService spaData,
    List<AppointmentModel> today,
    List<AppointmentModel> filtered,
  ) {
    int count(String? status) => status == null
        ? today.length
        : today.where((a) => a.status == status).length;

    final tabs = Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _P.softBlue.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final (label, status) in _filters)
            _FilterTab(
              label: '$label (${count(status)})',
              selected: _selectedFilter == label,
              onTap: () => setState(() => _selectedFilter = label),
            ),
        ],
      ),
    );

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Atenciones Programadas Hoy', style: _serif(15)),
        const SizedBox(height: 2),
        Text(
          'Seguimiento de flujo, cobros y\nespecialistas',
          style: _sans(9.5, height: 1.4),
        ),
      ],
    );

    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth < 760) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [heading, const SizedBox(height: 10), tabs],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 190, child: heading),
                  const SizedBox(width: 16),
                  Expanded(child: tabs),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          // Buscador
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              style: _sans(10.5, color: _P.text),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: _P.soft,
                hintText: 'Buscar por cliente, servicio o especialista...',
                hintStyle: _sans(10, color: _P.textSoft),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 15,
                  color: _P.textSoft,
                ),
                prefixIconConstraints: const BoxConstraints(minWidth: 38),
                contentPadding: const EdgeInsets.symmetric(vertical: 11),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(6),
                  borderSide: const BorderSide(color: _P.rose, width: 1.2),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Tabla
          LayoutBuilder(
            builder: (context, c) {
              final width = math.max(c.maxWidth, 820.0);
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  child: Column(
                    children: [
                      const _TableHeader(),
                      if (filtered.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.event_busy_outlined,
                                size: 28,
                                color: _P.textSoft,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'No hay atenciones que coincidan con el filtro seleccionado.',
                                style: _sans(10.5),
                              ),
                            ],
                          ),
                        )
                      else
                        for (var i = 0; i < filtered.length; i++) ...[
                          if (i > 0) const Divider(height: 1, color: _P.line),
                          _AppointmentRow(
                            apt: filtered[i],
                            onOpen: () =>
                                AppointmentModals.showAppointmentDetail(
                                  context,
                                  spaData,
                                  filtered[i],
                                ),
                            onAdvance: (status) => _advanceAppointment(
                              context,
                              spaData,
                              filtered[i],
                              status,
                            ),
                            onCancel: () => AppointmentModals.showCancelDialog(
                              context,
                              spaData,
                              filtered[i],
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Próximas citas
  // ---------------------------------------------------------------------------
  Widget _buildUpcomingCard(List<AppointmentModel> upcoming) {
    return _SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Próximas Citas (Próximos días)', style: _serif(15)),
                    const SizedBox(height: 2),
                    Text(
                      'Anticipación de agenda y asignación de turnos',
                      style: _sans(9.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _P.pinkSoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'PRÓXIMAS 48 HORAS',
                  style: _sans(
                    8.5,
                    color: _P.rose,
                    weight: FontWeight.w700,
                    spacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (upcoming.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No hay citas agendadas para los próximos días.',
                style: _sans(10.5),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, c) {
                final cards = upcoming.map((a) => _UpcomingCard(apt: a));
                if (c.maxWidth < 700) {
                  return Column(
                    children: [
                      for (final card in cards) ...[
                        card,
                        const SizedBox(height: 10),
                      ],
                    ],
                  );
                }
                final list = cards.toList();
                return Row(
                  children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        child: i < list.length ? list[i] : const SizedBox(),
                      ),
                    ],
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

// =============================================================================
// Tarjeta de bienvenida
// =============================================================================
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.firstName});

  final String firstName;

  @override
  Widget build(BuildContext context) {
    final date = capFirst(
      DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(SpaClock.now()),
    );

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: _P.softBlue.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: _P.rose,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'CENTRO DE MANDO OPERATIVO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _sans(
                    7.5,
                    color: _P.text,
                    weight: FontWeight.w700,
                    spacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '¡Bienvenida de nuevo, $firstName!',
          style: _serif(19, color: _P.rose),
        ),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Text(
            'Aquí tienes el resumen de Luna Spa y las atenciones programadas para hoy con balance en tiempo real.',
            style: _sans(10, color: _P.text, height: 1.5),
          ),
        ),
      ],
    );

    final right = Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'FECHA ACTUAL DE OPERACIONES',
          style: _sans(
            7.5,
            color: _P.text,
            weight: FontWeight.w700,
            spacing: 0.4,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _P.soft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 12,
                color: _P.rose,
              ),
              const SizedBox(width: 6),
              Text(date, style: _serif(12.5, color: _P.rose)),
            ],
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.topRight,
          stops: [0.0, 0.7, 1.0],
          colors: [Colors.white, Colors.white, Color(0xFFFFF0F1)],
        ),
        boxShadow: [
          BoxShadow(
            color: _P.text.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < 620) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [left, const SizedBox(height: 12), right],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              right,
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// Componentes reutilizables
// =============================================================================
class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: _P.card,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: _P.text.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _KpiCard extends StatefulWidget {
  const _KpiCard({
    required this.title,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.valueLabel,
    required this.footer,
    this.valueColor = _P.text,
  });

  final String title;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final Color valueColor;
  final String valueLabel;
  final Widget footer;

  @override
  State<_KpiCard> createState() => _KpiCardState();
}

class _KpiCardState extends State<_KpiCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: _P.card,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: _P.text.withValues(alpha: _hover ? 0.08 : 0.03),
              blurRadius: _hover ? 16 : 8,
              offset: Offset(0, _hover ? 6 : 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.title,
                        style: _sans(
                          8.5,
                          color: _P.text,
                          weight: FontWeight.w600,
                          spacing: 0.4,
                        ),
                      ),
                    ),
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: widget.iconBg,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Icon(
                        widget.icon,
                        size: 13,
                        color: widget.iconColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Flexible(
                      child: Text(
                        widget.value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _serif(
                          24,
                          color: widget.valueColor,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        widget.valueLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(10, color: _P.text),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
            ),
            widget.footer,
          ],
        ),
      ),
    );
  }
}

class _LinkText extends StatefulWidget {
  const _LinkText({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<_LinkText> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Text(
          widget.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _sans(8.5, color: _P.rose, weight: FontWeight.w600).copyWith(
            decoration: _hover ? TextDecoration.underline : null,
            decorationColor: _P.rose,
          ),
        ),
      ),
    );
  }
}

class _FilterTab extends StatefulWidget {
  const _FilterTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_FilterTab> createState() => _FilterTabState();
}

class _FilterTabState extends State<_FilterTab> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: widget.selected
                ? Colors.white
                : _hover
                ? Colors.white.withValues(alpha: 0.5)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            widget.label,
            style: _sans(
              9.5,
              color: widget.selected ? _P.rose : _P.text,
              weight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Tabla
// ----------------------------------------------------------------------------
const _colHora = 80.0;
const _colEstado = 100.0;
const _colAcciones = 110.0;

class _TableHeader extends StatelessWidget {
  const _TableHeader();

  @override
  Widget build(BuildContext context) {
    Widget h(String t, {TextAlign align = TextAlign.left}) => Text(
      t,
      textAlign: align,
      style: _sans(8.5, color: _P.text, weight: FontWeight.w700, spacing: 0.4),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _P.soft,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        children: [
          SizedBox(width: _colHora, child: h('HORA')),
          Expanded(flex: 2, child: h('CLIENTE')),
          Expanded(flex: 3, child: h('SERVICIO')),
          Expanded(flex: 2, child: h('ESPECIALISTA')),
          SizedBox(width: _colEstado, child: h('ESTADO CITA')),
          Expanded(flex: 2, child: h('ESTADO PAGO')),
          SizedBox(
            width: _colAcciones,
            child: h('ACCIONES', align: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

class _AppointmentRow extends StatefulWidget {
  const _AppointmentRow({
    required this.apt,
    required this.onOpen,
    required this.onAdvance,
    required this.onCancel,
  });

  final AppointmentModel apt;
  final VoidCallback onOpen;
  final ValueChanged<String> onAdvance;
  final VoidCallback onCancel;

  @override
  State<_AppointmentRow> createState() => _AppointmentRowState();
}

class _AppointmentRowState extends State<_AppointmentRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onOpen,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          color: _hover ? _P.soft.withValues(alpha: 0.5) : Colors.transparent,
          child: Row(
            children: [
              SizedBox(
                width: _colHora,
                child: Text(
                  '${apt.time} -\n${addMinutes(apt.time, apt.durationMinutes)}',
                  style: _sans(
                    12,
                    color: _P.text,
                    weight: FontWeight.w700,
                    height: 1.35,
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        apt.clientName,
                        style: _sans(
                          11.5,
                          color: _P.text,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text('Cliente regular', style: _sans(8, color: _P.text)),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        apt.serviceName,
                        style: _sans(10, color: _P.text, height: 1.4),
                      ),
                      Text(
                        '${apt.durationMinutes} min • ${apt.cabinNumber}',
                        style: _sans(
                          8,
                          color: _P.text,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 2,
                child: Text(
                  apt.workerName,
                  style: _sans(10, color: _P.text),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: _colEstado,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _StatusPill(status: apt.status),
                ),
              ),
              Expanded(flex: 2, child: _paymentCell(apt)),
              SizedBox(width: _colAcciones, child: _actions(apt)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paymentCell(AppointmentModel apt) {
    late final IconData icon;
    late final Color color;
    late final String text;
    if (apt.balanceDue <= 0) {
      icon = Icons.monetization_on_outlined;
      color = _P.textSoft;
      text = 'Liquidado (${money.format(apt.totalAmount)})';
    } else if (apt.amountPaid > 0) {
      icon = Icons.pie_chart_outline;
      color = _P.textSoft;
      text =
          'Anticipo (${money.format(apt.amountPaid)}/${money.format(apt.totalAmount)})';
    } else {
      icon = Icons.remove_circle_outline;
      color = _P.red;
      text = 'Pendiente (${money.format(apt.totalAmount)})';
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(icon, size: 11, color: color),
        ),
        const SizedBox(width: 4),
        Expanded(
          child: Text(text, style: _sans(9, color: color, height: 1.3)),
        ),
      ],
    );
  }

  Widget _actions(AppointmentModel apt) {
    Widget italic(String t) => Text(
      t,
      textAlign: TextAlign.right,
      style: _sans(8.5, color: _P.text, style: FontStyle.italic, height: 1.9),
    );

    final (String label, Color color, String next)? action =
        switch (apt.status) {
          'En curso' => ('Finalizar', _P.olive, 'Finalizada'),
          'Confirmada' => ('Iniciar', _P.rose, 'En curso'),
          'Pendiente' => ('Confirmar', _P.olive, 'Confirmada'),
          _ => null,
        };

    if (action == null) {
      return italic(
        apt.status == 'Cancelada'
            ? 'Atención\ncancelada'
            : 'Atención\ncompletada',
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Flexible(
          child: _SmallButton(
            label: action.$1,
            color: action.$2,
            onTap: () => widget.onAdvance(action.$3),
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: 'Cancelar cita',
          child: InkResponse(
            radius: 14,
            onTap: widget.onCancel,
            child: const Icon(
              Icons.highlight_off,
              size: 15,
              color: _P.textSoft,
            ),
          ),
        ),
      ],
    );
  }
}

/// Avanza el estado de una cita con las reglas de [SpaDataService.changeStatus].
/// Si se rechaza por saldo pendiente al finalizar, se abre el cobro; en los
/// demás casos solo se muestra el motivo.
void _advanceAppointment(
  BuildContext context,
  SpaDataService spaData,
  AppointmentModel apt,
  String status,
) {
  final reason = spaData.changeStatus(apt.id, status);
  if (reason == null) return;
  final balance = SpaDataService.isBalanceRejection(reason);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(reason),
      backgroundColor: status == 'Finalizada' ? AppColors.error : null,
    ),
  );
  if (balance) AppointmentModals.showPaymentDialog(context, spaData, apt);
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData? icon, bool dot) = switch (status) {
      'Finalizada' => (_P.greenSoft, _P.greenText, Icons.check, false),
      'En curso' => (_P.pink, _P.rose, null, false),
      'Confirmada' => (_P.greenSoft, _P.greenText, null, true),
      'Pendiente' => (_P.softBlue, const Color(0xFF34506F), null, true),
      'Cancelada' => (AppColors.errorContainer, AppColors.error, null, false),
      _ => (_P.soft, _P.text, null, false),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 9, color: fg),
            const SizedBox(width: 3),
          ],
          if (dot) ...[
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _sans(8.5, color: fg, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallButton extends StatefulWidget {
  const _SmallButton({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_SmallButton> createState() => _SmallButtonState();
}

class _SmallButtonState extends State<_SmallButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: _hover
                ? Color.lerp(widget.color, Colors.black, 0.18)
                : widget.color,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            widget.label,
            style: _sans(8.5, color: Colors.white, weight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------------
// Tarjeta de próxima cita
// ----------------------------------------------------------------------------
class _UpcomingCard extends StatefulWidget {
  const _UpcomingCard({required this.apt});

  final AppointmentModel apt;

  @override
  State<_UpcomingCard> createState() => _UpcomingCardState();
}

class _UpcomingCardState extends State<_UpcomingCard> {
  bool _hover = false;

  String _dayLabel(DateTime date) {
    final now = SpaClock.now();
    // Se compara en UTC para que un cambio de horario no altere los días.
    final today = DateTime.utc(now.year, now.month, now.day);
    final day = DateTime.utc(date.year, date.month, date.day);
    final diff = day.difference(today).inDays;
    if (diff == 1) return 'Mañana';
    if (diff < 7) return capFirst(DateFormat('EEEE', 'es_ES').format(date));
    return DateFormat('d MMM', 'es_ES').format(date);
  }

  String _shortName(String name) {
    final parts = name.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length < 2) return name;
    return '${parts.first} ${parts[1][0]}.';
  }

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    final confirmed = apt.status == 'Confirmada';
    final paidPct = apt.totalAmount <= 0
        ? 0
        : (apt.amountPaid / apt.totalAmount * 100).round();

    final (String payText, Color payColor) = paidPct >= 100
        ? ('Liquidado 100%', _P.text)
        : paidPct > 0
        ? ('Anticipo: $paidPct%', _P.rose)
        : ('Sin anticipo', _P.red);

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: BoxDecoration(
          color: _hover ? _P.softBlue : _P.soft,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '${_dayLabel(apt.date)} • ${apt.time}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          8.5,
                          color: _P.rose,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: confirmed ? _P.greenSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    apt.status,
                    style: _sans(
                      8,
                      color: confirmed ? _P.greenText : _P.text,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              apt.clientName,
              style: _sans(11.5, color: _P.text, weight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            Text(
              '${apt.serviceName} (${apt.durationMinutes}m)',
              style: _sans(9.5, color: _P.text),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.face_retouching_natural,
                  size: 10,
                  color: _P.text,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Especialista ${_shortName(apt.workerName)}',
                    style: _sans(8, color: _P.text, weight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  payText,
                  style: _sans(8, color: payColor, weight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tareas que esperan a la administración: efectivo que cobraron las
/// especialistas y falta confirmar, y citas que quedaron sin especialista
/// al aprobar un permiso. Cada fila abre el detalle de la cita, donde se
/// resuelve. No se muestra si no hay nada pendiente.
class _AttentionCard extends StatelessWidget {
  const _AttentionCard({required this.spa});

  final SpaDataService spa;

  @override
  Widget build(BuildContext context) {
    final cash = spa.paymentsToValidate;
    final reassign =
        spa.appointments
            .where(
              (a) =>
                  a.needsReassignment &&
                  (a.status == 'Pendiente' || a.status == 'Confirmada'),
            )
            .toList()
          ..sort((a, b) {
            final d = a.date.compareTo(b.date);
            return d != 0 ? d : a.time.compareTo(b.time);
          });
    if (cash.isEmpty && reassign.isEmpty) return const SizedBox.shrink();

    Widget row(IconData icon, Color color, String text, AppointmentModel a) =>
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => AppointmentModals.showAppointmentDetail(context, spa, a),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(text, style: _sans(13, color: _P.text)),
                ),
                const Icon(Icons.chevron_right, size: 18, color: _P.textSoft),
              ],
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.notification_important_outlined,
                  size: 20,
                  color: Color(0xFF92400E),
                ),
                const SizedBox(width: 8),
                Text(
                  'Pendientes de la administración',
                  style: _serif(17, color: const Color(0xFF78350F)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final c in cash.take(5))
              row(
                Icons.hourglass_top_rounded,
                const Color(0xFF92400E),
                'Confirmar ${money.format(c.payment.amount)} en efectivo de '
                '${c.appointment.clientName} '
                '(cobró ${c.appointment.workerName}, '
                '${DateFormat('dd/MM').format(c.payment.date)})',
                c.appointment,
              ),
            if (cash.length > 5)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 2),
                child: Text(
                  'y ${cash.length - 5} cobro(s) más por validar.',
                  style: _sans(12, color: _P.textSoft),
                ),
              ),
            for (final a in reassign.take(5))
              row(
                Icons.person_search_outlined,
                _P.red,
                'Asignar especialista: ${a.clientName}, ${a.serviceName} '
                '(${DateFormat('dd/MM').format(a.date)} ${a.time})',
                a,
              ),
            if (reassign.length > 5)
              Padding(
                padding: const EdgeInsets.only(left: 36, top: 2),
                child: Text(
                  'y ${reassign.length - 5} cita(s) más por reasignar.',
                  style: _sans(12, color: _P.textSoft),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
