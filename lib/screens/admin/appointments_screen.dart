import '../../core/theme/readable.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/modals/appointment_form_dialog.dart';
import '../../widgets/modals/appointment_modals.dart';

/// Paleta del diseño Stitch aprobado ("Gestión de Citas - Luna Spa").
abstract final class _P {
  static const surface = Color(0xFFF7F9FF);
  static const border = Color(0xFFEAE2E1);
  static const low = Color(0xFFEDF4FF);
  static const primary = Color(0xFF8B4850);
  static const tertiary = Color(0xFF55603C);
  static const tertiaryFixed = Color(0xFFDBE8BA);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
  static const amber100 = Color(0xFFFEF3C7);
  static const amber200 = Color(0xFFFDE68A);
  static const amber900 = Color(0xFF78350F);
  static const rose = Color(0xFFF7E9EB);
  static const roseBorder = Color(0xFFF2CED4);
}

TextStyle _sans(
  double size, {
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  TextDecoration? decoration,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  decoration: decoration,
);

TextStyle _caption({Color color = _P.textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);

String _shortDate(DateTime d) =>
    '${d.day} ${capFirst(DateFormat('MMM', 'es_ES').format(d).replaceAll('.', ''))}';

/// Categoría de pago del diseño: Sin anticipo, Anticipo registrado, Pago
/// parcial, Pagado (o Cancelado si la cita se anuló).
String paymentCategory(AppointmentModel a) {
  if (a.status == 'Cancelada') return 'Cancelado';
  if (a.amountPaid <= 0) return 'Sin anticipo';
  if (a.balanceDue <= 0) return 'Pagado';
  final pct = a.totalAmount <= 0 ? 0 : a.amountPaid / a.totalAmount;
  return pct >= 0.28 && pct <= 0.35 ? 'Anticipo registrado' : 'Pago parcial';
}

class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  String _search = '';
  String _status = 'todos';
  String _payment = 'todos';
  String _worker = 'todas';

  @override
  Widget build(BuildContext context) {
    final spa = context.watch<SpaDataService>();
    final all = spa.appointments.toList()
      ..sort((a, b) {
        final c = a.date.compareTo(b.date);
        return c != 0
            ? c
            : (SpaDataService.parseMinutes(a.time) ?? 0).compareTo(
                SpaDataService.parseMinutes(b.time) ?? 0,
              );
      });

    final confirmed = all
        .where((a) => a.status == 'Confirmada' || a.status == 'En curso')
        .length;
    final pending = all
        .where(
          (a) =>
              a.status == 'Pendiente' ||
              (a.balanceDue > 0 && a.status != 'Cancelada'),
        )
        .length;
    final pct = all.isEmpty ? 0 : (confirmed / all.length * 100).round();

    String range = 'Sin citas registradas';
    if (all.isNotEmpty) {
      final first = all.first.date, last = all.last.date;
      final month = capFirst(DateFormat('MMMM', 'es_ES').format(last));
      final sameMonth =
          first.month == last.month && first.year == last.year;
      range = sameMonth && first.day == last.day
          ? 'Jornada ${first.day} $month'
          : sameMonth
          ? 'Jornada ${first.day} - ${last.day} $month'
          : 'Jornada ${_shortDate(first)} - ${_shortDate(last)}';
    }

    final query = normalize(_search.trim());
    final rows = all.where((a) {
      if (_status != 'todos' && a.status != _status) return false;
      if (_payment != 'todos' && paymentCategory(a) != _payment) return false;
      if (_worker != 'todas' && a.workerName != _worker) return false;
      if (query.isEmpty) return true;
      return normalize(a.clientName).contains(query) ||
          normalize(a.clientPhone).contains(query) ||
          normalize(a.serviceName).contains(query) ||
          normalize(a.workerName).contains(query);
    }).toList();

    final workerNames = {
      ...spa.workers.map((w) => w.name),
      ...all.map((a) => a.workerName),
    }.toList();

    return Container(
      color: _P.surface,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(32, 20, 32, 32),
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gestión de citas',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: _P.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Registra, consulta y administra las citas del spa',
                          style: _sans(13),
                        ),
                      ],
                    ),
                    Material(
                      color: _P.primary,
                      borderRadius: BorderRadius.circular(8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => showAppointmentFormDialog(context, spa),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.add, size: 20, color: Colors.white),
                              const SizedBox(width: 8),
                              Text(
                                '+ Nueva cita',
                                style: _sans(
                                  12,
                                  color: Colors.white,
                                  weight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: _P.border),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, box) {
                    final cols = box.maxWidth >= 720 ? 3 : 1;
                    final w = (box.maxWidth - 16 * (cols - 1)) / cols;
                    final cards = [
                      _stat(
                        label: 'Total citas',
                        value: '${all.length}',
                        valueColor: _P.text,
                        side: Text('registradas', style: _caption()),
                        foot: range,
                        icon: Icons.event_note,
                        iconFg: _P.primary,
                        iconBg: _P.rose,
                        iconBorder: _P.roseBorder,
                      ),
                      _stat(
                        label: 'Confirmadas',
                        value: '$confirmed',
                        valueColor: _P.tertiary,
                        side: _tag(
                          '$pct% del total',
                          _P.tertiaryFixed,
                          const Color(0xFF283618),
                        ),
                        foot: 'Incluye sesiones activas',
                        icon: Icons.verified_outlined,
                        iconFg: const Color(0xFF283618),
                        iconBg: _P.tertiaryFixed,
                        iconBorder: _P.tertiaryFixed,
                      ),
                      _stat(
                        label: 'Pendientes',
                        value: '$pending',
                        valueColor: const Color(0xFFB45309),
                        side: _tag(
                          'Por confirmar / pago',
                          _P.amber100,
                          _P.amber900,
                        ),
                        foot: 'Requieren gestión en recepción',
                        icon: Icons.pending_actions,
                        iconFg: const Color(0xFFB45309),
                        iconBg: const Color(0xFFFFFBEB),
                        iconBorder: _P.amber200,
                      ),
                    ];
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final c in cards) SizedBox(width: w, child: c),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                _filters(workerNames, rows.length, all.length),
                const SizedBox(height: 20),
                _table(spa, rows),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tag(String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
    child: Text(text, style: _caption(color: fg)),
  );

  Widget _stat({
    required String label,
    required String value,
    required Color valueColor,
    required Widget side,
    required String foot,
    required IconData icon,
    required Color iconFg,
    required Color iconBg,
    required Color iconBorder,
  }) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _P.border),
      boxShadow: const [
        BoxShadow(color: Color(0x0A000000), blurRadius: 2, offset: Offset(0, 1)),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label.toUpperCase(), style: _caption()),
              const SizedBox(height: 4),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    value,
                    style: _sans(28, color: valueColor, weight: FontWeight.w700),
                  ),
                  side,
                ],
              ),
              const SizedBox(height: 4),
              Text(foot, style: _caption()),
            ],
          ),
        ),
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: iconBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: iconBorder),
          ),
          child: Icon(icon, size: 24, color: iconFg),
        ),
      ],
    ),
  );

  Widget _dropdown(
    String value,
    List<(String, String)> items,
    ValueChanged<String> onChanged,
    double width,
  ) => Container(
    width: width,
    height: 38,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: _P.low,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _P.border),
    ),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        icon: const Icon(Icons.expand_more, size: 18, color: _P.textVariant),
        style: _sans(13, color: _P.text),
        items: [
          for (final i in items)
            DropdownMenuItem(
              value: i.$1,
              child: Text(i.$2, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => onChanged(v ?? value),
      ),
    ),
  );

  Widget _filters(List<String> workers, int shown, int total) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _P.border),
    ),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 12,
      children: [
        SizedBox(
          width: 300,
          height: 38,
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            style: _sans(13, color: _P.text),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: _P.low,
              hoverColor: Colors.transparent,
              contentPadding: EdgeInsets.zero,
              prefixIcon: const Icon(
                Icons.search,
                size: 20,
                color: _P.textVariant,
              ),
              hintText:
                  'Buscar por cliente, teléfono, servicio o especialista...',
              hintStyle: _sans(13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _P.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: const BorderSide(color: _P.border),
              ),
            ),
          ),
        ),
        _dropdown(_status, const [
          ('todos', 'Todos los estados'),
          ('Confirmada', 'Confirmada'),
          ('En curso', 'En curso'),
          ('Pendiente', 'Pendiente'),
          ('Finalizada', 'Finalizada'),
          ('Cancelada', 'Cancelada'),
        ], (v) => setState(() => _status = v), 170),
        _dropdown(_payment, const [
          ('todos', 'Todos los pagos'),
          ('Sin anticipo', 'Sin anticipo'),
          ('Anticipo registrado', 'Anticipo registrado'),
          ('Pago parcial', 'Pago parcial'),
          ('Pagado', 'Pagado'),
        ], (v) => setState(() => _payment = v), 180),
        _dropdown(
          _worker,
          [
            ('todas', 'Todas las especialistas'),
            for (final w in workers) (w, w),
          ],
          (v) => setState(() => _worker = v),
          210,
        ),
        Text(
          'Mostrando $shown de $total citas encontradas',
          style: _caption(),
        ),
      ],
    ),
  );

  Widget _statusBadge(String status) {
    final (Color bg, Color fg, Color dot, Color? border) = switch (status) {
      'Confirmada' => (
        _P.tertiaryFixed,
        const Color(0xFF283618),
        _P.tertiary,
        null,
      ),
      'En curso' => (_P.rose, _P.primary, _P.primary, _P.roseBorder),
      'Pendiente' => (
        _P.amber100,
        _P.amber900,
        const Color(0xFFF59E0B),
        _P.amber200,
      ),
      'Finalizada' => (
        const Color(0xFFE3EFFF),
        const Color(0xFF25323E),
        const Color(0xFF64748B),
        null,
      ),
      _ => (
        const Color(0xFFFEF2F2),
        const Color(0xFFB91C1C),
        const Color(0xFFEF4444),
        const Color(0xFFFECACA),
      ),
    };
    return _badge(
      bg: bg,
      border: border,
      radius: 99,
      leading: CircleAvatar(radius: 3, backgroundColor: dot),
      text: status,
      style: _sans(
        12,
        color: fg,
        weight: status == 'Finalizada' || status == 'Cancelada'
            ? FontWeight.w500
            : FontWeight.w600,
        decoration: status == 'Cancelada' ? TextDecoration.lineThrough : null,
      ),
    );
  }

  Widget _paymentBadge(AppointmentModel a) {
    final category = paymentCategory(a);
    final (Color bg, Color fg, Color? border, IconData? icon) =
        switch (category) {
          'Pagado' => (
            _P.tertiaryFixed,
            const Color(0xFF151F03),
            null,
            Icons.check_circle_outline,
          ),
          'Anticipo registrado' => (
            _P.amber100,
            _P.amber900,
            _P.amber200,
            Icons.account_balance_wallet_outlined,
          ),
          'Pago parcial' => (
            _P.rose,
            _P.primary,
            _P.roseBorder,
            Icons.payments_outlined,
          ),
          'Sin anticipo' => (
            const Color(0xFFFEE2E2),
            const Color(0xFF991B1B),
            const Color(0xFFFECACA),
            Icons.pending_outlined,
          ),
          _ => (
            const Color(0xFFF3F4F6),
            const Color(0xFF6B7280),
            null,
            null,
          ),
        };
    return _badge(
      bg: bg,
      border: border,
      radius: 6,
      leading: icon == null ? null : Icon(icon, size: 13, color: fg),
      text: category,
      style: _sans(
        11,
        color: fg,
        weight: category == 'Pagado' ? FontWeight.w700 : FontWeight.w600,
      ),
    );
  }

  Widget _badge({
    required Color bg,
    required Color? border,
    required double radius,
    required Widget? leading,
    required String text,
    required TextStyle style,
  }) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading, const SizedBox(width: 5)],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _action(IconData icon, String tip, VoidCallback? onTap) => Tooltip(
    message: tip,
    child: InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Icon(
          icon,
          size: 18,
          color: onTap == null
              ? _P.textVariant.withValues(alpha: 0.3)
              : _P.textVariant,
        ),
      ),
    ),
  );

  Widget _table(SpaDataService spa, List<AppointmentModel> rows) {
    const cols = [
      ('Cliente', 4),
      ('Teléfono', 4),
      ('Servicio', 5),
      ('Especialista', 5),
      ('Fecha', 2),
      ('Horario', 4),
      ('Estado Cita', 4),
      ('Estado Pago', 5),
      ('Acciones', 5),
    ];
    Widget cell(int i, Widget child) => Expanded(
      flex: cols[i].$2,
      child: Padding(padding: const EdgeInsets.only(right: 8), child: child),
    );
    Widget text(String t, {Color color = _P.text, FontWeight? weight}) => Text(
      t,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: _sans(13, color: color, weight: weight ?? FontWeight.w400),
    );

    return LayoutBuilder(
      builder: (context, box) {
        // Como en el diseño, la tabla se desplaza en horizontal si no cabe.
        final width = box.maxWidth < 1180 ? 1180.0 : box.maxWidth;
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _P.border),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: width,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: const BoxDecoration(
                      color: _P.low,
                      border: Border(bottom: BorderSide(color: _P.border)),
                    ),
                    child: Row(
                      children: [
                        for (var i = 0; i < cols.length; i++)
                          cell(
                            i,
                            Text(
                              cols[i].$1.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(
                                11,
                                weight: FontWeight.w700,
                                spacing: 0.8,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        'No se encontraron citas con los filtros seleccionados.',
                        style: _sans(13),
                      ),
                    ),
                  for (var r = 0; r < rows.length; r++) ...[
                    if (r > 0) const Divider(height: 1, color: _P.border),
                    _row(spa, rows[r], cell, text),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _row(
    SpaDataService spa,
    AppointmentModel a,
    Widget Function(int, Widget) cell,
    Widget Function(String, {Color color, FontWeight? weight}) text,
  ) {
    final cancelled = a.status == 'Cancelada';
    // Como en el diseño: una cita cerrada no se edita ni se reagenda.
    final closed = cancelled || a.status == 'Finalizada';
    return InkWell(
      onTap: () => AppointmentModals.showAppointmentDetail(context, spa, a),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            cell(0, text(a.clientName, weight: FontWeight.w600)),
            cell(1, text(a.clientPhone, color: _P.textVariant)),
            cell(2, text('${a.serviceName} (${a.durationMinutes} min)')),
            cell(
              3,
              Row(
                children: [
                  CircleAvatar(
                    radius: 12,
                    backgroundColor: _P.primary,
                    child: Text(
                      initials(a.workerName),
                      style: _sans(
                        9,
                        color: Colors.white,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    // Sin especialista tras un permiso aprobado.
                    child: a.needsReassignment &&
                            (a.status == 'Pendiente' ||
                                a.status == 'Confirmada')
                        ? Tooltip(
                            message:
                                'Permiso aprobado sin sustituta: asígnale '
                                'otra especialista (Editar o Reagendar).',
                            child: text(
                              'Por reasignar',
                              color: const Color(0xFFB91C1C),
                              weight: FontWeight.w700,
                            ),
                          )
                        : text(a.workerName),
                  ),
                ],
              ),
            ),
            cell(4, text(_shortDate(a.date))),
            cell(5, text(timeRange(a.time, a.durationMinutes), weight: FontWeight.w500)),
            cell(6, _statusBadge(a.status)),
            cell(7, _paymentBadge(a)),
            cell(
              8,
              Wrap(
                children: [
                  _action(
                    Icons.visibility_outlined,
                    'Ver detalles',
                    () => AppointmentModals.showAppointmentDetail(
                      context,
                      spa,
                      a,
                    ),
                  ),
                  _action(
                    Icons.edit_calendar_outlined,
                    'Reagendar',
                    !closed && a.status != 'En curso'
                        ? () => AppointmentModals.showRescheduleDialog(
                            context,
                            spa,
                            a,
                          )
                        : null,
                  ),
                  _action(
                    Icons.edit_outlined,
                    'Editar cita',
                    closed
                        ? null
                        : () => showAppointmentFormDialog(
                            context,
                            spa,
                            editing: a,
                          ),
                  ),
                  // Sin cobros en citas canceladas o ya pagadas.
                  _action(
                    Icons.payments_outlined,
                    'Registrar pago',
                    cancelled || a.balanceDue <= 0
                        ? null
                        : () => AppointmentModals.showPaymentDialog(
                            context,
                            spa,
                            a,
                          ),
                  ),
                  _action(
                    Icons.event_busy_outlined,
                    'Cancelar cita',
                    cancelled || a.status == 'Finalizada'
                        ? null
                        : () => AppointmentModals.showCancelDialog(
                            context,
                            spa,
                            a,
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
