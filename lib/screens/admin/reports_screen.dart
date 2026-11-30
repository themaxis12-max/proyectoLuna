import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../services/cash_summary.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/modals/appointment_modals.dart';

/// Paleta del diseño Stitch aprobado ("Reportes - Resumen Operativo y
/// Financiero").
abstract final class _P {
  static const surface = Color(0xFFF7F9FF);
  static const lowest = Colors.white;
  static const low = Color(0xFFEDF4FF);
  static const container = Color(0xFFE3EFFF);
  static const high = Color(0xFFDCEAFB);
  static const primary = Color(0xFF8B4850);
  static const primaryFixed = Color(0xFFFFDADC);
  static const onPrimaryFixedVariant = Color(0xFF71333C);
  static const secondary = Color(0xFF79545E);
  static const secondaryContainer = Color(0xFFFDCED9);
  static const onSecondaryContainer = Color(0xFF79555F);
  static const tertiary = Color(0xFF55603C);
  static const tertiaryFixed = Color(0xFFDBE8BA);
  static const onTertiaryFixedVariant = Color(0xFF404B29);
  static const error = Color(0xFFBA1A1A);
  static const errorContainer = Color(0xFFFFDAD6);
  static const onErrorContainer = Color(0xFF93000A);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
  static const outline = Color(0xFF857374);
}

TextStyle _sans(
  double size, {
  Color color = _P.textVariant,
  FontWeight weight = FontWeight.w400,
  double? spacing,
  double? height,
}) => GoogleFonts.plusJakartaSans(
  fontSize: readableSize(size, label: spacing != null),
  color: color,
  fontWeight: weight,
  letterSpacing: spacing,
  height: height,
);

TextStyle _serif(double size, {Color color = _P.text}) =>
    GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: FontWeight.w600,
    );

