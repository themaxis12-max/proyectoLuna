import '../../core/theme/readable.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../models/schedule_request_model.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';

/// Paleta del diseño Stitch aprobado ("Solicitudes de Horario - Revisión y
/// Conflictos").
abstract final class _P {
  static const bg = Color(0xFFFAF7F6);
  static const card = Colors.white;
  static const cardBorder = Color(0xFFEAE2E1);
  static const low = Color(0xFFEDF4FF);
  static const container = Color(0xFFE3EFFF);
  static const primary = Color(0xFF8B4850);
  static const accent = Color(0xFF8D4A52);
  static const navy = Color(0xFF2D3A47);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
  static const outlineVariant = Color(0xFFD7C1C2);
  static const green = Color(0xFF047857);
  static const greenBg = Color(0xFFECFDF5);
  static const greenBorder = Color(0xFFA7F3D0);
  static const red = Color(0xFFB91C1C);
  static const redBg = Color(0xFFFEF2F2);
  static const redBorder = Color(0xFFFECACA);
  static const amber = Color(0xFF92400E);
  static const amberBg = Color(0xFFFFFBEB);
  static const amberBorder = Color(0xFFFDE68A);
}

TextStyle _sans(
  double size, {
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  FontStyle? style,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  fontStyle: style,
);

TextStyle _caption({
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w600,
  FontStyle? style,
}) => _sans(10, color: color, weight: weight, spacing: 0.4, style: style);

String _day(DateTime d) {
  final wd = capFirst(DateFormat('EEE', 'es_ES').format(d).replaceAll('.', ''));
  final mo = capFirst(DateFormat('MMM', 'es_ES').format(d).replaceAll('.', ''));
  return '$wd ${d.day} $mo, ${d.year}';
}

String _periodDate(ScheduleRequestModel r) =>
    r.dayCount > 1 ? '${_day(r.requestDate)} - ${_day(r.lastDay)}' : _day(r.requestDate);

String _periodTime(ScheduleRequestModel r) {
  final range = SpaDataService.parseTimeRange(r.timeSlot);
  if (range == null) return 'Jornada Completa';
  final mins = range.$2 - range.$1;
  final dur = mins % 60 == 0 ? '${mins ~/ 60}h' : '${mins ~/ 60}h ${mins % 60}m';
  return '${formatHm(range.$1)} - ${formatHm(range.$2)} hrs ($dur)';
}

class ScheduleRequestsScreen extends StatefulWidget {
  const ScheduleRequestsScreen({super.key});

  @override
  State<ScheduleRequestsScreen> createState() => _ScheduleRequestsScreenState();
}

class _ScheduleRequestsScreenState extends State<ScheduleRequestsScreen> {
  String _filter = 'Pendiente';
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _snack(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  InputDecoration _input(String hint, {Color fill = _P.low}) => InputDecoration(
    hintText: hint,
    hintStyle: _sans(13),
    isDense: true,
    filled: true,
    fillColor: fill,
    hoverColor: Colors.transparent,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: _P.outlineVariant.withValues(alpha: 0.3)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: _P.outlineVariant.withValues(alpha: 0.3)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: _P.navy),
    ),
  );

  // ---- Acciones -----------------------------------------------------------

  /// Especialistas activas, distintas de quien pide el permiso, cuya jornada
  /// cubre cada cita afectada y que están libres para todas ellas.
  List<WorkerModel> _alternatives(
    SpaDataService spa,
    ScheduleRequestModel req,
    List<AppointmentModel> conflicts,
  ) => spa.workers.where((w) {
    if (w.name == req.workerName || !w.isActive) return false;
    // Si la jornada no se entiende no se descarta (igual que al agendar).
    final hours = SpaDataService.parseTimeRange(w.workingHours);
    bool withinHours(AppointmentModel c) {
      final start = SpaDataService.parseMinutes(c.time);
      if (hours == null || start == null) return true;
      return start >= hours.$1 && start + c.durationMinutes <= hours.$2;
    }

    // Debe estar autorizada para el servicio, con la misma regla que el
    // formulario de citas (la base rechaza a quien no lo está).
    bool canDo(AppointmentModel c) =>
        w.specialties.contains(c.serviceName) ||
        w.specialties.contains(c.serviceCategory);

    return conflicts.every(
      (c) =>
          canDo(c) &&
          withinHours(c) &&
          spa.findScheduleConflict(
                date: c.date,
                time: c.time,
                durationMinutes: c.durationMinutes,
                workerName: w.name,
                ignoreId: c.id,
              ) ==
              null &&
          spa.findApprovedLeave(
                date: c.date,
                time: c.time,
                durationMinutes: c.durationMinutes,
                workerName: w.name,
              ) ==
              null,
    );
  }).toList();

  void _openConflictModal(SpaDataService spa, ScheduleRequestModel req) {
    final conflicts = spa.leaveConflicts(req);
    final options = _alternatives(spa, req, conflicts);
    String? chosen = options.isEmpty ? null : options.first.name;
    final noteCtrl = TextEditingController();
    final slotLabel = conflicts.isEmpty ? '' : conflicts.first.time;

    showDialog<void>(
      context: context,
      barrierColor: _P.text.withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Dialog(
          backgroundColor: _P.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: _P.outlineVariant.withValues(alpha: 0.3)),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 512),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 20,
                                  color: _P.navy,
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    'Resolver Conflicto de Horario',
                                    style: _sans(
                                      16,
                                      color: _P.text,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text.rich(
                              TextSpan(
                                text: 'Solicitud de ',
                                style: _caption(),
                                children: [
                                  TextSpan(
                                    text: req.workerName,
                                    style: _caption(color: _P.text),
                                  ),
                                  const TextSpan(text: ' • '),
                                  TextSpan(
                                    text:
                                        '${_periodDate(req)}, ${_periodTime(req)}',
                                    style: _caption(
                                      color: _P.primary,
                                      weight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        color: _P.textVariant,
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    color: _P.outlineVariant.withValues(alpha: 0.2),
                  ),
                  const SizedBox(height: 16),
                  for (final c in conflicts)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _P.low,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _P.outlineVariant.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'CITA AFECTADA POR PERMISO',
                                  style: _caption(),
                                ),
                              ),
                              _chip(
                                'Requiere Reasignación',
                                _P.red,
                                _P.redBg,
                                _P.redBorder,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      c.clientName,
                                      style: _sans(
                                        14,
                                        color: _P.text,
                                        weight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(c.serviceName, style: _caption()),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${c.time} hrs',
                                    style: _sans(
                                      14,
                                      color: _P.navy,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'Duración: ${c.durationMinutes} min',
                                    style: _caption(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text('ESPECIALISTA ALTERNATIVO DISPONIBLE', style: _caption()),
                  const SizedBox(height: 8),
                  if (options.isEmpty)
                    Text(
                      'No hay especialistas activos libres para estas citas. '
                      'Puedes aprobar el permiso y dejarlas "por reasignar" '
                      'para asignarles especialista después.',
                      style: _sans(13, color: _P.red),
                    ),
                  for (final w in options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setModal(() => chosen = w.name),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: _P.low.withValues(
                              alpha: chosen == w.name ? 0.7 : 0.4,
                            ),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: chosen == w.name
                                  ? _P.navy.withValues(alpha: 0.4)
                                  : _P.outlineVariant.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                chosen == w.name
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                size: 16,
                                color: _P.navy,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      w.name,
                                      style: _sans(
                                        13,
                                        color: _P.text,
                                        weight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      w.roleName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _caption(),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _chip(
                                'Disponible $slotLabel'.trim(),
                                _P.green,
                                _P.greenBg,
                                _P.greenBorder,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 4),
                  Text(
                    'Observación administrativa para el expediente:',
                    style: _caption(weight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: noteCtrl,
                    style: _sans(13, color: _P.text),
                    decoration: _input(
                      'Ej. Cita reasignada de mutuo acuerdo con la especialista',
                      fill: _P.card,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(
                    height: 1,
                    color: _P.outlineVariant.withValues(alpha: 0.2),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(
                          'Cancelar',
                          style: _sans(11, weight: FontWeight.w500),
                        ),
                      ),
                      // Sin sustituta: el permiso se aprueba y las citas
                      // quedan marcadas para reasignarlas después.
                      _Button(
                        icon: Icons.person_search_outlined,
                        label: 'Aprobar sin sustituta',
                        outlined: true,
                        onTap: () {
                          final note = noteCtrl.text.trim();
                          final rejected = spa.approveScheduleRequest(
                            req.id,
                            adminResponse: note.isEmpty
                                ? 'Autorizado por Dirección. Las citas quedan por reasignar.'
                                : note,
                          );
                          Navigator.of(ctx).pop();
                          _snack(
                            rejected ??
                                'Solicitud aprobada. ${conflicts.length} cita(s) '
                                    'quedaron por reasignar (aparecen en Inicio).',
                          );
                        },
                      ),
                      _Button(
                        icon: Icons.check_circle_outline,
                        label: 'Confirmar reasignación y aprobar',
                        onTap: chosen == null
                            ? null
                            : () {
                                final note = noteCtrl.text.trim();
                                final rejected = spa.approveScheduleRequest(
                                  req.id,
                                  reassignedWorkerName: chosen,
                                  adminResponse: note.isEmpty
                                      ? 'Autorizado por Dirección. Turno cubierto por la especialista $chosen.'
                                      : note,
                                );
                                Navigator.of(ctx).pop();
                                _snack(
                                  rejected ??
                                      'Solicitud aprobada y citas reasignadas a $chosen.',
                                );
                              },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// El rechazo exige una nota para el trabajador (su historial la muestra
  /// como "Nota de respuesta administrativa").
  void _openRejectDialog(SpaDataService spa, ScheduleRequestModel req) {
    final ctrl = TextEditingController();
    showDialog<void>(
      context: context,
      barrierColor: _P.text.withValues(alpha: 0.4),
      builder: (ctx) => Dialog(
        backgroundColor: _P.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Rechazar solicitud',
                  style: _sans(16, color: _P.text, weight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  '${req.workerName} • ${_periodDate(req)}',
                  style: _caption(),
                ),
                const SizedBox(height: 14),
                Text(
                  'Nota de respuesta para la especialista:',
                  style: _caption(weight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                TextField(
                  controller: ctrl,
                  maxLines: 3,
                  style: _sans(13, color: _P.text),
                  decoration: _input(
                    'Explica el motivo del rechazo...',
                    fill: _P.card,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: Text(
                        'Cancelar',
                        style: _sans(11, weight: FontWeight.w500),
                      ),
                    ),
                    _Button(
                      icon: Icons.block,
                      label: 'Rechazar solicitud',
                      onTap: () {
                        final note = ctrl.text.trim();
                        if (note.isEmpty) {
                          _snack('Escribe la nota de respuesta para la especialista.');
                          return;
                        }
                        spa.rejectScheduleRequest(req.id, adminResponse: note);
                        Navigator.of(ctx).pop();
                        _snack('Solicitud rechazada.');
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

  void _saveNote(SpaDataService spa) {
    final note = _noteController.text.trim();
    if (note.isEmpty) return;
    spa.addAdminNote(note);
    _noteController.clear();
  }

  // ---- Construcción -------------------------------------------------------

  Widget _chip(String text, Color fg, Color bg, Color border, {IconData? icon}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _caption(color: fg),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final spa = context.watch<SpaDataService>();
    final all = spa.scheduleRequests;
    int count(String s) => all.where((r) => r.status == s).length;
    final pending = count('Pendiente');
    final tabs = [
      ('Pendiente', 'Pendientes ($pending)'),
      ('Aprobada', 'Aprobadas (${count('Aprobada')})'),
      ('Rechazada', 'Rechazadas (${count('Rechazada')})'),
    ];
    final rows = all.where((r) => r.status == _filter).toList();
    final notes = spa.adminNotes;

    return Container(
      color: _P.bg,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      children: [
                        Text(
                          'Solicitudes de Horario',
                          style: _sans(
                            15,
                            color: _P.text,
                            weight: FontWeight.w600,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _P.primary,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '$pending ${pending == 1 ? 'pendiente' : 'pendientes'}',
                            style: _caption(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: _P.low,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _P.outlineVariant.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Wrap(
                        children: [
                          for (final t in tabs)
                            InkWell(
                              borderRadius: BorderRadius.circular(4),
                              onTap: () => setState(() => _filter = t.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: _filter == t.$1
                                    ? BoxDecoration(
                                        color: _P.primary,
                                        borderRadius: BorderRadius.circular(4),
                                      )
                                    : null,
                                child: Text(
                                  t.$2,
                                  style: _sans(
                                    11,
                                    spacing: 0.3,
                                    color: _filter == t.$1
                                        ? Colors.white
                                        : _P.textVariant,
                                    weight: _filter == t.$1
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Divider(
                  height: 1,
                  color: _P.outlineVariant.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 14),
                _table(spa, rows),
                const SizedBox(height: 14),
                _notesPanel(spa, notes),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(SpaDataService spa, List<ScheduleRequestModel> rows) {
    const cols = [
      ('Especialista', 5),
      ('Período', 5),
      ('Motivo', 4),
      ('Conflicto con citas', 5),
      ('Estado', 3),
      ('Acciones', 5),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _P.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _P.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _P.low.withValues(alpha: 0.5),
              border: Border(
                bottom: BorderSide(
                  color: _P.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
            ),
            child: Row(
              children: [
                for (var i = 0; i < cols.length; i++)
                  Expanded(
                    flex: cols[i].$2,
                    child: Text(
                      cols[i].$1.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: i == cols.length - 1
                          ? TextAlign.right
                          : TextAlign.left,
                      style: _caption(),
                    ),
                  ),
              ],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                'No hay solicitudes en esta categoría.',
                textAlign: TextAlign.center,
                style: _sans(13),
              ),
            ),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: _P.outlineVariant.withValues(alpha: 0.2),
              ),
            _row(spa, rows[i]),
          ],
        ],
      ),
    );
  }

  Widget _row(SpaDataService spa, ScheduleRequestModel r) {
    final isPending = r.status == 'Pendiente';
    final conflicts = isPending
        ? spa.leaveConflicts(r)
        : const <AppointmentModel>[];

    final Widget conflictCell;
    if (r.reassignedWorkerName != null) {
      conflictCell = _chip(
        'Reasignada a ${r.reassignedWorkerName}',
        _P.green,
        _P.greenBg,
        _P.greenBorder,
        icon: Icons.swap_horiz,
      );
    } else if (conflicts.isNotEmpty) {
      final first = conflicts.first;
      conflictCell = _chip(
        conflicts.length == 1
            ? '${first.clientName} (${first.time} hrs)'
            : '${first.clientName} (${first.time} hrs) +${conflicts.length - 1}',
        _P.red,
        _P.redBg,
        _P.redBorder,
        icon: Icons.warning_amber_rounded,
      );
    } else {
      conflictCell = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_outline, size: 15, color: _P.green),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              'Sin citas asignadas',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _caption(color: _P.green, weight: FontWeight.w500),
            ),
          ),
        ],
      );
    }

    final statusChip = switch (r.status) {
      'Aprobada' => _chip('Aprobada', _P.green, _P.greenBg, _P.greenBorder),
      'Rechazada' => _chip('Rechazada', _P.red, _P.redBg, _P.redBorder),
      _ => _chip('Pendiente', _P.amber, _P.amberBg, _P.amberBorder),
    };

    final Widget actions;
    if (!isPending) {
      actions = Text(
        r.status == 'Rechazada'
            ? 'Rechazada'
            : r.reassignedWorkerName != null
            ? 'Resuelta localmente'
            : 'Aprobada',
        textAlign: TextAlign.right,
        style: _caption(weight: FontWeight.w500, style: FontStyle.italic),
      );
    } else {
      actions = Wrap(
        alignment: WrapAlignment.end,
        spacing: 6,
        runSpacing: 6,
        children: [
          _Button(
            label: 'Rechazar',
            outlined: true,
            onTap: () => _openRejectDialog(spa, r),
          ),
          if (conflicts.isNotEmpty)
            _Button(
              icon: Icons.swap_horiz,
              label: 'Resolver',
              onTap: () => _openConflictModal(spa, r),
            )
          else
            _Button(
              icon: Icons.check,
              label: 'Aprobar',
              onTap: () {
                final rejected = spa.approveScheduleRequest(
                  r.id,
                  adminResponse: 'Autorizado por Dirección.',
                );
                _snack(rejected ?? 'Solicitud aprobada sin conflictos.');
              },
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: _P.container,
                  child: Text(
                    initials(r.workerName),
                    style: _caption(color: _P.navy),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.workerName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(
                          13,
                          color: _P.text,
                          weight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        r.workerRole,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _caption(weight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _periodDate(r),
                  style: _sans(13, color: _P.text, weight: FontWeight.w500),
                ),
                Text(_periodTime(r), style: _caption(weight: FontWeight.w500)),
              ],
            ),
          ),
          Expanded(
            flex: 4,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Tooltip(
                message: r.justification,
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _P.container,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    r.reasonCategory,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _caption(color: _P.text, weight: FontWeight.w500),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Align(alignment: Alignment.centerLeft, child: conflictCell),
          ),
          Expanded(
            flex: 3,
            child: Align(alignment: Alignment.centerLeft, child: statusChip),
          ),
          Expanded(
            flex: 5,
            child: Align(alignment: Alignment.centerRight, child: actions),
          ),
        ],
      ),
    );
  }

  Widget _notesPanel(SpaDataService spa, List<String> notes) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _P.card,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _P.cardBorder),
    ),
    child: LayoutBuilder(
      builder: (context, box) {
        final info = Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _P.container,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.edit_note, size: 20, color: _P.navy),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Registro de Observaciones Administrativas',
                    style: _sans(14, color: _P.text, weight: FontWeight.w600),
                  ),
                  Text.rich(
                    TextSpan(
                      text: notes.isEmpty
                          ? 'Sin observaciones en esta sesión'
                          : 'Última observación de sesión: ',
                      style: _caption(weight: FontWeight.w500),
                      children: [
                        if (notes.isNotEmpty)
                          TextSpan(
                            text: notes.last,
                            style: _caption(color: _P.accent),
                          ),
                        if (notes.length > 1)
                          TextSpan(text: ' (${notes.length} notas en sesión)'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
        final entry = Row(
          children: [
            Expanded(
              child: TextField(
                controller: _noteController,
                onSubmitted: (_) => _saveNote(spa),
                style: _sans(13, color: _P.text),
                decoration: _input('Escribe nota administrativa...'),
              ),
            ),
            const SizedBox(width: 8),
            _Button(
              icon: Icons.save_outlined,
              label: 'Guardar Nota',
              onTap: () => _saveNote(spa),
            ),
          ],
        );
        if (box.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [info, const SizedBox(height: 16), entry],
          );
        }
        return Row(
          children: [
            Expanded(child: info),
            const SizedBox(width: 16),
            SizedBox(width: 512, child: entry),
          ],
        );
      },
    ),
  );
}

class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.onTap,
    this.icon,
    this.outlined = false,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = outlined ? _P.primary : Colors.white;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: outlined ? Colors.transparent : _P.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: outlined
              ? BorderSide(color: _P.primary.withValues(alpha: 0.4))
              : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: fg),
                  const SizedBox(width: 4),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      11,
                      color: fg,
                      weight: FontWeight.w500,
                      spacing: 0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
