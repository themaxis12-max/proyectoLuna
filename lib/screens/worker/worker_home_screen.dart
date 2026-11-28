import '../../core/utils/spa_clock.dart';
import 'dart:ui' as ui;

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
import '../../widgets/hover_widgets.dart';
/// Tamaño mínimo de letra (accesibilidad): nada se dibuja más chico.
const double _minFont = 10;

/// Paleta local del "Inicio" del especialista (diseño Stitch).
class _P {
  static const Color bg = Color(0xFFF4F7FB);
  static const Color soft = Color(0xFFEEF3FB);
  static const Color softBlue = Color(0xFFE1E9F8);
  static const Color text = Color(0xFF1B2430);
  static const Color textSoft = Color(0xFF5B6472);
  static const Color rose = AppColors.primary;
  static const Color pink = Color(0xFFFFDDE2);
  static const Color pinkSoft = Color(0xFFFFEEF0);
  static const Color olive = Color(0xFF4F5D33);
  static const Color greenSoft = Color(0xFFE3EDD3);
  static const Color greenText = Color(0xFF3F5A2A);
  static const Color blueText = Color(0xFF34506F);
}

TextStyle _serif(double size, {Color color = _P.text, FontWeight? weight}) =>
    GoogleFonts.playfairDisplay(
      fontSize: size < _minFont ? _minFont : size,
      color: color,
      fontWeight: weight ?? FontWeight.w500,
    );

