import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/schedule_request_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_badge.dart';

class ScheduleRequestsScreen extends StatefulWidget {
  const ScheduleRequestsScreen({super.key});

  @override
  State<ScheduleRequestsScreen> createState() => _ScheduleRequestsScreenState();
}

class _ScheduleRequestsScreenState extends State<ScheduleRequestsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showConflictResolutionDialog(
    BuildContext context,
    SpaDataService spaData,
    ScheduleRequestModel request,
  ) {
    // Other available workers
    // Reemplazantes: activas, distintas de quien pide el permiso y libres en
    // el horario de la cita en conflicto.
    final conflictApt = spaData.appointments
        .where((a) => a.id == request.conflictingAppointmentId)
        .firstOrNull;
    final availableWorkers = spaData.workers.where((w) {
      if (w.name == request.workerName || w.status != 'Activo') return false;
      if (conflictApt == null) return true;
      return spaData.findScheduleConflict(
            date: conflictApt.date,
            time: conflictApt.time,
            durationMinutes: conflictApt.durationMinutes,
            workerName: w.name,
            ignoreId: conflictApt.id,
          ) ==
          null;
    }).toList();
    String? selectedSubstitute = availableWorkers.isNotEmpty
        ? availableWorkers.first.name
        : null;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) {
          return AlertDialog(
            title: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFF855A00),
                ),
                const SizedBox(width: 8),
                Text(
                  'Resolver Conflicto y Aprobar',
                  style: GoogleFonts.playfairDisplay(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'La solicitud de ${request.workerName} para el ${DateFormat('dd/MM/yyyy').format(request.requestDate)} (${request.timeSlot}) coincide con:',
                    style: GoogleFonts.plusJakartaSans(fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3CD),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFFEAA7)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cita en conflicto: ${request.conflictingServiceName}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF533800),
                          ),
                        ),
                        Text(
                          'Clienta: ${request.conflictingClientName}',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: const Color(0xFF6B4800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Reasignar cita a otra terapeuta activa:',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: selectedSubstitute,
                    items: availableWorkers.map((w) {
                      return DropdownMenuItem(
                        value: w.name,
                        child: Text('${w.name} (${w.roleName})'),
                      );
                    }).toList(),
                    onChanged: (val) =>
                        setModalState(() => selectedSubstitute = val),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.person_outline, size: 18),
                    ),
                  ),
                  if (availableWorkers.isEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'No hay especialistas activas libres en ese horario. Reagenda la cita antes de aprobar el permiso.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        color: AppColors.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Al confirmar, el permiso quedará aprobado y la cita pasará a la agenda de la especialista seleccionada.',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Cancelar'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                ),
                onPressed: selectedSubstitute == null
                    ? null
                    : () {
                        spaData.approveScheduleRequest(
                          request.id,
                          reassignedWorkerName: selectedSubstitute,
                        );
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Solicitud aprobada y cita reasignada a $selectedSubstitute.',
                            ),
                            backgroundColor: AppColors.tertiary,
                          ),
                        );
                      },
                child: const Text('Aprobar & Reasignar'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();

    final pending = spaData.scheduleRequests
        .where((r) => r.status == 'Pendiente')
        .toList();
    final approved = spaData.scheduleRequests
        .where((r) => r.status == 'Aprobada')
        .toList();
    final rejected = spaData.scheduleRequests
        .where((r) => r.status == 'Rechazada')
        .toList();

    return Column(
      children: [
        AppHeader(
          title: 'Solicitudes de Horarios',
          subtitle:
              'Revisión y resolución de permisos, ausencias y turnos fuera de cabina',
        ),

        // Tabs
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            labelStyle: GoogleFonts.plusJakartaSans(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
            tabs: [
              Tab(text: 'Pendientes (${pending.length})'),
              Tab(text: 'Aprobadas (${approved.length})'),
              Tab(text: 'Rechazadas (${rejected.length})'),
            ],
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildRequestsList(context, pending, spaData),
              _buildRequestsList(context, approved, spaData),
              _buildRequestsList(context, rejected, spaData),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRequestsList(
    BuildContext context,
    List<ScheduleRequestModel> requests,
    SpaDataService spaData,
  ) {
    if (requests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.assignment_turned_in_outlined,
              size: 48,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              'No hay solicitudes en esta sección.',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 14,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(28),
      itemCount: requests.length,
      itemBuilder: (context, index) {
        final req = requests[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: req.hasConflict && req.status == 'Pendiente'
                  ? const Color(0xFFFFEAA7)
                  : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    child: Text(
                      req.workerName.isEmpty ? 'T' : req.workerName[0],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          req.workerName,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          req.workerRole,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusBadge(label: req.status),
                ],
              ),
              const Divider(height: 24),

              Row(
                children: [
                  const Icon(
                    Icons.event_outlined,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Fecha: ${DateFormat('dd/MM/yyyy').format(req.requestDate)} • Horario: ${req.timeSlot}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      req.reasonCategory,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              Text(
                'Justificación:',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                req.justification,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),

              if (req.hasConflict && req.status == 'Pendiente') ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3CD),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFFEAA7)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: Color(0xFF855A00),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '¡Conflicto de Cita! Coincide con "${req.conflictingServiceName}" de la clienta ${req.conflictingClientName}.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF533800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              if (req.reassignedWorkerName != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.tertiaryContainer.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppColors.tertiary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Cita reasignada exitosamente a: ${req.reassignedWorkerName}',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.tertiary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              if (req.status == 'Pendiente')
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                      ),
                      onPressed: () {
                        spaData.rejectScheduleRequest(req.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Solicitud rechazada.')),
                        );
                      },
                      child: const Text('Rechazar'),
                    ),
                    const SizedBox(width: 10),
                    if (req.hasConflict)
                      ElevatedButton.icon(
                        icon: const Icon(Icons.swap_horiz, size: 18),
                        label: const Text('Resolver Conflicto & Aprobar'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF855A00),
                        ),
                        onPressed: () => _showConflictResolutionDialog(
                          context,
                          spaData,
                          req,
                        ),
                      )
                    else
                      ElevatedButton.icon(
                        icon: const Icon(Icons.check, size: 18),
                        label: const Text('Aprobar Solicitud'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.tertiary,
                        ),
                        onPressed: () {
                          spaData.approveScheduleRequest(req.id);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Solicitud aprobada sin conflictos.',
                              ),
                              backgroundColor: AppColors.tertiary,
                            ),
                          );
                        },
                      ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
