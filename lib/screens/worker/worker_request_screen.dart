import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/schedule_request_model.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_badge.dart';

class WorkerRequestScreen extends StatefulWidget {
  const WorkerRequestScreen({super.key});

  @override
  State<WorkerRequestScreen> createState() => _WorkerRequestScreenState();
}

class _WorkerRequestScreenState extends State<WorkerRequestScreen> {
  DateTime _selectedDate = DateTime.now();
  String _selectedTimeSlot = '14:00 - 18:00 (Tarde)';
  String _reasonCategory = 'Cita médica especialista';
  final _justificationController = TextEditingController();

  final List<String> _timeSlots = [
    '09:00 - 13:00 (Mañana)',
    '14:00 - 18:00 (Tarde)',
    'Jornada Completa',
  ];

  final List<String> _categories = [
    'Cita médica especialista',
    'Asunto personal urgente',
    'Capacitación externa',
  ];

  @override
  void dispose() {
    _justificationController.dispose();
    super.dispose();
  }

  void _submitRequest(
    BuildContext context,
    SpaDataService spaData,
    AuthService auth,
  ) {
    if (_justificationController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor describe la justificación del permiso.'),
        ),
      );
      return;
    }

    final user = auth.currentUser;
    final workerName = user?.name ?? 'Martín Vega';

    // Check conflict
    final conflictingApt = spaData.appointments.firstWhere((a) {
      final isSameDate =
          a.date.year == _selectedDate.year &&
          a.date.month == _selectedDate.month &&
          a.date.day == _selectedDate.day;
      final isSameWorker = a.workerName == workerName;
      return isSameDate && isSameWorker && a.status != 'Cancelada';
    }, orElse: () => spaData.appointments.first);

    final hasConflict = spaData.appointments.any((a) {
      final isSameDate =
          a.date.year == _selectedDate.year &&
          a.date.month == _selectedDate.month &&
          a.date.day == _selectedDate.day;
      final isSameWorker = a.workerName == workerName;
      return isSameDate && isSameWorker && a.status != 'Cancelada';
    });

    final newRequest = ScheduleRequestModel(
      id: 'req-${DateTime.now().millisecondsSinceEpoch}',
      workerId: user?.id ?? 'w-1',
      workerName: workerName,
      workerAvatar:
          user?.avatarUrl ??
          'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
      workerRole: user?.specialty ?? 'Terapeuta Holístico Senior',
      requestDate: _selectedDate,
      timeSlot: _selectedTimeSlot,
      reasonCategory: _reasonCategory,
      justification: _justificationController.text.trim(),
      status: 'Pendiente',
      hasConflict: hasConflict,
      conflictingAppointmentId: hasConflict ? conflictingApt.id : null,
      conflictingClientName: hasConflict ? conflictingApt.clientName : null,
      conflictingServiceName: hasConflict ? conflictingApt.serviceName : null,
    );

    spaData.createScheduleRequest(newRequest);
    _justificationController.clear();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          hasConflict
              ? 'Solicitud enviada a Dirección. Se detectó conflicto y requerirá reasignación.'
              : 'Solicitud enviada exitosamente a Dirección.',
        ),
        backgroundColor: hasConflict
            ? const Color(0xFF855A00)
            : AppColors.tertiary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spaData = context.watch<SpaDataService>();
    final workerName = auth.currentUser?.name ?? 'Martín Vega';

    final myRequests = spaData.scheduleRequests
        .where((r) => r.workerName == workerName)
        .toList();

    // Check potential conflict for current form selection
    final hasConflictWithActiveAppointment = spaData.appointments.any((a) {
      final isSameDate =
          a.date.year == _selectedDate.year &&
          a.date.month == _selectedDate.month &&
          a.date.day == _selectedDate.day;
      final isSameWorker = a.workerName == workerName;
      return isSameDate && isSameWorker && a.status != 'Cancelada';
    });

    return Column(
      children: [
        AppHeader(
          title: 'Solicitar Horario Fuera',
          subtitle:
              'Gestión de permisos personales, controles médicos y capacitaciones',
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: Request Form
                Expanded(
                  flex: 5,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nueva Solicitud de Ausencia / Permiso',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Tu solicitud será revisada por la Dirección de Luna Spa.',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Divider(height: 24),

                        // Specialist prefilled
                        Text(
                          'Especialista Solicitante',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 14,
                                child: Text(
                                  workerName.isEmpty ? 'T' : workerName[0],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                workerName,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Date & Slot
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Fecha Solicitada',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap: () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: _selectedDate,
                                        firstDate: DateTime.now(),
                                        lastDate: DateTime.now().add(
                                          const Duration(days: 90),
                                        ),
                                      );
                                      if (picked != null) {
                                        setState(() => _selectedDate = picked);
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        border: Border.all(
                                          color: AppColors.border,
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.calendar_today_outlined,
                                            size: 16,
                                            color: AppColors.primary,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            DateFormat(
                                              'dd/MM/yyyy',
                                            ).format(_selectedDate),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Bloque Horario',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  DropdownButtonFormField<String>(
                                    value: _selectedTimeSlot,
                                    isExpanded: true,
                                    items: _timeSlots
                                        .map(
                                          (s) => DropdownMenuItem(
                                            value: s,
                                            child: Text(
                                              s,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (val) => setState(
                                      () => _selectedTimeSlot =
                                          val ?? _selectedTimeSlot,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Motivo
                        Text(
                          'Categoría de Motivo',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          value: _reasonCategory,
                          items: _categories
                              .map(
                                (c) =>
                                    DropdownMenuItem(value: c, child: Text(c)),
                              )
                              .toList(),
                          onChanged: (val) => setState(
                            () => _reasonCategory = val ?? _reasonCategory,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Justification
                        Text(
                          'Justificación y Detalle',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _justificationController,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText:
                                'Explica el motivo de la salida médica o personal...',
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Conflict Live Notice
                        if (hasConflictWithActiveAppointment) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF3CD),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFFFFEAA7),
                              ),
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
                                    'Atención: Tienes citas agendadas en esta fecha. Al enviar la solicitud, la dirección evaluará reasignar la clienta a otra terapeuta.',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: const Color(0xFF533800),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        SizedBox(
                          width: double.infinity,
                          height: 44,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.send_outlined, size: 18),
                            label: const Text('Enviar Solicitud a Dirección'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primary,
                            ),
                            onPressed: () =>
                                _submitRequest(context, spaData, auth),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 24),

                // Right: Request History
                Expanded(
                  flex: 4,
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Mis Solicitudes Anteriores',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Historial y estado de tus permisos',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const Divider(height: 24),

                        if (myRequests.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: Text('No has enviado solicitudes.'),
                            ),
                          )
                        else
                          ...myRequests.map((req) {
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${DateFormat('dd/MM/yyyy').format(req.requestDate)} • ${req.timeSlot}',
                                          softWrap: true,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      StatusBadge(label: req.status),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    req.reasonCategory,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    req.justification,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  if (req.reassignedWorkerName != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Cita reasignada a: ${req.reassignedWorkerName}',
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11.5,
                                        color: AppColors.tertiary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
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