TextStyle _sans(
  double size, {
  Color color = _P.textSoft,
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

class WorkerHomeScreen extends StatelessWidget {
  const WorkerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spaData = context.watch<SpaDataService>();
    final user = auth.currentUser;
    final worker = spaData.workerForUser(id: user?.id, name: user?.name);
    final workerName = worker?.name ?? user?.name ?? '';

    final now = SpaClock.now();
    final appointments =
        spaData.appointments
            .where(
              (a) =>
                  DateUtils.isSameDay(a.date, now) &&
                  a.workerName == workerName &&
                  a.status != 'Cancelada',
            )
            .toList()
          ..sort((a, b) => a.time.compareTo(b.time));

    final specialty =
        worker?.roleName ?? auth.currentUser?.roleDisplayName ?? '';

    final completed = appointments
        .where((a) => a.status == 'Finalizada')
        .length;
    final nextIndex = appointments.indexWhere(
      (a) => a.status != 'Finalizada',
    );
    final totalMinutes = appointments.fold<int>(
      0,
      (sum, a) => sum + a.durationMinutes,
    );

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
                  _HeroCard(
                    workerName: workerName,
                    specialty: specialty,
                    turns: appointments.length,
                  ),
                  const SizedBox(height: 14),
                  _buildKpis(
                    appointments: appointments,
                    completed: completed,
                    nextIndex: nextIndex,
                    totalMinutes: totalMinutes,
                  ),
                  const SizedBox(height: 18),
                  _buildListHeader(),
                  const SizedBox(height: 12),
                  if (appointments.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Center(
                        child: Text(
                          'No tienes sesiones programadas para hoy.',
                          style: _sans(11),
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < appointments.length; i++) ...[
                      _AppointmentTile(
                        apt: appointments[i],
                        onOpen: () => _openSheet(
                          context,
                          spaData,
                          appointments[i],
                          i + 1,
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpis({
    required List<AppointmentModel> appointments,
    required int completed,
    required int nextIndex,
    required int totalMinutes,
  }) {
    final next = nextIndex >= 0 ? appointments[nextIndex] : null;
    final total = appointments.length;
    final progress = total == 0 ? 0.0 : completed / total;
    final hours = totalMinutes ~/ 60;
    final mins = totalMinutes % 60;

    final cards = <Widget>[
      // Total citas hoy
      _KpiShell(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'TOTAL CITAS HOY',
                    style: _sans(8, color: _P.text, spacing: 0.4),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '$total',
                        style: _serif(18, weight: FontWeight.w600),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'sesiones programadas',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(9.5, color: _P.text),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 10,
                        color: _P.textSoft,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Total activo: ${hours}h ${mins}m',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(8, color: _P.text),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const _KpiIcon(
              icon: Icons.spa_outlined,
              bg: _P.softBlue,
              color: _P.rose,
            ),
          ],
        ),
      ),
      // Próxima atención
      _KpiShell(
        accent: _P.rose,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'PRÓXIMA ATENCIÓN',
                    style: _sans(
                      8,
                      color: _P.rose,
                      weight: FontWeight.w600,
                      spacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (next == null)
                    Text(
                      'Jornada completada',
                      style: _serif(14, color: _P.rose),
                    )
                  else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          next.time,
                          style: _serif(
                            18,
                            color: _P.rose,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text('hrs', style: _sans(10, color: _P.text)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: _P.pink,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: Text(
                            '${next.durationMinutes} min',
                            style: _sans(
                              7.5,
                              color: _P.rose,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            'Turno #${(nextIndex + 1).toString().padLeft(2, '0')} • ${next.id.toUpperCase()}',
                            overflow: TextOverflow.ellipsis,
                            style: _sans(8.5, color: _P.text),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const _KpiIcon(
              icon: Icons.timelapse,
              bg: _P.pink,
              color: _P.rose,
            ),
          ],
        ),
      ),
      // Servicios completados
      _KpiShell(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'SERVICIOS COMPLETADOS',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(8, color: _P.text, spacing: 0.4),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '$completed de $total',
                        style: _sans(
                          10,
                          color: _P.text,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: _P.softBlue,
                      valueColor: const AlwaysStoppedAnimation(_P.olive),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        size: 10,
                        color: _P.textSoft,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          '${(progress * 100).round()}% de la jornada diaria',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(8, color: _P.text),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const _KpiIcon(
              icon: Icons.check_circle_outline,
              bg: _P.greenSoft,
              color: _P.greenText,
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
              for (final card in cards) ...[card, const SizedBox(height: 10)],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 12),
              Expanded(child: cards[1]),
              const SizedBox(width: 12),
              Expanded(child: cards[2]),
            ],
          ),
        );
      },
    );
  }

  Widget _buildListHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Próximas Citas de Hoy', style: _serif(16)),
              const SizedBox(height: 2),
              Text(
                'Secuencia diaria de atenciones asignadas. Selecciona una cita para consultar la ficha básica.',
                style: _sans(9, color: _P.text),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: _P.softBlue.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.touch_app_outlined, size: 10, color: _P.text),
              const SizedBox(width: 4),
              Text(
                'Haz clic en una cita para ver ficha',
                style: _sans(8, color: _P.text),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openSheet(
    BuildContext context,
    SpaDataService spaData,
    AppointmentModel apt,
    int turn,
  ) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Ficha de cita',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) => _AppointmentSheet(
        apt: apt,
        turn: turn,
        onStatusChange: (status) {
          // Mismas reglas que la agenda: se registra la hora real y no se
          // finaliza con saldo pendiente.
          final messenger = ScaffoldMessenger.of(context);
          Navigator.of(ctx).pop();
          final reason = spaData.changeStatus(apt.id, status);
          if (reason != null) {
            messenger.showSnackBar(
              SnackBar(
                // Con saldo pendiente se indica dónde registrar el pago.
                content: Text(
                  SpaDataService.isBalanceRejection(reason)
                      ? 'No se puede finalizar la atención: existe un saldo pendiente. Registra el pago desde la Agenda para continuar.'
                      : reason,
                ),
              ),
            );
          }
        },
      ),
      transitionBuilder: (ctx, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return Stack(
          children: [
            // Fondo difuminado
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(ctx).pop(),
                child: AnimatedBuilder(
                  animation: curved,
                  builder: (_, _) => BackdropFilter(
                    filter: ui.ImageFilter.blur(
                      sigmaX: 4 * curved.value,
                      sigmaY: 4 * curved.value,
                    ),
                    child: Container(
                      color: const Color(
                        0xFF8C99A8,
                      ).withValues(alpha: 0.35 * curved.value),
                    ),
                  ),
                ),
              ),
            ),
            SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          ],
        );
      },
    );
  }
}

// =============================================================================
// Tarjeta de bienvenida
// =============================================================================
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.workerName,
    required this.specialty,
    required this.turns,
  });

  final String workerName;
  final String specialty;
  final int turns;

  @override
  Widget build(BuildContext context) {
    final now = SpaClock.now();
    final date = capWords(
      DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(now),
    );
    final shift = now.hour < 14 ? 'JORNADA MATUTINA' : 'JORNADA VESPERTINA';

    final left = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: _P.pink,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                shift,
                style: _sans(
                  7.5,
                  color: _P.rose,
                  weight: FontWeight.w700,
                  spacing: 0.4,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.calendar_today_outlined,
              size: 10,
              color: _P.textSoft,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                date,
                overflow: TextOverflow.ellipsis,
                style: _sans(8.5, color: _P.text),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Hola, $workerName',
          style: _serif(22, weight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Text(
            'Bienvenido a tu panel de atención. Revisa tu agenda de citas programadas para hoy y consulta la ficha de cada servicio asignado.',
            style: _sans(9.5, color: _P.text, height: 1.5),
          ),
        ),
      ],
    );

    final specialtyCard = HoverCard(
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      radius: 6,
      shadowColor: _P.rose,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HoverGrow(
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: _P.pinkSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.self_improvement,
                size: 17,
                color: _P.rose,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ESPECIALIDAD',
                style: _sans(7, color: _P.textSoft, spacing: 0.4),
              ),
              Text(
                specialty,
                style: _sans(10.5, color: _P.text, weight: FontWeight.w700),
              ),
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 4,
                    decoration: const BoxDecoration(
                      color: _P.greenText,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '$turns Turnos Asignados',
                    style: _sans(
                      7.5,
                      color: _P.greenText,
                      weight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return HoverCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      radius: 10,
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFE6EEFB), Color(0xFFF1F3FA), Color(0xFFF8F0F3)],
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth < 620) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [left, const SizedBox(height: 12), specialtyCard],
            );
          }
          return Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: 16),
              specialtyCard,
            ],
          );
        },
      ),
    );
  }
}

