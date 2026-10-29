import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/status_badge.dart';

class WorkersScreen extends StatelessWidget {
  const WorkersScreen({super.key});

  void _showWorkerDialog(
    BuildContext context,
    SpaDataService spaData, {
    WorkerModel? workerToEdit,
  }) {
    final nameCtrl = TextEditingController(text: workerToEdit?.name ?? '');
    final roleCtrl = TextEditingController(
      text: workerToEdit?.roleName ?? 'Terapeuta Holística',
    );
    final emailCtrl = TextEditingController(text: workerToEdit?.email ?? '');
    final phoneCtrl = TextEditingController(
      text: workerToEdit?.phone ?? '+56 9 ',
    );
    final hoursCtrl = TextEditingController(
      text: workerToEdit?.workingHours ?? '09:00 - 18:00',
    );
    String status = workerToEdit?.status ?? 'Activo';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          workerToEdit == null
              ? 'Nueva Terapeuta / Especialista'
              : 'Editar Especialista',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nombre y Apellidos',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: roleCtrl,
                  decoration: const InputDecoration(labelText: 'Cargo / Rol'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: emailCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Correo Institucional',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: phoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: hoursCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Jornada Horaria',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: status,
                        items: ['Activo', 'Permiso', 'Inactivo']
                            .map(
                              (s) => DropdownMenuItem(value: s, child: Text(s)),
                            )
                            .toList(),
                        onChanged: (val) => status = val ?? status,
                        decoration: const InputDecoration(labelText: 'Estado'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;

              if (workerToEdit == null) {
                final newWorker = WorkerModel(
                  id: 'w-${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  roleName: roleCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  avatarUrl:
                      'https://images.unsplash.com/photo-1573497019940-1c28c88b4f3e?w=120',
                  status: status,
                  workingHours: hoursCtrl.text.trim(),
                  specialties: ['Masajes', 'Rituales'],
                  assignedAppointmentsCount: 0,
                );
                spaData.addWorker(newWorker);
              } else {
                final updated = workerToEdit.copyWith(
                  name: nameCtrl.text.trim(),
                  roleName: roleCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  status: status,
                  workingHours: hoursCtrl.text.trim(),
                );
                spaData.updateWorker(updated);
              }

              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Especialista guardada correctamente.'),
                  backgroundColor: AppColors.tertiary,
                ),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();

    return Column(
      children: [
        AppHeader(
          title: 'Equipo & Horarios',
          subtitle:
              'Directorio de especialistas, competencias y turnos de atención',
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Nueva Especialista'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
              ),
              onPressed: () => _showWorkerDialog(context, spaData),
            ),
          ],
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 18,
                    mainAxisSpacing: 18,
                    mainAxisExtent: 250,
                  ),
                  itemCount: spaData.workers.length,
                  itemBuilder: (context, index) {
                    final worker = spaData.workers[index];
                    return Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 26,
                                child: Text(
                                  worker.name.isEmpty ? 'T' : worker.name[0],
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      worker.name,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      worker.roleName,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 12,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              StatusBadge(label: worker.status),
                            ],
                          ),
                          const Divider(height: 24),

                          Row(
                            children: [
                              const Icon(
                                Icons.access_time,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Jornada: ${worker.workingHours}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${worker.assignedAppointmentsCount} citas hoy',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.tertiary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          Row(
                            children: [
                              const Icon(
                                Icons.phone_outlined,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                worker.phone,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              const Icon(
                                Icons.email_outlined,
                                size: 15,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  worker.email,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          Wrap(
                            spacing: 6,
                            children: worker.specialties.map((spec) {
                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Text(
                                  spec,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
