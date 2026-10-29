import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/appointment_model.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/modals/appointment_modals.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/status_badge.dart';

class DashboardScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;

  const DashboardScreen({super.key, this.onNavigateTab});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _selectedStatusFilter = 'Todas';

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final auth = context.watch<AuthService>();
    final currency = NumberFormat.currency(
      locale: 'es_CL',
      symbol: '\$',
      decimalDigits: 0,
    );

    final now = DateTime.now();
    final todayAppointments = spaData.appointments.where((a) {
      return a.date.year == now.year &&
          a.date.month == now.month &&
          a.date.day == now.day;
    }).toList();

    // Filter appointments according to active filter
    final filteredAppointments = todayAppointments.where((a) {
      if (_selectedStatusFilter == 'Todas') return true;
      return a.status.toLowerCase() == _selectedStatusFilter.toLowerCase();
    }).toList();

    // Upcoming 48h appointments
    final upcomingAppointments = spaData.appointments
        .where((a) {
          final isFuture = a.date.isAfter(
            DateTime(now.year, now.month, now.day),
          );
          return isFuture && a.status != 'Cancelada';
        })
        .take(3)
        .toList();

    // Check for pending conflict requests
    final pendingConflicts = spaData.scheduleRequests
        .where((r) => r.status == 'Pendiente' && r.hasConflict)
        .toList();

    return Column(
      children: [
        AppHeader(
          title: 'Resumen Operativo',
          subtitle:
              'Bienvenida, ${auth.currentUser?.name ?? "Elena Morales"} • Supervisión en tiempo real',
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nueva Cita'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              onPressed: () =>
                  AppointmentModals.showNewAppointmentDialog(context, spaData),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top KPI Stat Cards
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        title: 'Ingresos del Día',
                        value: currency.format(spaData.totalIncomeToday),
                        subtitle:
                            'Total programado: ${currency.format(spaData.totalExpectedToday)} • ${currency.format(spaData.totalPendingBalanceToday)} pendiente en cabina',
                        icon: Icons.payments_outlined,
                        iconColor: AppColors.primary,
                        iconBgColor: AppColors.primaryContainer.withOpacity(
                          0.3,
                        ),
                        trendText: '+12% vs ayer',
                        isTrendPositive: true,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: StatCard(
                        title: 'Citas de Hoy',
                        value: '${todayAppointments.length} programadas',
                        subtitle:
                            '${todayAppointments.where((a) => a.status == "En curso").length} en curso • ${todayAppointments.where((a) => a.status == "Confirmada").length} confirmadas',
                        icon: Icons.event_available_outlined,
                        iconColor: AppColors.tertiary,
                        iconBgColor: AppColors.tertiaryContainer.withOpacity(
                          0.4,
                        ),
                        trendText: '100% cabinas activas',
                        isTrendPositive: true,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: StatCard(
                        title: 'Ocupación de Cabinas',
                        value: '85%',
                        subtitle:
                            'Cabina 1, 2 y Suite en uso secuencial optimizado',
                        icon: Icons.meeting_room_outlined,
                        iconColor: const Color(0xFF79545E),
                        iconBgColor: const Color(0xFFFDCED9).withOpacity(0.4),
                        trendText: 'Alta demanda vespertina',
                        isTrendPositive: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Pending Conflict Alert Banner (If worker requested time-off during appointment)
                if (pendingConflicts.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3CD),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFFEAA7)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Color(0xFF855A00),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.warning_amber_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Conflicto de Horario Detectado (${pendingConflicts.first.workerName})',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF533800),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${pendingConflicts.first.workerName} solicitó salida médica durante el "${pendingConflicts.first.conflictingServiceName}". Se requiere reasignar o reagendar.',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  color: const Color(0xFF6B4800),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          icon: const Icon(
                            Icons.rule_folder_outlined,
                            size: 16,
                          ),
                          label: const Text('Resolver en Solicitudes'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF855A00),
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            if (widget.onNavigateTab != null) {
                              widget.onNavigateTab!(6); // Solicitudes tab
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Citas del Día Section
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      // Table Header & Tabs
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Citas del Día',
                                  style: GoogleFonts.playfairDisplay(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${todayAppointments.length} reservaciones programadas para hoy',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // Filter Pills
                            Wrap(
                              spacing: 6,
                              children:
                                  [
                                    'Todas',
                                    'En curso',
                                    'Confirmadas',
                                    'Pendientes',
                                  ].map((filter) {
                                    final isSelected =
                                        _selectedStatusFilter.toLowerCase() ==
                                        filter.toLowerCase();
                                    return ChoiceChip(
                                      label: Text(filter),
                                      selected: isSelected,
                                      selectedColor: AppColors.primary,
                                      labelStyle: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        fontWeight: isSelected
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: isSelected
                                            ? Colors.white
                                            : AppColors.textPrimary,
                                      ),
                                      onSelected: (selected) {
                                        if (selected) {
                                          setState(
                                            () =>
                                                _selectedStatusFilter = filter,
                                          );
                                        }
                                      },
                                    );
                                  }).toList(),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),

                      // Table
                      if (filteredAppointments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(40),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.event_busy_outlined,
                                  size: 40,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No hay citas que coincidan con el filtro seleccionado.',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        LayoutBuilder(
                          builder: (context, constraints) =>
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: math.max(constraints.maxWidth, 1100),
                                  child: Column(
                                    children: [
                                      ...filteredAppointments
                                          .asMap()
                                          .entries
                                          .map((entry) {
                                            final index = entry.key;
                                            final apt = entry.value;
                                            return Column(
                                              children: [
                                                if (index > 0)
                                                  const Divider(height: 1),
                                                _buildAppointmentRow(
                                                  context,
                                                  apt,
                                                  spaData,
                                                  currency,
                                                ),
                                              ],
                                            );
                                          }),
                                    ],
                                  ),
                                ),
                              ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Bottom Section: Próximas 48 Horas
                Text(
                  'Próximas 48 Horas (Reservaciones Adelantadas)',
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: upcomingAppointments.map((apt) {
                    return Expanded(
                      child: Container(
                        margin: const EdgeInsets.only(right: 16),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                StatusBadge(label: apt.status),
                                Text(
                                  '${DateFormat('dd MMM').format(apt.date)} • ${apt.time}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              apt.clientName,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              apt.serviceName,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 10,
                                  backgroundImage: NetworkImage(
                                    apt.workerAvatar,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  apt.workerName,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  currency.format(apt.totalAmount),
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppointmentRow(
    BuildContext context,
    AppointmentModel apt,
    SpaDataService spaData,
    NumberFormat currency,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          // Time & Cabin
          SizedBox(
            width: 110,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.access_time,
                      size: 14,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      apt.time,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                Text(
                  apt.cabinNumber,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),

          // Client
          Expanded(
            flex: 3,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundImage: NetworkImage(apt.clientAvatar),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        apt.clientName,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        apt.clientPhone,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Service & Duration
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  apt.serviceName,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${apt.durationMinutes} min • ${currency.format(apt.totalAmount)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),

          // Therapist
          Expanded(
            flex: 2,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundImage: NetworkImage(apt.workerAvatar),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    apt.workerName,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      color: AppColors.textPrimary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),

          // Status Badge
          SizedBox(
            width: 110,
            child: Center(child: StatusBadge(label: apt.status)),
          ),

          // Payment Status & Balances
          SizedBox(
            width: 150,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                StatusBadge(label: apt.paymentStatus),
                const SizedBox(height: 2),
                Text(
                  apt.balanceDue <= 0
                      ? 'Saldado'
                      : 'Saldo: ${currency.format(apt.balanceDue)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: apt.balanceDue <= 0
                        ? AppColors.tertiary
                        : AppColors.primary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 12),

          // Action Buttons
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Ver Expediente',
                icon: const Icon(
                  Icons.visibility_outlined,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                onPressed: () => AppointmentModals.showAppointmentDetail(
                  context,
                  spaData,
                  apt,
                ),
              ),
              IconButton(
                tooltip: 'Cobrar / Registrar Pago',
                icon: const Icon(
                  Icons.monetization_on_outlined,
                  size: 18,
                  color: AppColors.tertiary,
                ),
                onPressed: () =>
                    AppointmentModals.showPaymentDialog(context, spaData, apt),
              ),
              IconButton(
                tooltip: 'Reagendar',
                icon: const Icon(
                  Icons.edit_calendar_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                onPressed: () => AppointmentModals.showRescheduleDialog(
                  context,
                  spaData,
                  apt,
                ),
              ),
              IconButton(
                tooltip: 'Cancelar Cita',
                icon: const Icon(
                  Icons.cancel_outlined,
                  size: 18,
                  color: AppColors.error,
                ),
                onPressed: () =>
                    AppointmentModals.showCancelDialog(context, spaData, apt),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