// =============================================================================
// KPIs
// =============================================================================
class _KpiShell extends StatelessWidget {
  const _KpiShell({required this.child, this.accent});

  final Widget child;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    return HoverCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      leftAccent: accent,
      shadowColor: accent ?? _P.text,
      child: child,
    );
  }
}

class _KpiIcon extends StatelessWidget {
  const _KpiIcon({required this.icon, required this.bg, required this.color});

  final IconData icon;
  final Color bg;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return HoverGrow(
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon, size: 17, color: color),
      ),
    );
  }
}

// =============================================================================
// Fila de cita
// =============================================================================
class _AppointmentTile extends StatefulWidget {
  const _AppointmentTile({required this.apt, required this.onOpen});

  final AppointmentModel apt;
  final VoidCallback onOpen;

  @override
  State<_AppointmentTile> createState() => _AppointmentTileState();
}

class _AppointmentTileState extends State<_AppointmentTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final apt = widget.apt;
    final active = apt.status == 'En curso';
    final highlight = active || _hover;
    final hoverOnly = _hover && !active;
    final accent = switch (apt.status) {
      'Finalizada' => _P.olive,
      'Confirmada' || 'Pendiente' => _P.blueText,
      _ => _P.rose,
    };
    final notes = apt.notes.trim().isEmpty
        ? 'Sin notas adicionales'
        : apt.notes.trim();

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onOpen,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: (active ? _P.rose : _P.text).withValues(
                  alpha: highlight ? 0.12 : 0.03,
                ),
                blurRadius: highlight ? 14 : 6,
                offset: Offset(0, highlight ? 4 : 2),
              ),
            ],
          ),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: active
                      ? _P.rose
                      : hoverOnly
                      ? accent
                      : Colors.transparent,
                  width: 3,
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 74,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _StatusPill(status: apt.status),
                  ),
                ),
                Icon(
                  active ? Icons.alarm : Icons.schedule,
                  size: 13,
                  color: active ? _P.rose : _P.text,
                ),
                const SizedBox(width: 4),
                Text(
                  '${apt.time} - ${addMinutes(apt.time, apt.durationMinutes)}',
                  style: _sans(
                    11.5,
                    color: active ? _P.rose : _P.text,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '(${apt.durationMinutes} min)',
                  style: _sans(8.5, color: _P.textSoft),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        apt.serviceName,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          11,
                          color: hoverOnly ? _P.rose : _P.text,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(
                            Icons.person_outline,
                            size: 10,
                            color: _P.rose,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              apt.clientName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(
                                9,
                                color: _P.text,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              '•',
                              style: _sans(
                                9,
                                color: active ? _P.rose : _P.textSoft,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              notes,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(
                                8.5,
                                color: active ? _P.rose : _P.textSoft,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? _P.rose
                        : hoverOnly
                        ? _P.pinkSoft
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Ver ficha',
                        style: _sans(
                          8.5,
                          color: active
                              ? Colors.white
                              : hoverOnly
                              ? _P.rose
                              : _P.text,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        active
                            ? Icons.visibility_outlined
                            : Icons.chevron_right,
                        size: 12,
                        color: active
                            ? Colors.white
                            : hoverOnly
                            ? _P.rose
                            : _P.text,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, IconData? icon) = switch (status) {
      'Finalizada' => (_P.greenSoft, _P.greenText, Icons.check),
      'En curso' => (_P.pinkSoft, _P.rose, null),
      'Confirmada' => (_P.softBlue, _P.blueText, Icons.event_available),
      'Pendiente' => (_P.soft, _P.blueText, Icons.hourglass_empty),
      _ => (_P.soft, _P.text, null),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Icon(icon, size: 8, color: fg)
          else
            Container(
              width: 4,
              height: 4,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _sans(7.5, color: fg, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Ficha de cita (panel lateral)
// =============================================================================
class _AppointmentSheet extends StatelessWidget {
  const _AppointmentSheet({
    required this.apt,
    required this.turn,
    required this.onStatusChange,
  });

  final AppointmentModel apt;
  final int turn;
  final ValueChanged<String> onStatusChange;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final double panelWidth = width < 700
        ? width
        : (width * 0.36).clamp(340.0, 460.0).toDouble();

    final nextAction = switch (apt.status) {
      'Confirmada' => ('Iniciar sesión', 'En curso', Icons.play_arrow_rounded),
      'En curso' => (
        'Finalizar sesión',
        'Finalizada',
        Icons.check_circle_outline,
      ),
      _ => null,
    };

    return Align(
      alignment: Alignment.centerRight,
      child: Material(
        color: Colors.white,
        child: SizedBox(
          width: panelWidth,
          height: double.infinity,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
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
                            Text(
                              'TURNO #${turn.toString().padLeft(2, '0')} • REF: ${apt.id.toUpperCase()}',
                              style: _sans(
                                7.5,
                                color: _P.rose,
                                weight: FontWeight.w700,
                                spacing: 0.4,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text('Ficha de Cita', style: _serif(14)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cerrar',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: _P.text,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: Color(0xFFE8EDF3)),
                  const SizedBox(height: 14),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _InfoTile(
                            icon: Icons.spa_outlined,
                            label: 'SERVICIO',
                            value: apt.serviceName,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _InfoTile(
                                  icon: Icons.schedule,
                                  label: 'HORARIO',
                                  value:
                                      '${apt.time} - ${addMinutes(apt.time, apt.durationMinutes)} hrs',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _InfoTile(
                                  icon: Icons.timelapse,
                                  label: 'DURACIÓN',
                                  value: '${apt.durationMinutes} min',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: _InfoTile(
                                  icon: Icons.check_circle_outline,
                                  label: 'ESTADO',
                                  value: apt.status,
                                  valueColor: _P.rose,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _InfoTile(
                                  icon: Icons.person_outline,
                                  label: 'CLIENTE',
                                  value: apt.clientName,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          _InfoTile(
                            icon: Icons.notes,
                            label: 'NOTAS',
                            value: apt.notes.trim().isEmpty
                                ? 'Sin notas adicionales.'
                                : apt.notes.trim(),
                            light: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFE8EDF3)),
                  const SizedBox(height: 12),
                  if (nextAction != null) ...[
                    SizedBox(
                      height: 32,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _P.rose,
                          side: const BorderSide(color: _P.rose),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                        icon: Icon(nextAction.$3, size: 14),
                        label: Text(
                          nextAction.$1,
                          style: _sans(
                            10.5,
                            color: _P.rose,
                            weight: FontWeight.w600,
                          ),
                        ),
                        onPressed: () => onStatusChange(nextAction.$2),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  SizedBox(
                    height: 32,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF7E4A55),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Cerrar ficha',
                        style: _sans(
                          10.5,
                          color: Colors.white,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor = _P.text,
    this.light = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color valueColor;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 9, 10, 10),
      decoration: BoxDecoration(
        color: light ? const Color(0xFFF6F8FD) : _P.soft,
        borderRadius: BorderRadius.circular(6),
        border: light ? Border.all(color: _P.softBlue) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 10, color: _P.rose),
              const SizedBox(width: 4),
              Text(
                label,
                style: _sans(
                  7.5,
                  color: _P.textSoft,
                  weight: FontWeight.w600,
                  spacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: light
                ? _sans(9.5, color: _P.text, height: 1.5)
                : _sans(11, color: valueColor, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
