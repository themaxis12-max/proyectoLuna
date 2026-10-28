import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/modals/appointment_modals.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/status_badge.dart';

class WorkerAgendaScreen extends StatelessWidget {
  const WorkerAgendaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spaData = context.watch<SpaDataService>();
    final workerName = auth.currentUser?.name ?? 'Martín Vega';
    final currency = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);

    final workerAppointments = spaData.appointments
        .where((a) => a.workerName == workerName && a.status != 'Cancelada')
        .toList();

    final totalHours = workerAppointments.fold(0, (sum, a) => sum + a.durationMinutes) / 60.0;
    final estimatedCommission = workerAppointments.fold(0.0, (sum, a) => sum + (a.totalAmount * 0.40)); // 40% honorario

    return Column(
      children: [
        AppHeader(
          title: 'Mi Agenda',
          subtitle: 'Cronograma semanal de tratamientos y estimación de honorarios',
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Stats Row
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        title: 'Sesiones Asignadas',
                        value: '${workerAppointments.length} citas',
                        subtitle: 'Distribuidas en la semana',
                        icon: Icons.calendar_month_outlined,
                        iconColor: AppColors.primary,
                        iconBgColor: AppColors.primaryContainer.withOpacity(0.3),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: StatCard(
                        title: 'Tiempo en Cabina',
                        value: '${totalHours.toStringAsFixed(1)} hrs',
                        subtitle: 'Promedio 60 min por tratamiento',
                        icon: Icons.hourglass_empty_rounded,
                        iconColor: AppColors.tertiary,
                        iconBgColor: AppColors.tertiaryContainer.withOpacity(0.4),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: StatCard(
                        title: 'Honorarios Estimados (40%)',
                        value: currency.format(estimatedCommission),
                        subtitle: 'Liquidación quincenal acumulada',
                        icon: Icons.account_balance_wallet_outlined,
                        iconColor: const Color(0xFF79545E),
                        iconBgColor: const Color(0xFFFDCED9).withOpacity(0.4),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Timetable list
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
                          'Detalle de Citas Asignadas',
                          style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const Divider(height: 1),

                      if (workerAppointments.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(child: Text('No tienes citas registradas.')),
                        )
                      else
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: workerAppointments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final apt = workerAppointments[index];
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 130,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(DateFormat('dd/MM/yyyy').format(apt.date), style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                                        Text(apt.time, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700)),
                                        Text(apt.cabinNumber, style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.textMuted)),
                                      ],
                                    ),
                                  ),
                                  CircleAvatar(radius: 18, backgroundImage: NetworkImage(apt.clientAvatar)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(apt.clientName, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600)),
                                        Text(apt.clientPhone, style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(apt.serviceName, style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w500)),
                                        Text('${apt.durationMinutes} minutos', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted)),
                                      ],
                                    ),
                                  ),
                                  StatusBadge(label: apt.status),
                                  const SizedBox(width: 16),
                                  IconButton(
                                    tooltip: 'Ver Expediente',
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
