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

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _currentDate = DateTime.now();
  String? _selectedWorkerFilter; // null = all

  final List<String> _timeSlots = [
    '09:00',
    '10:00',
    '11:00',
    '12:00',
    '13:00',
    '14:00',
    '15:00',
    '16:00',
    '17:00',
    '18:00',
  ];

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final activeWorkers = spaData.workers.where((w) {
      if (_selectedWorkerFilter == null) return true;
      return w.name == _selectedWorkerFilter;
    }).toList();

    return Column(
      children: [
        AppHeader(
          title: 'Calendario de Citas',
          subtitle:
              'Planificación de terapeutas, asignación de cabinas y control horario',
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nueva Cita'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              onPressed: () =>
                  AppointmentModals.showNewAppointmentDialog(context, spaData),
            ),
          ],
        ),

        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                // Calendar Controls Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      // Date Navigation
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () {
                          setState(() {
                            _currentDate = _currentDate.subtract(
                              const Duration(days: 1),
                            );
                          });
                        },
                      ),
                      OutlinedButton(
                        onPressed: () {
                          setState(() {
                            _currentDate = DateTime.now();
                          });
                        },
                        child: const Text('Hoy'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () {
                          setState(() {
                            _currentDate = _currentDate.add(
                              const Duration(days: 1),
                            );
                          });
                        },
                      ),
                      const SizedBox(width: 12),
                      Text(
                        DateFormat(
                          "EEEE, d 'de' MMMM, yyyy",
                          'es_ES',
                        ).format(_currentDate),
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      // Filter by worker chips
                      ...[
                        ChoiceChip(
                          label: const Text('Todos'),
                          selected: _selectedWorkerFilter == null,
                          selectedColor: AppColors.primary,
                          labelStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            color: _selectedWorkerFilter == null
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          onSelected: (s) {
                            if (s) setState(() => _selectedWorkerFilter = null);
                          },
                        ),
                        ...spaData.workers.map((w) {
                          final isSel = _selectedWorkerFilter == w.name;
                          return ChoiceChip(
                            label: Text(w.name),
                            selected: isSel,
                            selectedColor: AppColors.primary,
                            labelStyle: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              color: isSel
                                  ? Colors.white
                                  : AppColors.textPrimary,
                            ),
                            onSelected: (s) {
                              setState(
                                () => _selectedWorkerFilter = s ? w.name : null,
                              );
                            },
                          );
                        }),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Calendar Matrix Grid
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        // Matrix Column Headers: Specialists
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: const BoxDecoration(
                            color: AppColors.surfaceContainerLow,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(14),
                            ),
                            border: Border(
                              bottom: BorderSide(color: AppColors.border),
                            ),
                          ),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 80,
                                child: Center(
                                  child: Text(
                                    'HORA',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                              ...activeWorkers.map((w) {
                                return Expanded(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        child: Text(
                                          w.name.isEmpty ? 'T' : w.name[0],
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          w.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),

                        // Time Rows
                        Expanded(
                          child: ListView.separated(
                            itemCount: _timeSlots.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (context, slotIndex) {
                              final slotTime = _timeSlots[slotIndex];
                              return SizedBox(
                                height: 80,
                                child: Row(
                                  children: [
                                    // Time Label
                                    Container(
                                      width: 80,
                                      alignment: Alignment.center,
                                      decoration: const BoxDecoration(
                                        border: Border(
                                          right: BorderSide(
                                            color: AppColors.border,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        slotTime,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ),

                                    // Columns for each worker
                                    ...activeWorkers.map((worker) {
                                      // Find appointment in this slot
                                      final apt = spaData.appointments
                                          .firstWhere(
                                            (a) {
                                              final isSameDate =
                                                  a.date.year ==
                                                      _currentDate.year &&
                                                  a.date.month ==
                                                      _currentDate.month &&
                                                  a.date.day ==
                                                      _currentDate.day;
                                              final isSameWorker =
                                                  a.workerName == worker.name;
                                              final isSameHour = a.time
                                                  .startsWith(
                                                    slotTime.substring(0, 2),
                                                  );
                                              return isSameDate &&
                                                  isSameWorker &&
                                                  isSameHour &&
                                                  a.status != 'Cancelada';
                                            },
                                            orElse: () => AppointmentModel(
                                              id: '',
                                              clientName: '',
                                              clientPhone: '',
                                              clientEmail: '',
                                              clientAvatar: '',
                                              serviceName: '',
                                              serviceCategory: '',
                                              durationMinutes: 0,
                                              totalAmount: 0,
                                              workerName: '',
                                              workerAvatar: '',
                                              date: _currentDate,
                                              time: '',
                                              status: '',
                                              amountPaid: 0,
                                              cabinNumber: '',
                                              notes: '',
                                            ),
                                          );

                                      final hasApt = apt.id.isNotEmpty;

                                      return Expanded(
                                        child: Container(
                                          padding: const EdgeInsets.all(4),
                                          decoration: const BoxDecoration(
                                            border: Border(
                                              right: BorderSide(
                                                color: AppColors.borderSubtle,
                                              ),
                                            ),
                                          ),
                                          child: hasApt
                                              ? InkWell(
                                                  onTap: () =>
                                                      AppointmentModals.showAppointmentDetail(
                                                        context,
                                                        spaData,
                                                        apt,
                                                      ),
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 6,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          apt.status ==
                                                              'En curso'
                                                          ? AppColors
                                                                .statusInProgressBg
                                                          : AppColors
                                                                .primaryContainer
                                                                .withOpacity(
                                                                  0.35,
                                                                ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                      border: Border.all(
                                                        color:
                                                            apt.status ==
                                                                'En curso'
                                                            ? AppColors
                                                                  .statusInProgressText
                                                                  .withOpacity(
                                                                    0.4,
                                                                  )
                                                            : AppColors.primary
                                                                  .withOpacity(
                                                                    0.3,
                                                                  ),
                                                      ),
                                                    ),
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .center,
                                                      children: [
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .spaceBetween,
                                                          children: [
                                                            Expanded(
                                                              child: Text(
                                                                apt.clientName,
                                                                style: GoogleFonts.plusJakartaSans(
                                                                  fontSize: 12,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: AppColors
                                                                      .textPrimary,
                                                                ),
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                              ),
                                                            ),
                                                            StatusBadge(
                                                              label: apt.status,
                                                            ),
                                                          ],
                                                        ),
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Text(
                                                          '${apt.serviceName} • ${apt.cabinNumber}',
                                                          style: GoogleFonts.plusJakartaSans(
                                                            fontSize: 11,
                                                            color: AppColors
                                                                .textSecondary,
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                )
                                              : InkWell(
                                                  onTap: () =>
                                                      AppointmentModals.showNewAppointmentDialog(
                                                        context,
                                                        spaData,
                                                      ),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  hoverColor: AppColors
                                                      .surfaceContainerLow,
                                                  child: Center(
                                                    child: Icon(
                                                      Icons.add_circle_outline,
                                                      size: 16,
                                                      color: AppColors.textMuted
                                                          .withOpacity(0.5),
                                                    ),
                                                  ),
                                                ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              );
                            },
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
      ],
    );
  }
}