TextStyle _caption({Color color = _P.textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);

TextStyle _title() => _sans(15, color: _P.text, weight: FontWeight.w600);

// Formatos de fecha fijos: se crean una vez y no en cada fila.
final _longDateFormat = DateFormat("dd 'de' MMMM y", 'es_ES');
final _shortMonthFormat = DateFormat('MMM', 'es_ES');

String _pct(num part, num total) =>
    total <= 0 ? '0.0%' : '${(part / total * 100).toStringAsFixed(1)}%';

BoxDecoration _box({Color color = _P.lowest, Color border = _P.high}) =>
    BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: border),
    );

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _period = 'mes'; // 'hoy' | 'semana' | 'mes' (el diseño abre en mes)
  String _statusFilter = 'todas';
  String _search = '';

  // ---- Registrar pago a empleado ------------------------------------------

  void _openStaffPayment(SpaDataService spa) {
    final workers = spa.workers;
    if (workers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No hay especialistas registradas. Agrega una en Especialistas para registrar pagos.',
          ),
        ),
      );
      return;
    }
    var worker = workers.first.name;
    var method = 'Transferencia';
    // Los controladores no se liberan a mano: hacerlo al cerrar puede
    // ocurrir mientras el diálogo aún anima su salida (los recoge el GC).
    final amountCtrl = TextEditingController();
    final conceptCtrl = TextEditingController();

    InputDecoration deco(String? hint) => InputDecoration(
      hintText: hint,
      hintStyle: _sans(13),
      isDense: true,
      filled: true,
      fillColor: _P.low,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _P.high),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _P.high),
      ),
    );
    Widget label(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        t,
        style: _sans(12, color: _P.text, weight: FontWeight.w600),
      ),
    );

    showDialog<void>(
      context: context,
      barrierColor: _P.text.withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Dialog(
          backgroundColor: _P.lowest,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: _P.high),
          ),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 448),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(
                      color: _P.container,
                      border: Border(bottom: BorderSide(color: _P.high)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: _P.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.payments_outlined,
                            size: 18,
                            color: _P.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Registrar pago a especialista',
                                style: _title(),
                              ),
                              Text(
                                'Asignar egreso por honorario o comisión',
                                style: _caption(),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          color: _P.textVariant,
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        label('Especialista'),
                        DropdownButtonFormField<String>(
                          initialValue: worker,
                          isExpanded: true,
                          decoration: deco(null),
                          style: _sans(13, color: _P.text),
                          items: [
                            for (final w in workers)
                              DropdownMenuItem(
                                value: w.name,
                                child: Text(
                                  '${w.name} (${w.roleName})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (v) => worker = v ?? worker,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  label('Monto (MXN)'),
                                  TextField(
                                    controller: amountCtrl,
                                    keyboardType: TextInputType.number,
                                    style: _sans(13, color: _P.text),
                                    decoration: deco('Ej: 800'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  label('Método de Pago'),
                                  DropdownButtonFormField<String>(
                                    initialValue: method,
                                    isExpanded: true,
                                    decoration: deco(null),
                                    style: _sans(13, color: _P.text),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'Transferencia',
                                        child: Text('Transferencia'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'Efectivo',
                                        child: Text('Efectivo'),
                                      ),
                                    ],
                                    onChanged: (v) => method = v ?? method,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        label('Concepto / Justificación'),
                        TextField(
                          controller: conceptCtrl,
                          style: _sans(13, color: _P.text),
                          decoration: deco(
                            'Ej: Comisión por Masaje Descontracturante',
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Divider(height: 1, color: _P.container),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _PillButton(
                              label: 'Cancelar',
                              bg: _P.container,
                              fg: _P.text,
                              onTap: () => Navigator.of(ctx).pop(),
                            ),
                            const SizedBox(width: 8),
                            _PillButton(
                              label: 'Guardar Registro',
                              bg: _P.primary,
                              fg: Colors.white,
                              onTap: () {
                                // "1,250.50" se lee como 1250.5.
                                final amount = parseMoney(amountCtrl.text);
                                final concept = conceptCtrl.text.trim();
                                final messenger = ScaffoldMessenger.of(context);
                                if (amount <= 0 || concept.isEmpty) {
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Ingresa un monto mayor a 0 y el concepto del pago.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                spa.addStaffPayment(
                                  workerName: worker,
                                  concept: concept,
                                  method: method,
                                  amount: amount,
                                );
                                Navigator.of(ctx).pop();
                                messenger.showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Pago a especialista registrado.',
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Construcción -------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final spa = context.watch<SpaDataService>();

    // Periodo elegido: [desde, hasta) en días completos.
    final now = SpaClock.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekStart = DateUtils.addDaysToDate(today, 1 - today.weekday);
    final (from, to) = switch (_period) {
      'semana' => (weekStart, DateUtils.addDaysToDate(weekStart, 7)),
      'mes' => (
        DateTime(today.year, today.month, 1),
        DateTime(today.year, today.month + 1, 1),
      ),
      _ => (today, DateUtils.addDaysToDate(today, 1)),
    };
    final last = DateUtils.addDaysToDate(to, -1);
    bool inPeriod(DateTime d) => !d.isBefore(from) && d.isBefore(to);
    String long(DateTime d) => capWords(_longDateFormat.format(d));
    final rangeLabel = '${long(from)} — ${long(last)}';
    String shortMonth(DateTime d) =>
        capWords(_shortMonthFormat.format(d).replaceAll('.', ''));

    final all = spa.appointments.where((a) => inPeriod(a.date)).toList()
      ..sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : a.time.compareTo(b.time);
      });
    // Totales de caja del periodo (reglas en CashSummary, con pruebas).
    final staff = spa.staffPayments.where((p) => inPeriod(p.date)).toList();
    final summary = CashSummary.of(
      all,
      staff,
      packageSales: spa.packages.where((p) => inPeriod(p.soldAt)),
    );
    final finished = summary.finished;
    final pending = summary.pending;
    final cancelled = summary.cancelled;
    final inProgress = summary.inProgress;
    final totalAmount = summary.totalAmount;
    final received = summary.received;
    final balance = summary.balance;
    final cash = summary.cash;
    final transfer = summary.transfer;
    final income = summary.income;
    final card = summary.card;
    final expenses = summary.expenses;

    // Servicios más solicitados (hasta 4). Como en el diseño, cuentan todas
    // las citas del periodo, también las canceladas.
    final demand = <String, int>{};
    for (final a in all) {
      demand[a.serviceName] = (demand[a.serviceName] ?? 0) + 1;
    }
    final top = demand.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topServices = top.take(4).toList();
    final topTotal = topServices.fold(0, (s, e) => s + e.value);

    final query = normalize(_search.trim());
    final rows = all.where((a) {
      final okStatus = switch (_statusFilter) {
        'finalizada' => a.status == 'Finalizada',
        'pendiente' => a.status == 'Pendiente' || a.status == 'Confirmada',
        'en curso' => a.status == 'En curso',
        'cancelada' => a.status == 'Cancelada',
        _ => true,
      };
      if (!okStatus) return false;
      if (query.isEmpty) return true;
      return normalize(a.clientName).contains(query) ||
          normalize(a.serviceName).contains(query) ||
          normalize(a.workerName).contains(query);
    }).toList();

    return Container(
      color: _P.surface,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final width = box.maxWidth - 48;
                final kpiCols = width >= 1000
                    ? 6
                    : width >= 620
                    ? 3
                    : 2;
                final twoCols = width >= 820;
                Widget grid(List<Widget> items, int cols, double gap) {
                  final w = (width - gap * (cols - 1)) / cols;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final i in items) SizedBox(width: w, child: i),
                    ],
                  );
                }

                return ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    _header(today, weekStart, shortMonth),
                    const SizedBox(height: 14),
                    _rangeBar(rangeLabel),
                    const SizedBox(height: 14),
                    grid(
                      [
                        _kpi(
                          Icons.calendar_today,
                          _P.textVariant,
                          _P.high.withValues(alpha: 0.6),
                          'Total Citas',
                          '${all.length}',
                          _P.text,
                          _P.textVariant,
                          'Total programadas en periodo',
                        ),
                        _kpi(
                          Icons.check_circle_outline,
                          _P.tertiary,
                          _P.tertiaryFixed.withValues(alpha: 0.4),
                          'Finalizadas',
                          '$finished',
                          _P.tertiary,
                          _P.tertiary,
                          'Atenciones ejecutadas con éxito',
                        ),
                        _kpi(
                          Icons.hourglass_top,
                          _P.primary,
                          _P.primaryFixed.withValues(alpha: 0.4),
                          'Pendientes / Conf.',
                          '$pending',
                          _P.primary,
                          _P.primary,
                          'Agendadas por atender',
                        ),
                        _kpi(
                          Icons.cancel_outlined,
                          _P.error,
                          _P.errorContainer.withValues(alpha: 0.4),
                          'Canceladas',
                          '$cancelled',
                          _P.error,
                          _P.error,
                          'Reservas anuladas',
                        ),
                        _kpi(
                          Icons.timelapse,
                          _P.secondary,
                          _P.secondaryContainer.withValues(alpha: 0.4),
                          'En Curso',
                          '$inProgress',
                          _P.secondary,
                          _P.secondary,
                          'Atenciones en cabina activa',
                        ),
                        _kpi(
                          Icons.percent,
                          _P.outline,
                          _P.container,
                          'Tasa Cancelación',
                          _pct(cancelled, all.length),
                          _P.text,
                          _P.textVariant,
                          'Canceladas sobre total',
                        ),
                      ],
                      kpiCols,
                      14,
                    ),
                    const SizedBox(height: 14),
                    grid(
                      [
                        _donutCard(
                          icon: Icons.pie_chart_outline,
                          title: 'Estado de las Citas',
                          pill: '${all.length} citas',
                          pillBg: _P.container,
                          pillFg: _P.textVariant,
                          subtitle:
                              'Proporción de reservas atendidas, vigentes y anuladas en el ciclo',
                          centerTop: Text('$finished', style: _serif(18)),
                          centerBottom: Text('Finalizadas', style: _caption()),
                          slices: [
                            ('Finalizadas', finished, _P.tertiary, _P.text),
                            (
                              'Confirmadas / Pend.',
                              pending,
                              _P.primary,
                              _P.text,
                            ),
                            ('En curso', inProgress, _P.secondary, _P.text),
                            ('Canceladas', cancelled, _P.error, _P.error),
                          ],
                          total: all.length,
                        ),
                        _donutCard(
                          icon: Icons.spa_outlined,
                          title: 'Servicios Más Solicitados',
                          pill:
                              '${topServices.length} ${topServices.length == 1 ? 'Servicio Clave' : 'Servicios Clave'}',
                          pillBg: _P.secondaryContainer,
                          pillFg: _P.onSecondaryContainer,
                          subtitle:
                              'Distribución de demanda por tratamiento estrella en el periodo',
                          centerTop: Text('Top Demanda', style: _caption()),
                          centerBottom: Text(
                            topServices.isEmpty
                                ? '—'
                                : topServices.first.key
                                      .split(' ')
                                      .take(2)
                                      .join(' '),
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(
                              12,
                              color: _P.primary,
                              weight: FontWeight.w600,
                            ),
                          ),
                          slices: [
                            for (var i = 0; i < topServices.length; i++)
                              (
                                topServices[i].key,
                                topServices[i].value,
                                const [
                                  _P.primary,
                                  _P.tertiary,
                                  _P.secondary,
                                  _P.outline,
                                ][i],
                                _P.text,
                              ),
                          ],
                          total: topTotal,
                        ),
                      ],
                      twoCols ? 2 : 1,
                      14,
                    ),
                    const SizedBox(height: 14),
                    _collections(
                      grid,
                      twoCols,
                      totalAmount,
                      received,
                      balance,
                      cash,
                      card,
                      transfer,
                      income,
                      summary.toValidate,
                    ),
                    const SizedBox(height: 14),
                    _result(grid, twoCols, income, expenses),
                    const SizedBox(height: 14),
                    _appointmentsTable(spa, rows, rangeLabel),
                    const SizedBox(height: 14),
                    _staffTable(spa, staff, expenses),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(
    DateTime today,
    DateTime weekStart,
    String Function(DateTime) shortMonth,
  ) {
    final weekEnd = DateUtils.addDaysToDate(weekStart, 6);
    final periods = [
      ('hoy', 'Hoy (${today.day} ${shortMonth(today)})'),
      (
        'semana',
        'Esta semana (${weekStart.day} - ${weekEnd.day} ${shortMonth(weekEnd)})',
      ),
      (
        'mes',
        'Este mes (${capWords(DateFormat('MMMM y', 'es_ES').format(today))})',
      ),
    ];
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 14,
      runSpacing: 14,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  'PANEL CONTABLE Y MÉTRICAS',
                  style: _caption(color: _P.primary),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _P.secondaryContainer,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircleAvatar(
                        radius: 3,
                        backgroundColor: _P.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Sincronizado',
                        style: _sans(
                          11,
                          color: _P.onSecondaryContainer,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text('Reportes', style: _serif(22)),
            Text(
              'Rendimiento de citas, demanda por servicios y conciliación de cobros',
              style: _sans(13),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: _P.container,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _P.high),
          ),
          child: Wrap(
            children: [
              for (final p in periods)
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => setState(() => _period = p.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: _period == p.$1
                        ? BoxDecoration(
                            color: _P.lowest,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0D000000),
                                blurRadius: 2,
                                offset: Offset(0, 1),
                              ),
                            ],
                          )
                        : null,
                    child: Text(
                      p.$2,
                      style: _sans(
                        12,
                        weight: FontWeight.w600,
                        color: _period == p.$1 ? _P.primary : _P.textVariant,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dotText(Color color, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      CircleAvatar(radius: 3, backgroundColor: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(text, style: _sans(11, weight: FontWeight.w500)),
      ),
    ],
  );

  Widget _rangeBar(String rangeLabel) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: _P.low,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: _P.high.withValues(alpha: 0.6)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Icon(Icons.date_range, size: 16, color: _P.primary),
            Text('Rango evaluado:', style: _sans(11, weight: FontWeight.w500)),
            Text(
              rangeLabel,
              style: _sans(12, color: _P.text, weight: FontWeight.w600),
            ),
          ],
        ),
        Wrap(
          spacing: 14,
          children: [
            _dotText(_P.tertiary, r'Moneda: MXN ($)'),
            _dotText(_P.primary, 'Filtro sincronizado en tiempo real'),
          ],
        ),
      ],
    ),
  );

  Widget _kpi(
    IconData icon,
    Color iconColor,
    Color iconBg,
    String label,
    String value,
    Color valueColor,
    Color labelColor,
    String foot,
  ) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: _box(),
    child: Stack(
      children: [
        Positioned(
          right: -8,
          top: -8,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: iconColor),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Text(
                label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _caption(color: labelColor),
              ),
              const SizedBox(height: 4),
              Text(value, style: _serif(26, color: valueColor)),
              const SizedBox(height: 8),
              const Divider(height: 1, color: _P.container),
              const SizedBox(height: 8),
              Text(foot, style: _caption()),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _sectionTitle(IconData icon, String title, String subtitle) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, size: 20, color: _P.primary),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: _title()),
            Text(subtitle, style: _caption()),
          ],
        ),
      ),
    ],
  );

  Widget _pill(String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(text, style: _caption(color: fg)),
  );

  Widget _donutCard({
    required IconData icon,
    required String title,
    required String pill,
    required Color pillBg,
    required Color pillFg,
    required String subtitle,
    required Widget centerTop,
    required Widget centerBottom,
    required List<(String, int, Color, Color)> slices,
    required int total,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _box(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _sectionTitle(icon, title, subtitle)),
            const SizedBox(width: 8),
            _pill(pill, pillBg, pillFg),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            SizedBox(
              width: 128,
              height: 128,
              child: CustomPaint(
                painter: _DonutPainter([
                  for (final s in slices) (s.$2.toDouble(), s.$3),
                ]),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(26),
                    // Si la letra crece, el centro se reduce en vez de
                    // salirse del anillo.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [centerTop, centerBottom],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            Expanded(
              child: Column(
                children: [
                  for (final s in slices)
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _P.low.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(radius: 4, backgroundColor: s.$3),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _caption(),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${s.$2} (${_pct(s.$2, total)})',
                            style: _caption(color: s.$4),
                          ),
                        ],
                      ),
                    ),
                  if (slices.isEmpty)
                    Text('Sin datos en el periodo.', style: _sans(13)),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _moneyCard({
    required String label,
    required IconData icon,
    required String value,
    required String foot,
    required Color bg,
    required Color border,
    required Color labelColor,
    required Color valueColor,
    Color? footColor,
  }) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _box(color: bg, border: border),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label.toUpperCase(),
                style: _caption(color: labelColor),
              ),
            ),
            Icon(icon, size: 18, color: labelColor),
          ],
        ),
        const SizedBox(height: 8),
        Text(value, style: _serif(26, color: valueColor)),
        const SizedBox(height: 6),
        Text(foot, style: _caption(color: footColor ?? _P.textVariant)),
      ],
    ),
  );

  Widget _collections(
    Widget Function(List<Widget>, int, double) grid,
    bool wide,
    double totalAmount,
    double received,
    double balance,
    double cash,
    double card,
    double transfer,
    double income,
    double toValidate,
  ) {
    Widget method(IconData icon, Color bg, Color fg, String label, double v) =>
        Container(
          padding: const EdgeInsets.all(10),
          decoration: _box(border: _P.container),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: fg),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: _caption()),
                    Text(money.format(v), style: _title()),
                  ],
                ),
              ),
              Text(_pct(v, income), style: _caption(color: fg)),
            ],
          ),
        );

    return LayoutBuilder(
      builder: (context, box) {
        // La cuadrícula interna descuenta el relleno de la tarjeta.
        Widget inner(List<Widget> items, double pad) {
          final cols = wide ? 3 : 1;
          final w = (box.maxWidth - pad - 14 * (cols - 1)) / cols;
          return Wrap(
            spacing: 14,
            runSpacing: 14,
            children: [for (final i in items) SizedBox(width: w, child: i)],
          );
        }

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: _box(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _sectionTitle(
                      Icons.account_balance_wallet_outlined,
                      'Resumen de Cobros',
                      'Liquidación y conciliación de tarifas de reservas del periodo',
                    ),
                  ),
                  Flexible(
                    child: Text(
                      'Control de recaudación efectiva',
                      textAlign: TextAlign.right,
                      style: _caption().copyWith(fontStyle: FontStyle.italic),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(height: 1, color: _P.container),
              const SizedBox(height: 14),
              inner([
                _moneyCard(
                  label: 'Importe total de citas',
                  icon: Icons.request_quote_outlined,
                  value: money.format(totalAmount),
                  foot:
                      'Suma de todas las tarifas fijadas de las citas en el periodo.',
                  bg: _P.low,
                  border: _P.container,
                  labelColor: _P.textVariant,
                  valueColor: _P.text,
                ),
                _moneyCard(
                  label: 'Dinero recibido',
                  icon: Icons.payments_outlined,
                  value: money.format(received),
                  foot:
                      'Anticipos previos + pagos de saldo liquidados efectivamente en caja.',
                  bg: _P.tertiaryFixed.withValues(alpha: 0.3),
                  border: _P.tertiary.withValues(alpha: 0.2),
                  labelColor: _P.tertiary,
                  valueColor: _P.tertiary,
                  footColor: _P.tertiary.withValues(alpha: 0.8),
                ),
                _moneyCard(
                  label: 'Saldo pendiente',
                  icon: Icons.pending_outlined,
                  value: money.format(balance),
                  foot:
                      'Diferencia por cobrar al completar citas confirmadas/pendientes.',
                  bg: _P.secondaryContainer.withValues(alpha: 0.4),
                  border: _P.secondary.withValues(alpha: 0.2),
                  labelColor: _P.secondary,
                  valueColor: _P.primary,
                ),
              ], 30),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: _box(
                  color: _P.low.withValues(alpha: 0.5),
                  border: _P.container,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.account_tree_outlined,
                          size: 16,
                          color: _P.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'DESGLOSE POR MEDIO DE PAGO (EFECTIVO RECIBIDO)',
                            style: _sans(
                              11,
                              weight: FontWeight.w600,
                              spacing: 0.3,
                            ),
                          ),
                        ),
                        Text('Conciliación de caja', style: _caption()),
                      ],
                    ),
                    const SizedBox(height: 10),
                    inner([
                      method(
                        Icons.payments_outlined,
                        _P.tertiaryFixed.withValues(alpha: 0.4),
                        _P.tertiary,
                        'Efectivo',
                        cash,
                      ),
                      method(
                        Icons.credit_card,
                        _P.primaryFixed.withValues(alpha: 0.4),
                        _P.primary,
                        'Tarjeta (Débito/Crédito)',
                        card,
                      ),
                      method(
                        Icons.sync_alt,
                        _P.secondaryContainer.withValues(alpha: 0.4),
                        _P.secondary,
                        'Transferencia bancaria',
                        transfer,
                      ),
                    ], 56),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: _box(
                  color: _P.low.withValues(alpha: 0.7),
                  border: _P.container,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 16, color: _P.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          text: 'Nota informativa: ',
                          style: _caption().copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          children: [
                            TextSpan(
                              text:
                                  'El importe total de las citas no equivale necesariamente al dinero recibido en caja.',
                              style: _caption(),
                            ),
                            if (toValidate > 0)
                              TextSpan(
                                text:
                                    ' Además hay ${money.format(toValidate)} '
                                    'en efectivo cobrado por especialistas que '
                                    'falta confirmar (no se cuenta en caja).',
                                style: _caption().copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF92400E),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _result(
    Widget Function(List<Widget>, int, double) grid,
    bool wide,
    double income,
    double expenses,
  ) => LayoutBuilder(
    builder: (context, box) {
      final cols = wide ? 3 : 1;
      final w = (box.maxWidth - 30 - 14 * (cols - 1)) / cols;
      final cards = [
        _moneyCard(
          label: 'Ingresos efectivamente recibidos',
          icon: Icons.trending_up,
          value: money.format(income),
          foot: 'Monto liquidado y verificado en caja durante el ciclo activo.',
          bg: _P.low,
          border: _P.container,
          labelColor: _P.textVariant,
          valueColor: _P.tertiary,
        ),
        _moneyCard(
          label: 'Gastos de personal registrados',
          icon: Icons.trending_down,
          value: money.format(expenses),
          foot: 'Comisiones y pagos liquidados a especialistas del spa.',
          bg: _P.errorContainer.withValues(alpha: 0.4),
          border: _P.error.withValues(alpha: 0.2),
          labelColor: _P.error,
          valueColor: _P.error,
        ),
        _moneyCard(
          label: 'Ganancia después de gastos',
          icon: Icons.savings_outlined,
          value: money.format(income - expenses),
          foot:
              'Margen operativo disponible (Ingresos recibidos menos gastos).',
          bg: _P.tertiaryFixed.withValues(alpha: 0.4),
          border: _P.tertiary.withValues(alpha: 0.2),
          labelColor: _P.tertiary,
          valueColor: _P.primary,
        ),
      ];
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: _box(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _sectionTitle(
                    Icons.insights,
                    'Resultado Financiero del Periodo',
                    'Balance operativo entre ingresos netos recaudados y pagos a especialistas',
                  ),
                ),
                const SizedBox(width: 8),
                _pill(
                  'Balance preliminar de jornada',
                  _P.secondaryContainer,
                  _P.onSecondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: _P.container),
            const SizedBox(height: 14),
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: [for (final c in cards) SizedBox(width: w, child: c)],
            ),
          ],
        ),
      );
    },
  );

  // ---- Tablas -------------------------------------------------------------

  Widget _tableHeader(List<(String, int)> cols) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: const BoxDecoration(
      color: _P.container,
      border: Border(bottom: BorderSide(color: _P.high)),
    ),
    child: Row(
      children: [
        for (final c in cols)
          Expanded(
            flex: c.$2,
            child: Text(
              c.$1.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _sans(12, weight: FontWeight.w600, spacing: 0.2),
            ),
          ),
      ],
    ),
  );

  Widget _statusBadge(String status) {
    final (Color bg, Color fg, Color dot) = switch (status) {
      'Finalizada' ||
      'Pagado' => (_P.tertiaryFixed, _P.onTertiaryFixedVariant, _P.tertiary),
      'En curso' => (
        _P.secondaryContainer,
        _P.onSecondaryContainer,
        _P.secondary,
      ),
      'Cancelada' => (_P.errorContainer, _P.onErrorContainer, _P.error),
      _ => (_P.primaryFixed, _P.onPrimaryFixedVariant, _P.primary),
    };
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(99),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(radius: 3, backgroundColor: dot),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _sans(11, color: fg, weight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dateCell(DateTime date, String time) => Text.rich(
    TextSpan(
      text: '${DateFormat('dd/MM/yyyy').format(date)} ',
      style: _caption(),
      children: [
        TextSpan(
          text: time,
          style: _caption(color: _P.text).copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );

  Widget _cell(
    String text, {
    Color color = _P.textVariant,
    FontWeight? weight,
  }) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: _sans(13, color: color, weight: weight ?? FontWeight.w400),
    ),
  );

  Widget _appointmentsTable(
    SpaDataService spa,
    List<AppointmentModel> rows,
    String rangeLabel,
  ) {
    const filters = [
      ('todas', 'Todas'),
      ('finalizada', 'Finalizadas'),
      ('pendiente', 'Confirmadas/Pendientes'),
      ('en curso', 'En curso'),
      ('cancelada', 'Canceladas'),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _P.low.withValues(alpha: 0.6),
              border: const Border(bottom: BorderSide(color: _P.container)),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 14,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 320,
                  height: 38,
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
                      hintText: 'Buscar cliente, servicio o especialista...',
                      hintStyle: _sans(13),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _P.high),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _P.high),
                      ),
                    ),
                  ),
                ),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Text(
                      'Filtrar estado:',
                      style: _sans(11, weight: FontWeight.w500),
                    ),
                    for (final f in filters)
                      InkWell(
                        borderRadius: BorderRadius.circular(99),
                        onTap: () => setState(() => _statusFilter = f.$1),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _statusFilter == f.$1
                                ? _P.primary
                                : _P.container,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            f.$2,
                            style: _sans(
                              11,
                              weight: FontWeight.w500,
                              color: _statusFilter == f.$1
                                  ? Colors.white
                                  : _P.textVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          _tableHeader(const [
            ('Fecha / Hora', 3),
            ('Cliente', 3),
            ('Servicio', 4),
            ('Especialista', 3),
            ('Cobro / Importe', 3),
            ('Estado de Cita', 3),
            ('Acciones', 2),
          ]),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No hay citas que coincidan con el filtro en este periodo.',
                textAlign: TextAlign.center,
                style: _sans(13),
              ),
            ),
          for (var i = 0; i < rows.length; i++)
            Container(
              color: i.isEven ? _P.lowest : _P.low.withValues(alpha: 0.3),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _dateCell(rows[i].date, rows[i].time),
                  ),
                  Expanded(
                    flex: 3,
                    child: _cell(
                      rows[i].clientName,
                      color: _P.text,
                      weight: FontWeight.w500,
                    ),
                  ),
                  Expanded(flex: 4, child: _cell(rows[i].serviceName)),
                  Expanded(flex: 3, child: _cell(rows[i].workerName)),
                  Expanded(
                    flex: 3,
                    child: _cell(
                      money.format(rows[i].totalAmount),
                      color: _P.text,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Expanded(flex: 3, child: _statusBadge(rows[i].status)),
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () => AppointmentModals.showAppointmentDetail(
                          context,
                          spa,
                          rows[i],
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _P.high,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Ver detalle',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(11, weight: FontWeight.w500),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _tableFooter(
            'Mostrando ${rows.length} ${rows.length == 1 ? 'cita filtrada' : 'citas filtradas'} en $rangeLabel',
            'Datos sincronizados con recepción',
          ),
        ],
      ),
    );
  }

  Widget _tableFooter(String left, String right) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: _P.low.withValues(alpha: 0.6),
      border: const Border(top: BorderSide(color: _P.high)),
    ),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 14,
      runSpacing: 4,
      children: [
        Text(left, style: _caption()),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(radius: 3, backgroundColor: _P.tertiary),
            const SizedBox(width: 6),
            Flexible(child: Text(right, style: _caption())),
          ],
        ),
      ],
    ),
  );

  Widget _staffTable(SpaDataService spa, List staff, double total) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _box(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _P.low.withValues(alpha: 0.6),
              border: const Border(bottom: BorderSide(color: _P.container)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _sectionTitle(
                    Icons.badge_outlined,
                    'Gastos de Personal',
                    'Registro de honorarios, comisiones y liquidaciones pagadas a especialistas',
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: _PillButton(
                    icon: Icons.add,
                    label: 'Registrar pago a especialista',
                    bg: _P.primary,
                    fg: Colors.white,
                    onTap: () => _openStaffPayment(spa),
                  ),
                ),
              ],
            ),
          ),
          _tableHeader(const [
            ('Fecha / Hora', 3),
            ('Especialista', 3),
            ('Concepto', 5),
            ('Método de Pago', 3),
            ('Monto Pagado', 3),
            ('Estado', 2),
          ]),
          if (staff.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'No hay pagos a personal registrados en este periodo.',
                textAlign: TextAlign.center,
                style: _sans(13),
              ),
            ),
          for (var i = 0; i < staff.length; i++)
            Container(
              color: i.isEven ? _P.lowest : _P.low.withValues(alpha: 0.3),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: _dateCell(
                      staff[i].date,
                      DateFormat('HH:mm').format(staff[i].date),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: _cell(
                      staff[i].workerName,
                      color: _P.text,
                      weight: FontWeight.w500,
                    ),
                  ),
                  Expanded(flex: 5, child: _cell(staff[i].concept)),
                  Expanded(
                    flex: 3,
                    child: Row(
                      children: [
                        Icon(
                          staff[i].method == 'Efectivo'
                              ? Icons.payments_outlined
                              : Icons.sync_alt,
                          size: 16,
                          color: _P.outline,
                        ),
                        const SizedBox(width: 4),
                        Expanded(child: _cell(staff[i].method)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: _cell(
                      money.format(staff[i].amount),
                      color: _P.error,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Expanded(flex: 2, child: _statusBadge(staff[i].status)),
                ],
              ),
            ),
          _tableFooter(
            '${staff.length} ${staff.length == 1 ? 'pago a personal registrado' : 'pagos a personal registrados'} en el periodo (Total: ${money.format(total)})',
            'Libro de egresos actualizado',
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.bg,
    required this.fg,
    required this.onTap,
    this.icon,
  });

  final String label;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
                  style: _sans(12, color: fg, weight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Anillo de proporciones (gráfico de dona del diseño).
class _DonutPainter extends CustomPainter {
  _DonutPainter(this.slices);

  final List<(double, Color)> slices;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final total = slices.fold(0.0, (s, e) => s + e.$1);
    if (total <= 0) {
      canvas.drawArc(arc, 0, math.pi * 2, false, paint..color = _P.container);
      return;
    }
    var start = -math.pi / 2;
    for (final s in slices) {
      final sweep = s.$1 / total * math.pi * 2;
      canvas.drawArc(arc, start, sweep, false, paint..color = s.$2);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => true;
}
