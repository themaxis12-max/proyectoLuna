import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/appointment_model.dart';
import '../../models/schedule_request_model.dart';
import '../../services/auth_service.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/worker_page_header.dart';

const _text = Color(0xFF1B2430);
const _textSoft = Color(0xFF5B6472);
const _fieldFill = Color(0xFFF7F6FB);
const _fieldBorder = Color(0xFFE6CDD3);

TextStyle _sans(
  double size, {
  Color color = _text,
  FontWeight weight = FontWeight.w400,
}) => GoogleFonts.plusJakartaSans(
  fontSize: size,
  color: color,
  fontWeight: weight,
);

/// Solicitar horario fuera (diseño Stitch): formulario compacto de permisos,
/// pausas médicas o bloqueos extraordinarios.
class WorkerRequestScreen extends StatefulWidget {
  const WorkerRequestScreen({super.key, this.onNavigateTab});

  final ValueChanged<int>? onNavigateTab;

  @override
  State<WorkerRequestScreen> createState() => _WorkerRequestScreenState();
}

class _WorkerRequestScreenState extends State<WorkerRequestScreen> {
  static const _reasons = [
    'Permiso Personal / Trámites',
    'Pausa Médica / Control',
    'Capacitación Externa',
    'Bloqueo Extraordinario',
  ];

