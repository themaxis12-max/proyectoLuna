import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';
import '../../widgets/stat_card.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _selectedPeriod = 'Hoy';

  @override
  Widget build(BuildContext context) {
    final spaData = context.watch<SpaDataService>();
    final currency = NumberFormat.currency(
      locale: 'es_CL',
      symbol: '\$',
      decimalDigits: 0,
    );

    // Compute metrics
    // Periodo elegido: [desde, hasta) en días completos.
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final (from, to) = switch (_selectedPeriod) {
      'Esta Semana' => (
        today.subtract(Duration(days: today.weekday - 1)),
        today.add(Duration(days: 8 - today.weekday)),
      ),
      'Este Mes' => (
        DateTime(today.year, today.month, 1),
        DateTime(today.year, today.month + 1, 1),
      ),
      _ => (today, today.add(const Duration(days: 1))),
    };
    bool inPeriod(DateTime d) => !d.isBefore(from) && d.isBefore(to);

    // Citas del periodo que siguen vigentes (las canceladas no se proyectan).
    final periodAppointments = spaData.appointments
        .where((a) => inPeriod(a.date) && a.status != 'Cancelada')
        .toList();
    // Ingresos = dinero efectivamente recibido en el periodo.
    final periodPayments =
        spaData.appointments
            .expand((a) => a.payments)
            .where((p) => inPeriod(p.date))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));

    final totalRevenue = periodPayments.fold(0.0, (sum, p) => sum + p.amount);
    final totalExpected = periodAppointments.fold(
      0.0,
      (sum, a) => sum + a.totalAmount,
    );
    final totalPending = periodAppointments.fold(
      0.0,
      (sum, a) => sum + a.balanceDue,
    );
    final totalAdvance = periodAppointments.fold(
      0.0,
      (sum, a) => sum + a.advanceDepositRequired,
    );

    return Column(
      children: [
        AppHeader(
          title: 'Reportes & Finanzas',
          subtitle:
              'Auditoría de ingresos, control de anticipos del 30% y medios de pago',
          actions: [
            Wrap(
              spacing: 6,
              children: ['Hoy', 'Esta Semana', 'Este Mes'].map((period) {
                final isSel = _selectedPeriod == period;
                return ChoiceChip(
                  label: Text(period),
                  selected: isSel,
                  selectedColor: AppColors.primary,
                  labelStyle: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    color: isSel ? Colors.white : AppColors.textPrimary,
                  ),
                  onSelected: (s) {
                    if (s) setState(() => _selectedPeriod = period);
                  },
                );
              }).toList(),
            ),
          ],
        ),

        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // KPI Cards
                Row(
                  children: [
                    Expanded(
                      child: StatCard(
                        title: 'Total Ingresos Recaudados',
                        value: currency.format(totalRevenue),
                        subtitle:
                            'Proyectado: ${currency.format(totalExpected)} • POS/Transferencias',
                        icon: Icons.account_balance_wallet_outlined,
                        iconColor: AppColors.primary,
                        iconBgColor: AppColors.primaryContainer.withOpacity(
                          0.3,
                        ),
                        trendText: '+15.4% vs mes anterior',
                        isTrendPositive: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: StatCard(
                        title: 'Anticipos 30% Asegurados',
                        value: currency.format(totalAdvance),
                        subtitle: 'Garantía previa para reserva de cabina',
                        icon: Icons.security_outlined,
                        iconColor: AppColors.tertiary,
                        iconBgColor: AppColors.tertiaryContainer.withOpacity(
                          0.4,
                        ),
                        trendText: '100% citas con depósito',
                        isTrendPositive: true,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: StatCard(
                        title: 'Saldo Pendiente por Cobrar',
                        value: currency.format(totalPending),
                        subtitle: 'Cobro programado al finalizar sesión',
                        icon: Icons.pending_actions_outlined,
                        iconColor: const Color(0xFF79545E),
                        iconBgColor: const Color(0xFFFDCED9).withOpacity(0.4),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: StatCard(
                        title: 'Tasa de Asistencia',
                        value: '96.5%',
                        subtitle: 'Sólo 1 cancelación en el periodo',
                        icon: Icons.check_circle_outline,
                        iconColor: AppColors.tertiary,
                        iconBgColor: AppColors.tertiaryContainer.withOpacity(
                          0.4,
                        ),
                        trendText: '+2.1% retención',
                        isTrendPositive: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Charts & Breakdown Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Payment Method Breakdown
                    Expanded(
                      flex: 4,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Desglose por Medio de Pago',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Distribución de cobros registrados',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 20),

                            _buildPaymentMethodBar(
                              'Transferencia Bancaria',
                              0.45,
                              '\$188.280 (45%)',
                              const Color(0xFF8B4850),
                            ),
                            const SizedBox(height: 14),
                            _buildPaymentMethodBar(
                              'POS Redelcom (Débito)',
                              0.35,
                              '\$146.440 (35%)',
                              const Color(0xFF55603C),
                            ),
                            const SizedBox(height: 14),
                            _buildPaymentMethodBar(
                              'Tarjeta de Crédito',
                              0.15,
                              '\$62.760 (15%)',
                              const Color(0xFF79545E),
                            ),
                            const SizedBox(height: 14),
                            _buildPaymentMethodBar(
                              'Efectivo Caja',
                              0.05,
                              '\$20.920 (5%)',
                              const Color(0xFF9E8E90),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),

                    // Top Treatments Demand
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Servicios Más Solicitados',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Volumen y recaudación por tipo de tratamiento',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 16),

                            _buildServiceRankingRow(
                              'Masaje Relajante Aromático',
                              'Masajes',
                              '32 sesiones',
                              '\$1.440.000',
                            ),
                            const Divider(height: 16),
                            _buildServiceRankingRow(
                              'Ritual Luna Serenidad',
                              'Rituales',
                              '24 sesiones',
                              '\$1.800.000',
                            ),
                            const Divider(height: 16),
                            _buildServiceRankingRow(
                              'Facial Hidratación Profunda',
                              'Faciales',
                              '19 sesiones',
                              '\$912.000',
                            ),
                            const Divider(height: 16),
                            _buildServiceRankingRow(
                              'Pack Parejas Serenidad',
                              'Promociones',
                              '14 sesiones',
                              '\$1.680.000',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Conciliation Table
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Conciliación de Transacciones Recientes',
                              style: GoogleFonts.playfairDisplay(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Registro auditado de comprobantes y abonos de anticipos',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Divider(height: 1),

                      // Rows
                      if (periodPayments.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'Sin pagos registrados en este periodo.',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ...periodPayments.map((p) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.receipt_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                flex: 2,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      p.receiptNumber,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      DateFormat(
                                        'dd/MM/yyyy • HH:mm',
                                      ).format(p.date),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  p.type,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: Text(
                                  p.paymentMethod,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              Text(
                                currency.format(p.amount),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.tertiary,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentMethodBar(
    String label,
    double ratio,
    String amountText,
    Color color,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountText,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 8,
            backgroundColor: AppColors.surfaceContainerLow,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }

  Widget _buildServiceRankingRow(
    String name,
    String category,
    String sessions,
    String total,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainer,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                sessions,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              total,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
