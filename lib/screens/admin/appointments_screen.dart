import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/appointment_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/modals/appointment_modals.dart';
import '../../widgets/status_badge.dart';

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _searchController = TextEditingController();
  String _selectedStatusFilter = 'Todas';
  String _selectedPaymentFilter = 'Todos';
  String _selectedWorkerFilter = 'Todos';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final currency = NumberFormat.currency(
      locale: 'es_CL',
      symbol: '\$',
      decimalDigits: 0,
    );

    // Apply filters
    final searchQuery = _searchController.text.trim().toLowerCase();
    final appointments = spaData.appointments.where((apt) {
      if (searchQuery.isNotEmpty) {
        final matchesClient = apt.clientName.toLowerCase().contains(
          searchQuery,
        );
        final matchesService = apt.serviceName.toLowerCase().contains(
          searchQuery,
        );
        if (!matchesClient && !matchesService) return false;
      }

      if (_selectedStatusFilter != 'Todas') {
        if (apt.status.toLowerCase() != _selectedStatusFilter.toLowerCase()) {
          return false;
        }
      }

      if (_selectedPaymentFilter != 'Todos') {
        if (apt.paymentStatus.toLowerCase() !=
            _selectedPaymentFilter.toLowerCase()) {
          return false;
        }
      }

      if (_selectedWorkerFilter != 'Todos') {
        if (apt.workerName.toLowerCase() !=
            _selectedWorkerFilter.toLowerCase()) {
          return false;
        }
      }

      return true;
    }).toList();

    return Column(
      children: [
        AppHeader(
          title: 'Gestión de Citas',
          subtitle:
              'Control general de reservaciones, validación de anticipos 30% y estados de cabina',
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
                // Filter and Search Toolbar
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextFormField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText:
                                    'Buscar por nombre de clienta o servicio...',
                                prefixIcon: const Icon(Icons.search, size: 20),
                                suffixIcon: _searchController.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {});
                                        },
                                      )
                                    : null,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          // Filter by Specialist
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: _selectedWorkerFilter,
                              isDense: true,
                              isExpanded: true,
                              items:
                                  [
                                        'Todos',
                                        'Martín Vega',
                                        'Camila Navarrete',
                                        'Daniela Paz',
                                        'Laura Rojas',
                                      ]
                                      .map(
                                        (w) => DropdownMenuItem(
                                          value: w,
                                          child: Text(
                                            'Terapeuta: $w',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (val) => setState(
                                () => _selectedWorkerFilter = val ?? 'Todos',
                              ),
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          // Filter by Payment Status
                          Expanded(
                            flex: 2,
                            child: DropdownButtonFormField<String>(
                              value: _selectedPaymentFilter,
                              isDense: true,
                              isExpanded: true,
                              items:
                                  [
                                        'Todos',
                                        'Pagado',
                                        'Anticipo 30%',
                                        'Pendiente',
                                      ]
                                      .map(
                                        (p) => DropdownMenuItem(
                                          value: p,
                                          child: Text(
                                            'Pago: $p',
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                            ),
                                          ),
                                        ),
                                      )
                                      .toList(),
                              onChanged: (val) => setState(
                                () => _selectedPaymentFilter = val ?? 'Todos',
                              ),
                              decoration: const InputDecoration(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Status Chips row
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          Text(
                            'Estado de la Cita:',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Wrap(
                            spacing: 8,
                            children:
                                [
                                  'Todas',
                                  'Confirmada',
                                  'En curso',
                                  'Pendiente',
                                  'Cancelada',
                                ].map((status) {
                                  final isSelected =
                                      _selectedStatusFilter.toLowerCase() ==
                                      status.toLowerCase();
                                  return ChoiceChip(
                                    label: Text(status),
                                    selected: isSelected,
                                    selectedColor: AppColors.primary,
                                    labelStyle: GoogleFonts.plusJakartaSans(
                                      fontSize: 11.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: isSelected
                                          ? Colors.white
                                          : AppColors.textPrimary,
                                    ),
                                    onSelected: (sel) {
                                      if (sel) {
                                        setState(
                                          () => _selectedStatusFilter = status,
                                        );
                                      }
                                    },
                                  );
                                }).toList(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Table Container
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      // Table Header Count Bar
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${appointments.length} Citas Registradas',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Regla Operativa: Reservas confirmadas con depósito mínimo del 30%',
                              softWrap: true,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),

                      // List of appointments
                      if (appointments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(48),
                          child: Center(
                            child: Column(
                              children: [
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 44,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No se encontraron citas con los filtros aplicados.',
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
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: appointments.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final apt = appointments[index];
                            return _buildAppointmentsTableRow(
                              context,
                              apt,
                              spaData,
                              currency,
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

  Widget _buildAppointmentsTableRow(
    BuildContext context,
    AppointmentModel apt,
    SpaDataService spaData,
    NumberFormat currency,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          // Date & Time
          SizedBox(
            width: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('dd/MM/yyyy').format(apt.date),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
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
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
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

          // Client Info
          Expanded(
            flex: 3,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 17,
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
                        ),
                      ),
                      Text(
                        '${apt.clientPhone} • ${apt.clientEmail}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Service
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
                  ),
                ),
                Text(
                  '${apt.durationMinutes} min • Total: ${currency.format(apt.totalAmount)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),

          // Assigned Worker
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
                    style: GoogleFonts.plusJakartaSans(fontSize: 12.5),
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

          // Financial Status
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
                tooltip: 'Registrar Pago / Abono',
                icon: const Icon(
                  Icons.monetization_on_outlined,
                  size: 18,
                  color: AppColors.tertiary,
                ),
                // Sin cobros en citas canceladas o ya pagadas.
                onPressed: apt.status == 'Cancelada' || apt.balanceDue <= 0
                    ? null
                    : () => AppointmentModals.showPaymentDialog(
                        context,
                        spaData,
                        apt,
                      ),
              ),
              IconButton(
                tooltip: 'Reagendar',
                icon: const Icon(
                  Icons.edit_calendar_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                // Solo se reagendan citas que aún no comienzan.
                onPressed:
                    apt.status == 'Pendiente' || apt.status == 'Confirmada'
                    ? () => AppointmentModals.showRescheduleDialog(
                        context,
                        spaData,
                        apt,
                      )
                    : null,
              ),
              IconButton(
                tooltip: 'Cancelar Cita',
                icon: const Icon(
                  Icons.cancel_outlined,
                  size: 18,
                  color: AppColors.error,
                ),
                onPressed:
                    apt.status == 'Cancelada' || apt.status == 'Finalizada'
                    ? null
                    : () => AppointmentModals.showCancelDialog(
                        context,
                        spaData,
                        apt,
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