  late DateTime _date;
  String _reason = _reasons.first;
  final _slotController = TextEditingController();
  final _commentController = TextEditingController();
  final _dateController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _setDate(_tomorrow());
  }

  void _setDate(DateTime d) {
    _date = d;
    _dateController.text = DateFormat('dd/MM/yyyy').format(d);
  }

  DateTime _tomorrow() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1);
  }

  @override
  void dispose() {
    _slotController.dispose();
    _commentController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  void _reset() {
    setState(() {
      _setDate(_tomorrow());
      _reason = _reasons.first;
      _slotController.clear();
      _commentController.clear();
    });
  }

  /// Citas propias que caen dentro de la franja pedida (o todo el día si la
  /// franja aún no se escribe).
  List<AppointmentModel> _conflicts(SpaDataService spaData, String worker) =>
      spaData.appointmentsInSlot(
        workerName: worker,
        date: _date,
        timeSlot: _slotController.text,
      );

  void _snack(String message, {Color? color}) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  void _submit(SpaDataService spaData, AuthService auth) {
    final slot = _slotController.text.trim();
    final comment = _commentController.text.trim();
    if (slot.isEmpty) {
      _snack('Indica la franja horaria (ej. 14:00 a 17:00).');
      return;
    }
    if (SpaDataService.parseTimeRange(slot) == null) {
      _snack(
        'La franja debe tener hora de inicio y término, ej. 14:00 a 17:00.',
      );
      return;
    }
    if (comment.isEmpty) {
      _snack('Agrega un comentario o justificación para recepción.');
      return;
    }

    final user = auth.currentUser;
    final workerName = user?.name ?? 'Martín Vega';
    final conflicts = _conflicts(spaData, workerName);
    final conflict = conflicts.isEmpty ? null : conflicts.first;
    // La ficha de trabajador local enlaza la solicitud (id, foto y cargo).
    final worker = spaData.workers
        .where((w) => w.name == workerName)
        .firstOrNull;

    spaData.createScheduleRequest(
      ScheduleRequestModel(
        id: 'req-${DateTime.now().millisecondsSinceEpoch}',
        workerId: worker?.id ?? user?.id ?? '',
        workerName: workerName,
        workerAvatar:
            worker?.avatarUrl ??
            user?.avatarUrl ??
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
        workerRole:
            worker?.roleName ?? user?.specialty ?? 'Especialista Luna Spa',
        requestDate: _date,
        timeSlot: slot,
        reasonCategory: _reason,
        justification: comment,
        status: 'Pendiente',
        hasConflict: conflict != null,
        conflictingAppointmentId: conflict?.id,
        conflictingClientName: conflict?.clientName,
        conflictingServiceName: conflict == null
            ? null
            : '${conflict.serviceName} (${conflict.time})',
      ),
    );

    _reset();
    _snack(
      conflict != null
          ? 'Solicitud enviada a Dirección. Se detectó conflicto y requerirá reasignación.'
          : 'Solicitud enviada exitosamente a Dirección.',
      color: conflict != null ? const Color(0xFF855A00) : AppColors.tertiary,
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 180)),
    );
    if (picked != null) setState(() => _setDate(picked));
  }

  InputDecoration _decoration({String? hint, Widget? suffix}) =>
      InputDecoration(
        hintText: hint,
        hintStyle: _sans(12, color: const Color(0xFFA3A8B3)),
        isDense: true,
        filled: true,
        fillColor: _fieldFill,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: _fieldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.2),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: _fieldBorder),
        ),
      );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Text(text, style: _sans(9, weight: FontWeight.w600)),
  );

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final spaData = context.watch<SpaDataService>();
    final workerName = auth.currentUser?.name ?? 'Martín Vega';
    final hasConflict = _conflicts(spaData, workerName).isNotEmpty;
    final myRequests = spaData.scheduleRequests
        .where((r) => r.workerName == workerName)
        .toList();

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
                    eyebrow: 'Gestión de disponibilidad',
                    title: 'Solicitar Horario Fuera',
                    subtitle:
                        'Registra peticiones de permisos, pausas médicas o bloqueos extraordinarios.',
                    onBack: () => widget.onNavigateTab?.call(0),
                  ),
                  const SizedBox(height: 18),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildForm(spaData, auth, hasConflict),
                          if (myRequests.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            _buildHistory(myRequests),
                          ],
                        ],
                      ),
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

  Widget _buildForm(SpaDataService spaData, AuthService auth, bool conflict) {
    return HoverCard(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
      radius: 10,
      border: Border.all(color: const Color(0xFFE6EBF2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _label('Motivo del horario fuera'),
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            style: _sans(12),
            icon: const Icon(Icons.keyboard_arrow_down, size: 18),
            decoration: _decoration(),
            items: [
              for (final r in _reasons)
                DropdownMenuItem(value: r, child: Text(r)),
            ],
            onChanged: (v) => setState(() => _reason = v ?? _reason),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('Fecha'),
                    MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: _pickDate,
                        child: AbsorbPointer(
                          child: TextField(
                            controller: _dateController,
                            readOnly: true,
                            style: _sans(12),
                            decoration: _decoration(
                              suffix: const Icon(
                                Icons.calendar_today_outlined,
                                size: 15,
                                color: _text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('Franja Horaria'),
                    TextField(
                      controller: _slotController,
                      // Recalcula el aviso de choque con citas al escribir.
                      onChanged: (_) => setState(() {}),
                      style: _sans(12),
                      decoration: _decoration(hint: 'Ej. 14:00 a 17:00'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _label('Comentario o Justificación'),
          TextField(
            controller: _commentController,
            maxLines: 3,
            style: _sans(12),
            decoration: _decoration(
              hint:
                  'Detalla el requerimiento para la coordinación de recepción...',
            ),
          ),
          if (conflict) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6DD),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFFFE7A3)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 15,
                    color: Color(0xFF855A00),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Tienes citas agendadas en esta fecha. Dirección evaluará '
                      'reasignarlas a otro especialista.',
                      style: _sans(
                        9.5,
                        color: const Color(0xFF533800),
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              _OutlineButton(label: 'Cancelar', onTap: _reset),
              const SizedBox(width: 8),
              WorkerPrimaryButton(
                icon: Icons.send_outlined,
                label: 'Enviar Solicitud',
                bold: true,
                onTap: () => _submit(spaData, auth),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHistory(List<ScheduleRequestModel> requests) {
    return HoverCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      radius: 10,
      border: Border.all(color: const Color(0xFFE6EBF2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Mis solicitudes',
            style: GoogleFonts.playfairDisplay(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _text,
            ),
          ),
          const SizedBox(height: 10),
          for (final req in requests)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F8FC),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${DateFormat('dd/MM/yyyy').format(req.requestDate)} • ${req.timeSlot}',
                          style: _sans(10.5, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          req.reasonCategory,
                          style: _sans(
                            9.5,
                            color: AppColors.primary,
                            weight: FontWeight.w600,
                          ),
                        ),
                        if (req.justification.isNotEmpty)
                          Text(
                            req.justification,
                            style: _sans(9.5, color: _textSoft),
                          ),
                        if (req.reassignedWorkerName != null)
                          Text(
                            'Cita reasignada a: ${req.reassignedWorkerName}',
                            style: _sans(
                              9.5,
                              color: AppColors.tertiary,
                              weight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusBadge(label: req.status),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _OutlineButton extends StatefulWidget {
  const _OutlineButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_OutlineButton> createState() => _OutlineButtonState();
}

class _OutlineButtonState extends State<_OutlineButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _hover ? const Color(0xFFF4F7FB) : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _text.withValues(alpha: 0.7)),
          ),
          child: Text(widget.label, style: _sans(11.5)),
        ),
      ),
    );
  }
}
