import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/modals/appointment_modals.dart';
import '../../widgets/status_badge.dart';

class WorkerHomeScreen extends StatelessWidget {
  final ValueChanged<int>? onNavigateTab;

  const WorkerHomeScreen({super.key, this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spaData = context.watch<SpaDataService>();
    final workerName = auth.currentUser?.name ?? 'Martín Vega';

    final now = DateTime.now();
    final todayWorkerAppointments = spaData.appointments.where((a) {
      final isToday = a.date.year == now.year && a.date.month == now.month && a.date.day == now.day;
      return isToday && a.workerName == workerName && a.status != 'Cancelada';
    }).toList();

    final nextAppointment = todayWorkerAppointments.isNotEmpty ? todayWorkerAppointments.first : null;

    return Column(
      children: [
        AppHeader(
          title: 'Inicio Operativo',
          subtitle: 'Bienvenido, $workerName • Agenda de cabina y atención a clientas',
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.edit_calendar_outlined, size: 18),
              label: const Text('Solicitar Horario'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () {
                if (onNavigateTab != null) onNavigateTab!(2);
              },
            ),
          ],
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Hero Greeting Card
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.sidebarBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '¡Hola, $workerName!',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tienes ${todayWorkerAppointments.length} sesiones asignadas para la jornada de hoy.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                color: AppColors.sidebarText,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD8E7BA),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'Cabina 1 Asignada',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF285416),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Turno: 09:00 - 18:00',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: AppColors.sidebarText,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      CircleAvatar(
                        radius: 36,
                        backgroundImage: auth.currentUser?.avatarUrl != null
                            ? NetworkImage(auth.currentUser!.avatarUrl!)
                            : null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Next Appointment Highlight Card
                if (nextAppointment != null) ...[
                  Text(
                    'Próxima Sesión en Cabina',
                    style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.primaryLight.withOpacity(0.4), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.04),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(radius: 22, backgroundImage: NetworkImage(nextAppointment.clientAvatar)),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(nextAppointment.clientName, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700)),
                                  Text('${nextAppointment.serviceName} (${nextAppointment.durationMinutes} min)', style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.access_time, size: 16, color: AppColors.primary),
                                    const SizedBox(width: 6),
                                    Text(nextAppointment.time, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700)),
                                  ],
                                ),
                                Text(nextAppointment.cabinNumber, style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted)),
                              ],
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Special preferences & instructions
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Instrucciones de cabina: ${nextAppointment.notes}',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            OutlinedButton.icon(
                              icon: const Icon(Icons.folder_open_outlined, size: 16),
                              label: const Text('Ver Expediente'),
                              onPressed: () => AppointmentModals.showAppointmentDetail(context, spaData, nextAppointment),
                            ),
                            const SizedBox(width: 10),
                            if (nextAppointment.status == 'Confirmada')
                              ElevatedButton.icon(
                                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                label: const Text('Iniciar Tratamiento'),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                                onPressed: () {
                                  spaData.updateAppointment(nextAppointment.copyWith(status: 'En curso'));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Sesión marcada en curso.'), backgroundColor: AppColors.tertiary),
                                  );
                                },
                              )
                            else if (nextAppointment.status == 'En curso')
                              ElevatedButton.icon(
                                icon: const Icon(Icons.check_circle_outline, size: 18),
                                label: const Text('Finalizar Sesión'),
                                style: ElevatedButton.styleFrom(backgroundColor: AppColors.tertiary),
                                onPressed: () {
                                  spaData.updateAppointment(nextAppointment.copyWith(status: 'Finalizada'));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Sesión finalizada con éxito.'), backgroundColor: AppColors.tertiary),
                                  );
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // All Today Appointments List for this worker
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'Todas tus Sesiones de Hoy',
                          style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Divider(height: 1),

                      if (todayWorkerAppointments.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: Text('No tienes sesiones programadas para hoy.')),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: todayWorkerAppointments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final apt = todayWorkerAppointments[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              child: Row(
                                children: [
                                  Text(apt.time, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700)),
                                  const SizedBox(width: 16),
                                  CircleAvatar(radius: 16, backgroundImage: NetworkImage(apt.clientAvatar)),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(apt.clientName, style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                        Text('${apt.serviceName} • ${apt.cabinNumber}', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(label: apt.status),
                                  const SizedBox(width: 16),
                                  IconButton(
                                    icon: const Icon(Icons.visibility_outlined, size: 18),
                                    onPressed: () => AppointmentModals.showAppointmentDetail(context, spaData, apt),
                                  ),
                                ],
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
        ),
      ],
    );
  }
}
