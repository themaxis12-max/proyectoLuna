import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/client_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/modals/appointment_modals.dart';
import '../../widgets/status_badge.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  final _searchController = TextEditingController();
  String _selectedStatusFilter = 'Todas';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showNewClientDialog(BuildContext context, SpaDataService spaData, {ClientModel? clientToEdit}) {
    final nameCtrl = TextEditingController(text: clientToEdit?.name ?? '');
    final emailCtrl = TextEditingController(text: clientToEdit?.email ?? '');
    final phoneCtrl = TextEditingController(text: clientToEdit?.phone ?? '+56 9 ');
    final notesCtrl = TextEditingController(text: clientToEdit?.notes ?? '');
    final allergiesCtrl = TextEditingController(text: clientToEdit?.allergies ?? '');
    final preferencesCtrl = TextEditingController(text: clientToEdit?.preferences ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          clientToEdit == null ? 'Nueva Clienta' : 'Editar Ficha de Clienta',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre completo')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextFormField(controller: emailCtrl, decoration: const InputDecoration(labelText: 'Correo'))),
                    const SizedBox(width: 12),
                    Expanded(child: TextFormField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Teléfono'))),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(controller: allergiesCtrl, decoration: const InputDecoration(labelText: 'Alergias o contraindicaciones')),
                const SizedBox(height: 12),
                TextFormField(controller: preferencesCtrl, decoration: const InputDecoration(labelText: 'Preferencias de cabina y aromaterapia')),
                const SizedBox(height: 12),
                TextFormField(controller: notesCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Notas adicionales')),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;

              if (clientToEdit == null) {
                final newClient = ClientModel(
                  id: 'c-${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  avatarUrl: 'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120',
                  status: 'Activa',
                  totalVisits: 0,
                  lastVisit: DateTime.now(),
                  notes: notesCtrl.text.trim(),
                  allergies: allergiesCtrl.text.trim(),
                  preferences: preferencesCtrl.text.trim(),
                );
                spaData.addClient(newClient);
              } else {
                final updated = clientToEdit.copyWith(
                  name: nameCtrl.text.trim(),
                  email: emailCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  notes: notesCtrl.text.trim(),
                  allergies: allergiesCtrl.text.trim(),
                  preferences: preferencesCtrl.text.trim(),
                );
                spaData.updateClient(updated);
              }

              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(clientToEdit == null ? 'Clienta registrada con éxito.' : 'Ficha actualizada.'),
                  backgroundColor: AppColors.tertiary,
                ),
              );
            },
            child: Text(clientToEdit == null ? 'Guardar Clienta' : 'Guardar Cambios'),
          ),
        ],
      ),
    );
  }

  void _showClientDossier(BuildContext context, ClientModel client, SpaDataService spaData) {
    final clientAppointments = spaData.appointments.where((a) => a.clientName == client.name).toList();

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620, maxHeight: 680),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(radius: 26, backgroundImage: NetworkImage(client.avatarUrl)),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(client.name, style: GoogleFonts.playfairDisplay(fontSize: 20, fontWeight: FontWeight.w700)),
                            Text('${client.phone} • ${client.email}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textSecondary)),
                          ],
                        ),
                      ],
                    ),
                    IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.of(ctx).pop()),
                  ],
                ),
                const Divider(height: 28),

                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Tags & stats
                        Row(
                          children: [
                            StatusBadge(label: client.status),
                            const SizedBox(width: 12),
                            Text('Total visitas: ${client.totalVisits}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 12),
                            Text('Última visita: ${DateFormat('dd/MM/yyyy').format(client.lastVisit)}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textMuted)),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Clinical notes & preferences
                        if (client.allergies != null && client.allergies!.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.errorContainer.withOpacity(0.5), borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                                const SizedBox(width: 8),
                                Expanded(child: Text('Alergias / Restricciones: ${client.allergies}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.error, fontWeight: FontWeight.w600))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (client.preferences != null && client.preferences!.isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.tertiaryContainer.withOpacity(0.3), borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              children: [
                                const Icon(Icons.spa_outlined, color: AppColors.tertiary, size: 20),
                                const SizedBox(width: 8),
                                Expanded(child: Text('Preferencias holísticas: ${client.preferences}', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.tertiary, fontWeight: FontWeight.w600))),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        if (client.notes != null && client.notes!.isNotEmpty) ...[
                          Text('Notas de la ficha:', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                          const SizedBox(height: 4),
                          Text(client.notes!, style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textPrimary)),
                          const SizedBox(height: 20),
                        ],

                        // History of Appointments
                        Text('HISTORIAL DE RESERVACIONES', style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                        const SizedBox(height: 8),
                        if (clientAppointments.isEmpty)
                          Text('No registra citas previas en el sistema.', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textMuted))
                        else
                          ...clientAppointments.map((apt) => Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: AppColors.surfaceContainerLow, borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(apt.serviceName, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600)),
                                    Text('${DateFormat('dd/MM/yyyy').format(apt.date)} a las ${apt.time} con ${apt.workerName}', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                                  ],
                                ),
                                StatusBadge(label: apt.status),
                              ],
                            ),
                          )),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cerrar')),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Nueva Cita para esta clienta'),
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        AppointmentModals.showNewAppointmentDialog(context, spaData, preselectedClient: client);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final query = _searchController.text.trim().toLowerCase();

    final filteredClients = spaData.clients.where((c) {
      if (query.isNotEmpty) {
        final matches = c.name.toLowerCase().contains(query) ||
            c.email.toLowerCase().contains(query) ||
            c.phone.contains(query);
        if (!matches) return false;
      }
      if (_selectedStatusFilter != 'Todas') {
        if (c.status.toLowerCase() != _selectedStatusFilter.toLowerCase()) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        AppHeader(
          title: 'Clientes',
          subtitle: 'Expedientes clínicos, preferencias de aromaterapia y registro de visitas',
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
              label: const Text('Nueva Clienta'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => _showNewClientDialog(context, spaData),
            ),
          ],
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                // Search and Filters
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _searchController,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            hintText: 'Buscar por nombre, correo o teléfono...',
                            prefixIcon: Icon(Icons.search, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Wrap(
                        spacing: 8,
                        children: ['Todas', 'Activa', 'Inactiva'].map((status) {
                          final isSel = _selectedStatusFilter.toLowerCase() == status.toLowerCase();
                          return ChoiceChip(
                            label: Text(status),
                            selected: isSel,
                            selectedColor: AppColors.primary,
                            labelStyle: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              color: isSel ? Colors.white : AppColors.textPrimary,
                            ),
                            onSelected: (s) {
                              if (s) setState(() => _selectedStatusFilter = status);
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Clients Table
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: filteredClients.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final client = filteredClients[index];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        child: Row(
                          children: [
                            CircleAvatar(radius: 20, backgroundImage: NetworkImage(client.avatarUrl)),
                            const SizedBox(width: 14),
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(client.name, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700)),
                                  Text('${client.phone} • ${client.email}', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${client.totalVisits} visitas registradas', style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                  Text('Última: ${DateFormat('dd/MM/yyyy').format(client.lastVisit)}', style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted)),
                                ],
                              ),
                            ),
                            SizedBox(width: 90, child: Center(child: StatusBadge(label: client.status))),
                            const SizedBox(width: 16),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.folder_open_outlined, size: 16),
                                  label: const Text('Ver Ficha'),
                                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
                                  onPressed: () => _showClientDossier(context, client, spaData),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: 'Editar Ficha',
                                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSecondary),
                                  onPressed: () => _showNewClientDialog(context, spaData, clientToEdit: client),
                                ),
                                IconButton(
                                  tooltip: 'Agendar Cita Rápida',
                                  icon: const Icon(Icons.calendar_month, size: 18, color: AppColors.primary),
                                  onPressed: () => AppointmentModals.showNewAppointmentDialog(context, spaData, preselectedClient: client),
                                ),
                              ],
                            ),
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
    );
  }
}
