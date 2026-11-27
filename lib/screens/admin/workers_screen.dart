import '../../core/theme/readable.dart';
import '../../core/utils/ids.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/worker_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';

/// Paleta del diseño Stitch aprobado ("Trabajadores - Equipo y Horarios").
abstract final class _P {
  static const bg = Color(0xFFFAF7F6);
  static const lowest = Colors.white;
  static const low = Color(0xFFEDF4FF);
  static const container = Color(0xFFE3EFFF);
  static const high = Color(0xFFDCEAFB);
  static const line = Color(0xFFEAE2E1);
  static const primary = Color(0xFF8B4850);
  static const secondaryContainer = Color(0xFFFDCED9);
  static const onSecondaryContainer = Color(0xFF79555F);
  static const tertiary = Color(0xFF55603C);
  static const tertiaryFixed = Color(0xFFDBE8BA);
  static const onTertiaryFixed = Color(0xFF151F03);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber300 = Color(0xFFFCD34D);
  static const amber900 = Color(0xFF78350F);
}

TextStyle _sans(
  double size, {
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
);

TextStyle _serif(double size) => GoogleFonts.playfairDisplay(
  fontSize: size,
  color: _P.text,
  fontWeight: FontWeight.w600,
);

TextStyle _caption({Color color = _P.textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);


class WorkersScreen extends StatefulWidget {
  const WorkersScreen({super.key});

  @override
  State<WorkersScreen> createState() => _WorkersScreenState();
}

class _WorkersScreenState extends State<WorkersScreen> {
  String _search = '';

  void _toast(String message, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? const Color(0xFFBA1A1A) : null,
        ),
      );

  /// Catálogo agrupado por categoría (servicios activos de la app, más los
  /// que el especialista ya tenga asignados).
  Map<String, List<String>> _catalog(SpaDataService spa, Set<String> extra) {
    final map = <String, List<String>>{};
    for (final s in spa.services.where((s) => s.isActive)) {
      map.putIfAbsent(s.category, () => []).add(s.name);
    }
    final known = map.values.expand((v) => v).toSet();
    final others = extra.where((e) => !known.contains(e)).toList();
    if (others.isNotEmpty) map['Otros'] = others;
    return map;
  }

  Widget _statusBadge(bool active) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(
      color: active ? _P.tertiaryFixed : _P.amber100,
      borderRadius: BorderRadius.circular(99),
      border: active ? null : Border.all(color: _P.amber300),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 4,
          backgroundColor: active ? _P.tertiary : const Color(0xFFF59E0B),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            active ? 'Activo' : 'En pausa',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _sans(
              11,
              color: active ? _P.onTertiaryFixed : _P.amber900,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _initial(String name, double size, double font) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: _P.primary.withValues(alpha: 0.1),
      shape: BoxShape.circle,
      border: Border.all(color: _P.primary.withValues(alpha: 0.2)),
    ),
    child: Text(
      name.isEmpty ? '?' : name[0].toUpperCase(),
      style: _sans(font, color: _P.primary, weight: FontWeight.w600),
    ),
  );

  Widget _button(
    String label,
    VoidCallback onTap, {
    bool primary = true,
    IconData? icon,
  }) => Material(
    color: primary ? _P.primary : Colors.transparent,
    borderRadius: BorderRadius.circular(8),
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: _sans(
                  12,
                  color: primary ? Colors.white : _P.text,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _dialogShell({
    required IconData icon,
    required String title,
    String? subtitle,
    required Widget body,
    required List<Widget> footer,
    double maxWidth = 560,
  }) => Dialog(
    backgroundColor: _P.lowest,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    clipBehavior: Clip.antiAlias,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 720),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _P.line)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 22, color: _P.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: _serif(18)),
                      if (subtitle != null) Text(subtitle, style: _caption()),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  color: _P.textVariant,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: body,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _P.line)),
            ),
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: footer,
            ),
          ),
        ],
      ),
    ),
  );

  /// Lista de servicios con casillas, agrupada por categoría.
  Widget _checklist(
    Map<String, List<String>> catalog,
    Set<String> selected,
    String filter,
    StateSetter setModal,
  ) {
    final q = normalize(filter.trim());
    final groups = <Widget>[];
    catalog.forEach((category, services) {
      final visible = services
          .where((s) => q.isEmpty || normalize(s).contains(q))
          .toList();
      if (visible.isEmpty) return;
      groups.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 2),
          child: Text(category.toUpperCase(), style: _caption(color: _P.primary)),
        ),
      );
      for (final s in visible) {
        groups.add(
          InkWell(
            onTap: () => setModal(
              () => selected.contains(s) ? selected.remove(s) : selected.add(s),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Icon(
                    selected.contains(s)
                        ? Icons.check_box
                        : Icons.check_box_outline_blank,
                    size: 18,
                    color: selected.contains(s) ? _P.primary : _P.textVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(s, style: _sans(13, color: _P.text))),
                ],
              ),
            ),
          ),
        );
      }
    });
    return Container(
      constraints: const BoxConstraints(maxHeight: 220),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: _P.low.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _P.line),
      ),
      child: groups.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(12),
              child: Text('No hay servicios que coincidan.', style: _sans(13)),
            )
          : ListView(shrinkWrap: true, children: groups),
    );
  }

  Widget _link(String label, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Text(
        label,
        style: _sans(11, color: _P.primary, weight: FontWeight.w600),
      ),
    ),
  );

  InputDecoration _deco(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: _sans(13),
    isDense: true,
    filled: true,
    fillColor: _P.low,
    hoverColor: Colors.transparent,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: _P.primary),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(text, style: _sans(11, weight: FontWeight.w600, spacing: 0.3)),
  );

  // ---- Diálogos -----------------------------------------------------------

  void _openForm(SpaDataService spa, {WorkerModel? editing}) {
    final name = TextEditingController(text: editing?.name ?? '');
    final role = TextEditingController(text: editing?.roleName ?? '');
    final schedule = TextEditingController(
      text: editing?.workingHours ?? 'Mañana (09:00 - 15:00)',
    );
    final email = TextEditingController(text: editing?.email ?? '');
    final phone = TextEditingController(text: editing?.phone ?? '');
    var status = editing == null || editing.isActive ? 'Activo' : 'En pausa';
    final selected = {...?editing?.specialties};
    final catalog = _catalog(spa, selected);
    var filter = '';
    // Cuentas de acceso libres (o la que ya tiene esta ficha): una cuenta
    // solo puede vincularse a una especialista.
    String? profileId = editing?.profileId;
    final accounts = [
      for (final a in spa.staffAccounts)
        if (a.id == profileId || spa.workerForProfile(a.id) == null) a,
    ];

    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => _dialogShell(
          icon: Icons.badge_outlined,
          title: 'Ficha de Especialista',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label('Nombre Completo *'),
              TextField(
                controller: name,
                style: _sans(13, color: _P.text),
                decoration: _deco('Ej. Martín Vega'),
              ),
              const SizedBox(height: 12),
              _label('Especialidad *'),
              TextField(
                controller: role,
                style: _sans(13, color: _P.text),
                decoration: _deco('Ej. Masajista y fisioterapia'),
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label('Correo'),
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          style: _sans(13, color: _P.text),
                          decoration: _deco('nombre@lunaspa.mx'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label('Teléfono'),
                        TextField(
                          controller: phone,
                          keyboardType: TextInputType.phone,
                          style: _sans(13, color: _P.text),
                          decoration: _deco('662 000 0000'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (spa.isConnected) ...[
                const SizedBox(height: 12),
                _label('Cuenta de acceso'),
                DropdownButtonFormField<String?>(
                  initialValue: profileId,
                  isExpanded: true,
                  decoration: _deco(''),
                  style: _sans(13, color: _P.text),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Sin cuenta (no inicia sesión)'),
                    ),
                    for (final a in accounts)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(
                          a.active ? a.name : '${a.name} (cuenta inactiva)',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setModal(() => profileId = v),
                ),
                const SizedBox(height: 4),
                Text(
                  'Con la cuenta vinculada, la especialista ve su agenda al '
                  'iniciar sesión. Para una cuenta nueva, guarda la ficha y '
                  'usa "Crear cuenta de acceso" en el menú ⋮ de la tarjeta.',
                  style: _caption(),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label('Jornada / Horario'),
                        TextField(
                          controller: schedule,
                          style: _sans(13, color: _P.text),
                          decoration: _deco('Ej. Mañana (09:00 - 15:00)'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _label('Estado del Profesional'),
                        DropdownButtonFormField<String>(
                          initialValue: status,
                          isExpanded: true,
                          decoration: _deco(''),
                          style: _sans(13, color: _P.text),
                          items: const [
                            DropdownMenuItem(
                              value: 'Activo',
                              child: Text('Activo'),
                            ),
                            DropdownMenuItem(
                              value: 'En pausa',
                              child: Text('En pausa'),
                            ),
                          ],
                          onChanged: (v) => status = v ?? status,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _label('Servicios Autorizados')),
                  Text('${selected.length} seleccionados', style: _caption()),
                ],
              ),
              TextField(
                onChanged: (v) => setModal(() => filter = v),
                style: _sans(13, color: _P.text),
                decoration: _deco('Filtrar servicios por nombre...'),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _link('Seleccionar filtrados', () {
                    final q = normalize(filter.trim());
                    setModal(
                      () => selected.addAll(
                        catalog.values
                            .expand((v) => v)
                            .where((s) => q.isEmpty || normalize(s).contains(q)),
                      ),
                    );
                  }),
                  const SizedBox(width: 8),
                  _link('Limpiar selección', () => setModal(selected.clear)),
                ],
              ),
              const SizedBox(height: 6),
              if (catalog.isEmpty)
                Text(
                  'Aún no hay servicios en el catálogo. Regístralos en '
                  'Servicios y luego autorízalos aquí.',
                  style: _caption(),
                )
              else
                _checklist(catalog, selected, filter, setModal),
            ],
          ),
          footer: [
            _button('Cancelar', () => Navigator.of(ctx).pop(), primary: false),
            _button('Guardar Especialista', () async {
              final n = name.text.trim();
              final r = role.text.trim();
              if (n.isEmpty || r.isEmpty) {
                _toast('Por favor completa los campos requeridos', error: true);
                return;
              }
              // Citas y solicitudes enlazan a la especialista por nombre.
              if (spa.workers.any(
                (w) =>
                    w.id != editing?.id &&
                    normalize(w.name.trim()) == normalize(n),
              )) {
                _toast(
                  'Ya existe una especialista llamada "$n". Usa otro nombre.',
                  error: true,
                );
                return;
              }
              // Como en el diseño: sin horario se asigna la jornada de mañana.
              final hours = schedule.text.trim().isEmpty
                  ? 'Mañana (09:00 - 15:00)'
                  : schedule.text.trim();
              if (parseTimeRange(hours) == null) {
                _toast(
                  'No se entiende el horario. Usa el formato 09:00 - 15:00',
                  error: true,
                );
                return;
              }
              // Pasar de Activo a En pausa: avisa de sus citas próximas.
              if (editing != null &&
                  editing.isActive &&
                  status == 'En pausa' &&
                  !await _confirmPause(spa, editing)) {
                return;
              }
              if (!ctx.mounted) return;
              if (editing == null) {
                spa.addWorker(
                  WorkerModel(
                    id: newId(),
                    name: n,
                    roleName: r,
                    email: email.text.trim(),
                    phone: phone.text.trim(),
                    profileId: profileId,
                    avatarUrl:
                        'https://images.unsplash.com/photo-1573497019940-1c28c88b4f3e?w=120',
                    status: status,
                    workingHours: hours,
                    specialties: selected.toList(),
                  ),
                );
              } else {
                spa.updateWorker(
                  editing.copyWith(
                    name: n,
                    roleName: r,
                    email: email.text.trim(),
                    phone: phone.text.trim(),
                    status: status,
                    workingHours: hours,
                    specialties: selected.toList(),
                    profileId: profileId,
                    clearProfile: profileId == null,
                  ),
                );
              }
              Navigator.of(ctx).pop();
              _toast(
                selected.isEmpty
                    ? 'Especialista guardado. Autorízale servicios para que pueda recibir citas.'
                    : editing == null
                    ? 'Especialista registrada con éxito'
                    : 'Especialista actualizado correctamente',
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openDetails(SpaDataService spa, WorkerModel w) {
    final active = w.isActive;
    final catalog = _catalog(spa, w.specialties.toSet());
    final groups = <Widget>[];
    catalog.forEach((category, services) {
      final mine = services.where(w.specialties.contains).toList();
      if (mine.isEmpty) return;
      groups.add(
        Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(
            '${category.toUpperCase()} (${mine.length})',
            style: _caption(color: _P.primary),
          ),
        ),
      );
      groups.add(
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final s in mine) _chip(s)],
        ),
      );
    });
    Widget info(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: _sans(11)),
          Text(
            value,
            style: _sans(13, color: _P.text, weight: FontWeight.w500),
          ),
        ],
      ),
    );

    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => _dialogShell(
        icon: Icons.account_box_outlined,
        title: 'Ficha Completa del Especialista',
        maxWidth: 520,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _initial(w.name, 48, 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.name,
                        style: _sans(15, color: _P.text, weight: FontWeight.w600),
                      ),
                      Text(w.roleName, style: _sans(13)),
                    ],
                  ),
                ),
                _statusBadge(active),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _P.low.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _P.line),
              ),
              child: Row(
                children: [
                  info(
                    'Jornada / Horario:',
                    w.workingHours.isEmpty ? 'No especificada' : w.workingHours,
                  ),
                  info(
                    'Total Servicios:',
                    '${w.specialties.length} autorizados',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Servicios Autorizados por Categoría',
              style: _sans(12, color: _P.text, weight: FontWeight.w600),
            ),
            if (groups.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Sin servicios registrados', style: _sans(13)),
              ),
            ...groups,
          ],
        ),
        footer: [_button('Cerrar', () => Navigator.of(ctx).pop())],
      ),
    );
  }

  void _openQuickServices(SpaDataService spa, WorkerModel w) {
    final selected = w.specialties.toSet();
    final catalog = _catalog(spa, selected);
    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => _dialogShell(
          icon: Icons.spa_outlined,
          title: 'Gestionar Servicios Autorizados',
          subtitle: '${w.name} — ${w.roleName}',
          maxWidth: 520,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${selected.length} seleccionados',
                      style: _sans(12, color: _P.text, weight: FontWeight.w600),
                    ),
                  ),
                  _link(
                    'Marcar todos',
                    () => setModal(
                      () => selected.addAll(catalog.values.expand((v) => v)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _link('Desmarcar todos', () => setModal(selected.clear)),
                ],
              ),
              const SizedBox(height: 8),
              if (catalog.isEmpty)
                Text(
                  'Aún no hay servicios en el catálogo. Regístralos en '
                  'Servicios y luego autorízalos aquí.',
                  style: _caption(),
                )
              else
                _checklist(catalog, selected, '', setModal),
            ],
          ),
          footer: [
            _button('Cancelar', () => Navigator.of(ctx).pop(), primary: false),
            _button('Guardar Autorizaciones', () {
              spa.updateWorker(w.copyWith(specialties: selected.toList()));
              Navigator.of(ctx).pop();
              _toast('Servicios autorizados actualizados');
            }),
          ],
        ),
      ),
    );
  }

  /// Crea el usuario y la contraseña con que la especialista inicia sesión.
  /// La cuenta se crea en el servidor de Supabase y queda vinculada a la
  /// ficha, así ve su agenda al entrar. Con [reset], solo le asigna una
  /// contraseña nueva a la cuenta que ya tiene (cuando la olvidó).
  void _openCreateAccount(
    SpaDataService spa,
    WorkerModel w, {
    bool reset = false,
  }) {
    final email = TextEditingController(text: w.email);
    final password = TextEditingController();
    final confirm = TextEditingController();
    var hidden = true;
    var saving = false;
    String? error;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          Future<void> submit() async {
            final mail = email.text.trim();
            final pass = password.text;
            final problem = switch (null) {
              _
                  when !reset &&
                      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail) =>
                'Escribe un correo válido.',
              _ when pass.length < 8 =>
                'La contraseña debe tener al menos 8 caracteres.',
              _ when pass != confirm.text => 'Las contraseñas no coinciden.',
              _ => null,
            };
            if (problem != null) {
              setModal(() => error = problem);
              return;
            }
            setModal(() {
              saving = true;
              error = null;
            });
            final result = reset
                ? await spa.resetStaffPassword(w, password: pass)
                : await spa.createStaffAccount(w, email: mail, password: pass);
            if (!ctx.mounted) return;
            if (result != null) {
              setModal(() {
                saving = false;
                error = reset
                    ? 'No se cambió la contraseña: $result'
                    : 'No se creó la cuenta: $result';
              });
              return;
            }
            Navigator.of(ctx).pop();
            _toast(
              reset
                  ? 'Contraseña restablecida. Entrégasela a ${w.name}; '
                        'podrá cambiarla desde "Cambiar contraseña".'
                  : 'Cuenta creada. ${w.name} ya puede iniciar sesión como '
                        'especialista con $mail.',
            );
          }

          return _dialogShell(
            icon: reset ? Icons.lock_reset_outlined : Icons.key_outlined,
            title: reset ? 'Restablecer contraseña' : 'Crear cuenta de acceso',
            subtitle: w.name,
            maxWidth: 460,
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  reset
                      ? 'La contraseña anterior deja de funcionar. Entrégale la '
                            'nueva en persona; podrá cambiarla desde "Cambiar '
                            'contraseña" al iniciar sesión.'
                      : 'Con este correo y contraseña la especialista inicia '
                            'sesión y ve su agenda. Entrégale la contraseña en '
                            'persona; podrá cambiarla desde "Cambiar '
                            'contraseña".',
                  style: _caption(),
                ),
                const SizedBox(height: 14),
                if (!reset) ...[
                  _label('Correo *'),
                  TextField(
                    controller: email,
                    enabled: !saving,
                    keyboardType: TextInputType.emailAddress,
                    style: _sans(13, color: _P.text),
                    decoration: _deco('nombre@lunaspa.mx'),
                  ),
                  const SizedBox(height: 12),
                ],
                _label(reset ? 'Contraseña nueva *' : 'Contraseña inicial *'),
                TextField(
                  controller: password,
                  enabled: !saving,
                  obscureText: hidden,
                  style: _sans(13, color: _P.text),
                  decoration: _deco('Mínimo 8 caracteres').copyWith(
                    suffixIcon: IconButton(
                      tooltip: hidden ? 'Mostrar' : 'Ocultar',
                      icon: Icon(
                        hidden ? Icons.visibility_outlined : Icons.visibility_off,
                        size: 18,
                      ),
                      onPressed: () => setModal(() => hidden = !hidden),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _label('Repetir contraseña *'),
                TextField(
                  controller: confirm,
                  enabled: !saving,
                  obscureText: hidden,
                  style: _sans(13, color: _P.text),
                  decoration: _deco(''),
                  onSubmitted: (_) => saving ? null : submit(),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    error!,
                    style: _sans(12, color: const Color(0xFFBA1A1A)),
                  ),
                ],
              ],
            ),
            footer: [
              _button(
                'Cancelar',
                saving ? () {} : () => Navigator.of(ctx).pop(),
                primary: false,
              ),
              _button(
                saving
                    ? 'Guardando…'
                    : reset
                    ? 'Restablecer'
                    : 'Crear cuenta',
                saving ? () {} : submit,
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      email.dispose();
      password.dispose();
      confirm.dispose();
    });
  }

  Future<void> _toggleStatus(SpaDataService spa, WorkerModel w) async {
    final next = w.isActive ? 'En pausa' : 'Activo';
    if (next == 'En pausa' && !await _confirmPause(spa, w)) return;
    spa.updateWorker(w.copyWith(status: next));
    _toast('${w.name} ahora está $next.');
  }

  /// Antes de pausar a una especialista avisa cuántas citas próximas tiene:
  /// siguen a su nombre y habrá que reasignarlas o reagendarlas. Devuelve si
  /// se confirma la pausa (sin citas próximas no pregunta).
  Future<bool> _confirmPause(SpaDataService spa, WorkerModel w) async {
    final upcoming = spa.upcomingFor(w.name);
    if (upcoming.isEmpty) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿Pausar a ${w.name}?', style: _serif(18)),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tiene ${upcoming.length} cita(s) próxima(s). Al pausarla '
                'siguen a su nombre: habrá que reasignarlas o reagendarlas.',
                style: _sans(13, color: _P.text),
              ),
              const SizedBox(height: 12),
              for (final a in upcoming.take(5))
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '• ${a.date.day}/${a.date.month} ${a.time} — '
                    '${a.clientName} (${a.serviceName})',
                    style: _sans(12, color: _P.textVariant),
                  ),
                ),
              if (upcoming.length > 5)
                Text(
                  'y ${upcoming.length - 5} más.',
                  style: _sans(12, color: _P.textVariant),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF92400E),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Pausar de todos modos'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  // ---- Construcción -------------------------------------------------------

  Widget _chip(String text, {bool more = false}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: more ? _P.secondaryContainer : _P.container,
      borderRadius: BorderRadius.circular(4),
      border: more ? null : Border.all(color: _P.high),
    ),
    child: Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: _sans(
        11,
        color: more ? _P.onSecondaryContainer : _P.text,
        weight: FontWeight.w500,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final spa = context.watch<SpaDataService>();
    final all = spa.workers;
    final activeCount = all.where((w) => w.isActive).length;
    // Sin distinguir tildes; también por servicios autorizados (diseño).
    final q = normalize(_search.trim());
    final rows = all
        .where(
          (w) =>
              q.isEmpty ||
              normalize(w.name).contains(q) ||
              normalize(w.roleName).contains(q) ||
              w.specialties.any((s) => normalize(s).contains(q)),
        )
        .toList();

    return Container(
      color: _P.bg,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 12,
                  runSpacing: 10,
                  children: [
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      children: [
                        Text('Equipo y Especialistas', style: _serif(18)),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _P.high,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '$activeCount activos',
                            style: _sans(11, weight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: 260,
                          height: 36,
                          child: TextField(
                            onChanged: (v) => setState(() => _search = v),
                            style: _sans(13, color: _P.text),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: _P.lowest,
                              hoverColor: Colors.transparent,
                              contentPadding: EdgeInsets.zero,
                              prefixIcon: const Icon(
                                Icons.search,
                                size: 18,
                                color: _P.textVariant,
                              ),
                              hintText: 'Buscar especialista o rol...',
                              hintStyle: _sans(13),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(color: _P.line),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                                borderSide: const BorderSide(color: _P.line),
                              ),
                            ),
                          ),
                        ),
                        _button(
                          '+ Registrar especialista',
                          () => _openForm(spa),
                          icon: Icons.person_add_alt,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: _P.line),
                const SizedBox(height: 14),
                _table(spa, rows),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(SpaDataService spa, List<WorkerModel> rows) {
    const cols = [
      ('Especialista', 6),
      ('Especialidad', 5),
      ('Jornada', 5),
      ('Servicios autorizados', 6),
      ('Estado', 3),
      ('Acciones', 2),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _P.lowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _P.line),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _P.low.withValues(alpha: 0.6),
              border: const Border(bottom: BorderSide(color: _P.line)),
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
                'No se encontraron especialistas con ese criterio.',
                style: _sans(13),
              ),
            ),
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const Divider(height: 1, color: _P.line),
            _row(spa, rows[r]),
          ],
        ],
      ),
    );
  }

  Widget _row(SpaDataService spa, WorkerModel w) {
    final active = w.isActive;
    final services = w.specialties;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            flex: 6,
            child: Row(
              children: [
                _initial(w.name, 36, 15),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        w.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _sans(15, color: _P.text, weight: FontWeight.w600),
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
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(w.roleName, style: _sans(13)),
            ),
          ),
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(w.workingHours, style: _sans(13, color: _P.text)),
            ),
          ),
          Expanded(
            flex: 6,
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in services.take(2)) _chip(s),
                  if (services.length > 2)
                    _chip('+${services.length - 2}', more: true),
                  if (services.isEmpty) Text('—', style: _sans(13)),
                ],
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _statusBadge(active),
            ),
          ),
          Expanded(
            flex: 2,
            child: Wrap(
              alignment: WrapAlignment.end,
              children: [
                Tooltip(
                  message: 'Editar especialista',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _openForm(spa, editing: w),
                    child: const Padding(
                      padding: EdgeInsets.all(5),
                      child: Icon(
                        Icons.edit_outlined,
                        size: 18,
                        color: _P.textVariant,
                      ),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Más opciones',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 230),
                  color: _P.lowest,
                  onSelected: (action) {
                    switch (action) {
                      case 'ver':
                        _openDetails(spa, w);
                      case 'editar':
                        _openForm(spa, editing: w);
                      case 'servicios':
                        _openQuickServices(spa, w);
                      case 'cuenta':
                        _openCreateAccount(spa, w);
                      case 'clave':
                        _openCreateAccount(spa, w, reset: true);
                      case 'estado':
                        _toggleStatus(spa, w);
                    }
                  },
                  itemBuilder: (_) => [
                    _menuItem('ver', Icons.visibility_outlined, 'Ver detalles'),
                    _menuItem('editar', Icons.edit_outlined, 'Editar especialista'),
                    _menuItem(
                      'servicios',
                      Icons.spa_outlined,
                      'Gestionar servicios autorizados',
                    ),
                    if (spa.isConnected && w.profileId == null)
                      _menuItem(
                        'cuenta',
                        Icons.key_outlined,
                        'Crear cuenta de acceso',
                      ),
                    if (spa.isConnected && w.profileId != null)
                      _menuItem(
                        'clave',
                        Icons.lock_reset_outlined,
                        'Restablecer contraseña',
                      ),
                    const PopupMenuDivider(),
                    _menuItem(
                      'estado',
                      active
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                      active ? 'Cambiar a En pausa' : 'Cambiar a Activo',
                      color: active ? const Color(0xFF92400E) : _P.tertiary,
                    ),
                  ],
                  child: const Padding(
                    padding: EdgeInsets.all(5),
                    child: Icon(
                      Icons.more_vert,
                      size: 18,
                      color: _P.textVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    IconData icon,
    String label, {
    Color? color,
  }) => PopupMenuItem(
    value: value,
    height: 38,
    child: Row(
      children: [
        Icon(icon, size: 16, color: color ?? _P.primary),
        const SizedBox(width: 10),
        Text(label, style: _sans(13, color: color ?? _P.text)),
      ],
    ),
  );
}
