import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/worker_page_header.dart';

/// Agenda del especialista (diseño Stitch): encabezado y módulo de agenda
/// semanal con accesos rápidos.
class WorkerAgendaScreen extends StatefulWidget {
  const WorkerAgendaScreen({super.key, this.onNavigateTab});

  final ValueChanged<int>? onNavigateTab;

  @override
  State<WorkerAgendaScreen> createState() => _WorkerAgendaScreenState();
}

class _WorkerAgendaScreenState extends State<WorkerAgendaScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) showWorkerToast(context, 'Sección de Agenda cargada');
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spaData = context.watch<SpaDataService>();
    final workerName = auth.currentUser?.name ?? 'Martín Vega';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    // Fin de semana: domingo de la semana actual (incluido).
    final weekEnd = today.add(Duration(days: DateTime.sunday - today.weekday));

    var todayCount = 0;
    var restOfWeek = 0;
    for (final a in spaData.appointments) {
      if (a.workerName != workerName || a.status == 'Cancelada') continue;
      final d = DateTime(a.date.year, a.date.month, a.date.day);
      if (d == today) {
        todayCount++;
      } else if (d.isAfter(today) && !d.isAfter(weekEnd)) {
        restOfWeek++;
      }
    }

    final weekday = DateFormat('EEEE', 'es_ES').format(now);
    String plural(int n, String one, String many) => n == 1 ? one : many;

    return Container(
      color: const Color(0xFFF4F7FB),
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorkerPageHeader(
                    eyebrow: 'Calendario de turnos',
                    title: 'Agenda de $workerName',
                    subtitle:
                        'Visualización semanal y bloques de servicios asignados en Luna Spa.',
                    onBack: () => widget.onNavigateTab?.call(0),
                  ),
                  const SizedBox(height: 18),
                  HoverCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 48,
                    ),
                    border: Border.all(color: const Color(0xFFE6EBF2)),
                    child: Column(
                      children: [
                        HoverGrow(
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFE4E8),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.calendar_month_outlined,
                              size: 20,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Módulo de Agenda Semanal',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1B2430),
                          ),
                        ),
                        const SizedBox(height: 8),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 340),
                          child: Text(
                            'Estás sincronizado con el calendario central. '
                            'Tienes $todayCount ${plural(todayCount, 'atención', 'atenciones')} '
                            'hoy $weekday y $restOfWeek '
                            '${plural(restOfWeek, 'sesión programada', 'sesiones programadas')} '
                            'para el resto de la semana.',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 9.5,
                              height: 1.55,
                              color: const Color(0xFF5B6472),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            WorkerPrimaryButton(
                              label: 'Ver atenciones de hoy',
                              onTap: () => widget.onNavigateTab?.call(0),
                            ),
                            WorkerSoftButton(
                              label: 'Solicitar bloqueo de horario',
                              onTap: () => widget.onNavigateTab?.call(2),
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
        ],
      ),
    );
  }
}
