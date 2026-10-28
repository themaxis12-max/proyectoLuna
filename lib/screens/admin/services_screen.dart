import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/service_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/app_header.dart';

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _selectedCategory = 'Todos';

  final List<String> _categories = [
    'Todos',
    'Masajes',
    'Faciales',
    'Rituales',
    'Hidroterapia',
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _showServiceModal(BuildContext context, SpaDataService spaData, {ServiceModel? serviceToEdit, bool isPromo = false}) {
    final nameCtrl = TextEditingController(text: serviceToEdit?.name ?? '');
    final descCtrl = TextEditingController(text: serviceToEdit?.description ?? '');
    final durationCtrl = TextEditingController(text: serviceToEdit?.durationMinutes.toString() ?? '60');
    final priceCtrl = TextEditingController(text: serviceToEdit?.price.toStringAsFixed(0) ?? '45000');
    final originalPriceCtrl = TextEditingController(text: serviceToEdit?.originalPrice?.toStringAsFixed(0) ?? '55000');
    String category = serviceToEdit?.category ?? 'Masajes';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          serviceToEdit == null ? (isPromo ? 'Nueva Promoción / Pack' : 'Nuevo Servicio') : 'Editar Servicio',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nombre del Servicio')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: category,
                  items: ['Masajes', 'Faciales', 'Rituales', 'Hidroterapia']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (val) => category = val ?? category,
                  decoration: const InputDecoration(labelText: 'Categoría'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: TextFormField(controller: durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Duración (min)'))),
                    const SizedBox(width: 12),
                    Expanded(child: TextFormField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Precio (\$ CLP)'))),
                  ],
                ),
                if (isPromo || (serviceToEdit?.isPromotion ?? false)) ...[
                  const SizedBox(height: 12),
                  TextFormField(controller: originalPriceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Precio Original antes de descuento (\$ CLP)')),
                ],
                const SizedBox(height: 12),
                TextFormField(controller: descCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Descripción y técnicas')),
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

              final price = double.tryParse(priceCtrl.text) ?? 45000;
              final duration = int.tryParse(durationCtrl.text) ?? 60;
              final originalPrice = double.tryParse(originalPriceCtrl.text);

              if (serviceToEdit == null) {
                final newSrv = ServiceModel(
                  id: 'srv-${DateTime.now().millisecondsSinceEpoch}',
                  name: nameCtrl.text.trim(),
                  category: category,
                  description: descCtrl.text.trim(),
                  durationMinutes: duration,
                  price: price,
                  isPromotion: isPromo,
                  originalPrice: isPromo ? originalPrice : null,
                  discountPercentage: isPromo && originalPrice != null && originalPrice > price
                      ? (((originalPrice - price) / originalPrice) * 100).round()
                      : null,
                );
                spaData.addService(newSrv);
              } else {
                final updated = serviceToEdit.copyWith(
                  name: nameCtrl.text.trim(),
                  category: category,
                  description: descCtrl.text.trim(),
                  durationMinutes: duration,
                  price: price,
                  originalPrice: originalPrice,
                  discountPercentage: originalPrice != null && originalPrice > price
                      ? (((originalPrice - price) / originalPrice) * 100).round()
                      : null,
                );
                spaData.updateService(updated);
              }

              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Servicio guardado exitosamente.'), backgroundColor: AppColors.tertiary),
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
    final currency = NumberFormat.currency(locale: 'es_CL', symbol: '\$', decimalDigits: 0);

    final regularServices = spaData.services.where((s) {
      if (s.isPromotion) return false;
      if (_selectedCategory == 'Todos') return true;
      return s.category == _selectedCategory;
    }).toList();

    final promoServices = spaData.services.where((s) => s.isPromotion).toList();

    return Column(
      children: [
        AppHeader(
          title: 'Servicios & Promociones',
          subtitle: 'Gestión del catálogo, políticas de anticipos del 30% y paquetes de bienestar',
          actions: [
            ElevatedButton.icon(
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nuevo Servicio'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
              onPressed: () => _showServiceModal(context, spaData, isPromo: _tabController.index == 1),
            ),
          ],
        ),

        // Tabs Header
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: TabBar(
            controller: _tabController,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textSecondary,
            indicatorColor: AppColors.primary,
            indicatorWeight: 3,
            labelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, fontSize: 14),
            tabs: const [
              Tab(text: 'Catálogo de Servicios'),
              Tab(text: 'Packs & Promociones'),
            ],
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              // Tab 1: Catálogo Regular
              SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Category Chips
                    Wrap(
                      spacing: 8,
                      children: _categories.map((cat) {
                        final isSel = _selectedCategory == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: isSel,
                          selectedColor: AppColors.primary,
                          labelStyle: GoogleFonts.plusJakartaSans(
                            fontSize: 12,
                            color: isSel ? Colors.white : AppColors.textPrimary,
                          ),
                          onSelected: (s) {
                            if (s) setState(() => _selectedCategory = cat);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),

                    // Services Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 250,
                      ),
                      itemCount: regularServices.length,
                      itemBuilder: (context, index) {
                        final srv = regularServices[index];
                        return _buildServiceCard(context, srv, spaData, currency);
                      },
                    ),
                  ],
                ),
              ),

              // Tab 2: Packs & Promociones
              SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Packs de Tratamientos & Promociones Activas',
                      style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Combos con descuento especial que fomentan reservas combinadas.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 20),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 260,
                      ),
                      itemCount: promoServices.length,
                      itemBuilder: (context, index) {
                        final srv = promoServices[index];
                        return _buildServiceCard(context, srv, spaData, currency, isPromo: true);
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildServiceCard(BuildContext context, ServiceModel srv, SpaDataService spaData, NumberFormat currency, {bool isPromo = false}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isPromo ? const Color(0xFFFDCED9) : AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isPromo ? '${srv.discountPercentage}% OFF' : srv.category,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isPromo ? AppColors.primary : AppColors.textSecondary,
                  ),
                ),
              ),
              Switch(
                value: srv.isActive,
                activeColor: AppColors.primary,
                onChanged: (_) => spaData.toggleServiceStatus(srv.id),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            srv.name,
            style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Text(
              srv.description,
              style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSecondary),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${srv.durationMinutes} min', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted)),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (srv.originalPrice != null)
                    Text(
                      currency.format(srv.originalPrice),
                      style: GoogleFonts.plusJakartaSans(fontSize: 11, decoration: TextDecoration.lineThrough, color: AppColors.textMuted),
                    ),
                  Text(
                    currency.format(srv.price),
                    style: GoogleFonts.playfairDisplay(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.primary),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Anticipo 30%:', style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.textSecondary)),
                Text(currency.format(srv.advanceDeposit30), style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.tertiary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
