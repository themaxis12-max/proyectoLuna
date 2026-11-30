import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import '../../core/utils/ids.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/promotion_model.dart';
import '../../models/service_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/discard_guard.dart';

/// Paleta del diseño Stitch aprobado ("Servicios - Catálogo y Promociones").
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
  static const error = Color(0xFFBA1A1A);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
}

/// Opción del desplegable para escribir una categoría que aún no existe.
const _newCategory = '+ Nueva categoría…';
const _promoTypes = [
  'Paquete de servicios',
  'Descuento %',
  'Descuento fijo',
  'Beneficio adicional',
];
const _promoStatuses = ['Activa', 'Programada', 'Pausada', 'Finalizada'];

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

TextStyle _serif(double size) => GoogleFonts.playfairDisplay(
  fontSize: size,
  color: _P.text,
  fontWeight: FontWeight.w600,
);

TextStyle _caption({Color color = _P.textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);

class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  bool _promosTab = false;
  String _search = '';
  String _category = 'all';
  String _promoSearch = '';
  String _promoStatus = 'all';

  void _toast(String title, String message) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(message),
            ],
          ),
        ),
      );

  // ---- Piezas compartidas -------------------------------------------------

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
      borderSide: const BorderSide(color: _P.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: _P.line),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: _P.primary),
    ),
  );

  Widget _label(String text, {String? hint}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Flexible(
          child: Text(
            text,
            style: _sans(11, weight: FontWeight.w600, spacing: 0.3),
          ),
        ),
        if (hint != null) ...[
          const SizedBox(width: 6),
          Text(hint, style: _caption()),
        ],
      ],
    ),
  );

  Widget _field(String label, Widget child, {String? hint}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _label(label, hint: hint),
      child,
    ],
  );

  Widget _select(
    String value,
    List<String> items,
    ValueChanged<String> onChanged,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: _deco(''),
    style: _sans(13, color: _P.text),
    icon: const Icon(Icons.expand_more, size: 18, color: _P.textVariant),
    items: [
      for (final i in items)
        DropdownMenuItem(
          value: i,
          child: Text(i, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => onChanged(v ?? value),
  );

  Widget _button(
    String label,
    VoidCallback onTap, {
    bool primary = true,
    IconData? icon,
  }) => Material(
    color: primary ? _P.primary : _P.high,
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
              Icon(icon, size: 18, color: primary ? Colors.white : _P.text),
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

  Widget _errorBanner(String message) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFFFFDAD6),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        const Icon(Icons.error_outline, size: 18, color: _P.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: _sans(12, color: const Color(0xFF93000A)),
          ),
        ),
      ],
    ),
  );

  Widget _checkRow(
    String text,
    bool value,
    VoidCallback onTap, {
    String? trailing,
  }) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(
            value ? Icons.check_box : Icons.check_box_outline_blank,
            size: 18,
            color: value ? _P.primary : _P.textVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: _sans(13, color: _P.text)),
          ),
          if (trailing != null) Text(trailing, style: _caption()),
        ],
      ),
    ),
  );

  Widget _chips(
    List<(String, String)> items,
    String selected,
    ValueChanged<String> onTap,
  ) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: _P.low,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Wrap(
      children: [
        for (final i in items)
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => onTap(i.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: selected == i.$1 ? _P.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                i.$2,
                style: _sans(
                  11,
                  spacing: 0.3,
                  color: selected == i.$1 ? Colors.white : _P.textVariant,
                  weight: selected == i.$1 ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _searchBox(String hint, ValueChanged<String> onChanged) => SizedBox(
    width: 220,
    height: 34,
    child: TextField(
      onChanged: onChanged,
      style: _sans(13, color: _P.text),
      decoration: _deco(hint).copyWith(
        contentPadding: EdgeInsets.zero,
        prefixIcon: const Icon(Icons.search, size: 18, color: _P.textVariant),
      ),
    ),
  );

  // ---- Servicio: panel lateral de alta/edición -----------------------------

  void _openServiceDrawer(SpaDataService spa, {ServiceModel? editing}) {
    final name = TextEditingController(text: editing?.name ?? '');
    final duration = TextEditingController(
      text: editing?.durationMinutes.toString() ?? '',
    );
    final price = TextEditingController(
      text: editing == null ? '' : moneyInput(editing.price),
    );
    // Categorías de la base (más las que ya usan los servicios). Una nueva se
    // crea en la base al guardar el servicio.
    final categories = spa.categoryNames;
    var category = categories.contains(editing?.category)
        ? editing!.category
        : categories.first;
    final newCategory = TextEditingController();
    final description = TextEditingController(text: editing?.description ?? '');
    var active = editing?.isActive ?? true;
    final authorized = {
      for (final w in spa.workers)
        if (editing != null && w.specialties.contains(editing.name)) w.id,
    };
    String? error;

    // Al cerrar con cambios sin guardar se pregunta antes de descartarlos.
    String formState() => [
      for (final c in [name, duration, price, newCategory, description]) c.text,
      category,
      active,
      (authorized.toList()..sort()).join(","),
    ].join("|");
    final initialState = formState();
    bool dirty() => formState() != initialState;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Servicio',
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
      pageBuilder: (ctx, _, _) => DiscardGuard(
        isDirty: dirty,
        child: Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: _P.lowest,
            elevation: 16,
            child: SizedBox(
              width: 448,
              height: double.infinity,
              child: StatefulBuilder(
                builder: (ctx, setModal) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: _P.line)),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.edit_note,
                            size: 24,
                            color: _P.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              editing == null
                                  ? 'Nuevo Servicio'
                                  : 'Editar Servicio',
                              style: _serif(18),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 20),
                            color: _P.textVariant,
                            onPressed: () => Navigator.of(ctx).maybePop(),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(20),
                        children: [
                          if (error != null) _errorBanner(error!),
                          _field(
                            'Nombre del Servicio *',
                            TextField(
                              controller: name,
                              style: _sans(13, color: _P.text),
                              decoration: _deco('Nombre del tratamiento'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _field(
                            'Categoría *',
                            _select(category, [
                              ...categories,
                              _newCategory,
                            ], (v) => setModal(() => category = v)),
                          ),
                          if (category == _newCategory) ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: newCategory,
                              autofocus: true,
                              style: _sans(13, color: _P.text),
                              decoration: _deco('Nombre de la nueva categoría'),
                            ),
                          ],
                          const SizedBox(height: 14),
                          _field(
                            'Descripción',
                            TextField(
                              controller: description,
                              minLines: 2,
                              maxLines: 4,
                              style: _sans(13, color: _P.text),
                              decoration: _deco(
                                'Qué incluye el tratamiento (opcional)',
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _field(
                                  'Duración (min) *',
                                  TextField(
                                    controller: duration,
                                    keyboardType: TextInputType.number,
                                    style: _sans(13, color: _P.text),
                                    decoration: _deco('60'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _field(
                                  'Precio (\$) *',
                                  TextField(
                                    controller: price,
                                    keyboardType: TextInputType.number,
                                    style: _sans(13, color: _P.text),
                                    decoration: _deco('Ej. 1250.00'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          // Opcional: así se puede armar el catálogo antes de
                          // registrar especialistas (cada ficha de especialista
                          // también permite autorizarle servicios).
                          _label(
                            'Especialistas autorizados',
                            hint: '(opcional)',
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _P.low.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _P.line),
                            ),
                            child: Column(
                              children: [
                                if (spa.workers.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      'Aún no hay especialistas registrados. '
                                      'Podrás autorizarlos desde Especialistas.',
                                      style: _caption(),
                                    ),
                                  ),
                                for (final w in spa.workers)
                                  _checkRow(
                                    w.name,
                                    authorized.contains(w.id),
                                    () => setModal(
                                      () => authorized.contains(w.id)
                                          ? authorized.remove(w.id)
                                          : authorized.add(w.id),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _P.line),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Estado del servicio',
                                        style: _sans(
                                          12,
                                          color: _P.text,
                                          weight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        active
                                            ? 'Disponible para agendamiento'
                                            : 'Oculto del agendamiento',
                                        style: _caption(),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: active,
                                  activeTrackColor: _P.primary,
                                  onChanged: (v) => setModal(() => active = v),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: _P.line)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _button(
                            'Cancelar',
                            () => Navigator.of(ctx).maybePop(),
                            primary: false,
                          ),
                          const SizedBox(width: 8),
                          _button('Guardar servicio', () {
                            final n = name.text.trim();
                            final d = int.tryParse(duration.text.trim()) ?? 0;
                            final p = parseMoney(price.text);
                            if (n.isEmpty || d <= 0 || p <= 0) {
                              setModal(
                                () => error =
                                    'Por favor completa todos los campos requeridos.',
                              );
                              return;
                            }
                            var finalCategory = category;
                            if (category == _newCategory) {
                              final typed = newCategory.text.trim();
                              if (typed.isEmpty) {
                                setModal(
                                  () => error =
                                      'Escribe el nombre de la nueva categoría.',
                                );
                                return;
                              }
                              // Si ya existía (con otras mayúsculas o tildes)
                              // se usa la existente para no duplicarla.
                              finalCategory =
                                  categories
                                      .where(
                                        (c) => normalize(c) == normalize(typed),
                                      )
                                      .firstOrNull ??
                                  typed;
                            }
                            // Citas, promociones y especialistas enlazan los
                            // servicios por nombre: no puede repetirse.
                            if (spa.services.any(
                              (s) =>
                                  s.id != editing?.id &&
                                  normalize(s.name.trim()) == normalize(n),
                            )) {
                              setModal(
                                () => error =
                                    'Ya existe un servicio llamado "$n". Usa otro nombre.',
                              );
                              return;
                            }
                            final saved = ServiceModel(
                              id: editing?.id ?? newId(),
                              name: n,
                              category: finalCategory,
                              description: description.text.trim(),
                              durationMinutes: d,
                              price: p,
                              isActive: active,
                              isPromotion: editing?.isPromotion ?? false,
                              originalPrice: editing?.originalPrice,
                              discountPercentage: editing?.discountPercentage,
                            );
                            if (editing == null) {
                              spa.addService(saved);
                            } else {
                              spa.updateService(saved);
                            }
                            // La autorización vive en la ficha de cada
                            // especialista (sus servicios autorizados).
                            for (final w in spa.workers) {
                              final list = w.specialties
                                  .where((s) => s != n && s != editing?.name)
                                  .toList();
                              if (authorized.contains(w.id)) list.add(n);
                              final changed =
                                  list.length != w.specialties.length ||
                                  !list.every(w.specialties.contains);
                              if (changed) {
                                spa.updateWorker(w.copyWith(specialties: list));
                              }
                            }
                            Navigator.of(ctx).pop();
                            _toast(
                              'Servicio guardado exitosamente',
                              authorized.isEmpty
                                  ? 'Aún no se puede agendar: autoriza al menos una especialista para este servicio.'
                                  : 'Los cambios se sincronizaron con éxito en la agenda y catálogo.',
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- Promoción: alta/edición y detalle -----------------------------------

  void _openPromoModal(SpaDataService spa, {PromotionModel? editing}) {
    final name = TextEditingController(text: editing?.name ?? '');
    final desc = TextEditingController(text: editing?.description ?? '');
    final conditions = TextEditingController(text: editing?.conditions ?? '');
    final discount = TextEditingController(
      text: moneyInput(editing?.savings ?? 150),
    );
    var type = editing?.type ?? _promoTypes.first;
    var status = editing?.status ?? 'Activa';
    var percentMode = false;
    final now = SpaClock.now();
    var start = editing?.startDate ?? DateTime(now.year, now.month, now.day);
    var end = editing?.endDate ?? DateUtils.addDaysToDate(start, 30);
    final selected = {...?editing?.serviceNames};
    // Sesiones de cada servicio en un paquete (por omisión, 1).
    final sessions = {...?editing?.sessions};
    int sessionsOf(String name) => (sessions[name] ?? 1).clamp(1, 99);
    bool isPackage() => type == PromotionModel.packageType;
    // Al editar, los servicios guardados que ya no están activos se muestran
    // marcados "(inactivo)" para poder quitarlos (y siguen sumando mientras
    // estén marcados); los que ya no existen se muestran aparte y no suman.
    final catalog = [
      ...spa.services.where((s) => s.isActive),
      ...spa.services.where((s) => !s.isActive && selected.contains(s.name)),
    ];
    final missing = selected
        .where((n) => spa.services.every((s) => s.name != n))
        .toList();
    String? error;

    // En un paquete, el precio normal es el de todas sus sesiones.
    double normal() => catalog
        .where((s) => selected.contains(s.name))
        .fold(
          0.0,
          (sum, s) => sum + s.price * (isPackage() ? sessionsOf(s.name) : 1),
        );
    double finalPrice() {
      final n = normal();
      final double off;
      if (percentMode) {
        // Como en el diseño: se acepta "12,5", se limita a 0–100 y el ahorro
        // se redondea al peso.
        final pct =
            (double.tryParse(discount.text.trim().replaceAll(',', '.')) ?? 0)
                .clamp(0, 100);
        off = (n * pct / 100).roundToDouble();
      } else {
        off = parseMoney(discount.text);
      }
      return (n - off).clamp(0, n).toDouble();
    }

    Future<void> pick(bool isStart, StateSetter setModal) async {
      final picked = await showDatePicker(
        context: context,
        initialDate: isStart ? start : end,
        firstDate: DateTime(now.year - 1),
        lastDate: DateTime(now.year + 3),
      );
      if (picked != null) {
        setModal(() => isStart ? start = picked : end = picked);
      }
    }

    Widget dateBox(DateTime d, VoidCallback onTap) => InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: _P.low,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _P.line),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                DateFormat('dd/MM/yyyy').format(d),
                style: _sans(13, color: _P.text),
              ),
            ),
            const Icon(Icons.calendar_today, size: 16, color: _P.textVariant),
          ],
        ),
      ),
    );

    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final n = normal();
          final f = finalPrice();
          final pct = n <= 0 ? 0 : ((n - f) / n * 100).round();
          return Dialog(
            backgroundColor: _P.lowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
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
                        const Icon(
                          Icons.loyalty_outlined,
                          size: 22,
                          color: _P.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            editing == null
                                ? 'Crear promoción o paquete'
                                : 'Editar promoción o paquete',
                            style: _serif(18),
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
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (error != null) _errorBanner(error!),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 3,
                                child: _field(
                                  'Nombre de la promoción *',
                                  TextField(
                                    controller: name,
                                    style: _sans(13, color: _P.text),
                                    decoration: _deco(
                                      'Ej. Ritual Serena & Purificante',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 2,
                                child: _field(
                                  'Tipo de promoción *',
                                  _select(type, _promoTypes, (v) => type = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _field(
                            'Descripción / Beneficio de la promo',
                            TextField(
                              controller: desc,
                              maxLines: 2,
                              style: _sans(13, color: _P.text),
                              decoration: _deco(
                                'Detalle qué incluye esta experiencia o las condiciones especiales...',
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(
                                Icons.inventory_2_outlined,
                                size: 16,
                                color: _P.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Servicios del catálogo incluidos en el paquete *',
                                  style: _sans(
                                    11,
                                    weight: FontWeight.w600,
                                    spacing: 0.3,
                                  ),
                                ),
                              ),
                              Text(
                                'Selecciona al menos 1 servicio',
                                style: _caption(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Container(
                            constraints: const BoxConstraints(maxHeight: 150),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _P.low.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: _P.line),
                            ),
                            child: ListView(
                              shrinkWrap: true,
                              children: [
                                for (final s in catalog) ...[
                                  _checkRow(
                                    s.isActive
                                        ? s.name
                                        : '${s.name} (inactivo)',
                                    selected.contains(s.name),
                                    () => setModal(
                                      () => selected.contains(s.name)
                                          ? selected.remove(s.name)
                                          : selected.add(s.name),
                                    ),
                                    trailing: money.format(s.price),
                                  ),
                                  // Paquete: cuántas sesiones de este
                                  // servicio incluye.
                                  if (isPackage() && selected.contains(s.name))
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        left: 32,
                                        bottom: 4,
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            'Sesiones incluidas:',
                                            style: _caption(),
                                          ),
                                          IconButton(
                                            tooltip: 'Una sesión menos',
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.remove_circle_outline,
                                              size: 18,
                                            ),
                                            onPressed: sessionsOf(s.name) <= 1
                                                ? null
                                                : () => setModal(
                                                    () => sessions[s.name] =
                                                        sessionsOf(s.name) - 1,
                                                  ),
                                          ),
                                          Text(
                                            '${sessionsOf(s.name)}',
                                            style: _sans(
                                              13,
                                              color: _P.text,
                                              weight: FontWeight.w700,
                                            ),
                                          ),
                                          IconButton(
                                            tooltip: 'Una sesión más',
                                            visualDensity: VisualDensity.compact,
                                            icon: const Icon(
                                              Icons.add_circle_outline,
                                              size: 18,
                                            ),
                                            onPressed: () => setModal(
                                              () => sessions[s.name] =
                                                  sessionsOf(s.name) + 1,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                                for (final m in missing)
                                  _checkRow(
                                    '$m (ya no existe)',
                                    selected.contains(m),
                                    () => setModal(
                                      () => selected.contains(m)
                                          ? selected.remove(m)
                                          : selected.add(m),
                                    ),
                                    trailing: '—',
                                  ),
                              ],
                            ),
                          ),
                          if (missing.any(selected.contains))
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Hay servicios que ya no existen en el catálogo: no suman al precio normal.',
                                style: _caption(color: _P.error),
                              ),
                            ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _P.low.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _P.line),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Precio Normal Catálogo',
                                        style: _caption(),
                                      ),
                                      Text(
                                        money.format(n),
                                        style: _sans(
                                          16,
                                          color: _P.text,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Suma automática de servicios',
                                        style: _caption(),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _label('Tipo Descuento'),
                                      _select(
                                        percentMode
                                            ? 'Porcentaje %'
                                            : 'Monto \$',
                                        const ['Monto \$', 'Porcentaje %'],
                                        (v) => setModal(
                                          () =>
                                              percentMode = v == 'Porcentaje %',
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      TextField(
                                        controller: discount,
                                        keyboardType: TextInputType.number,
                                        onChanged: (_) => setModal(() {}),
                                        style: _sans(13, color: _P.text),
                                        decoration: _deco('Ej. 150'),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Precio Promocional Final',
                                        style: _caption(),
                                      ),
                                      Text(
                                        money.format(f),
                                        style: _sans(
                                          16,
                                          color: _P.primary,
                                          weight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Ahorro: ${money.format(n - f)} ($pct%)',
                                        style: _caption(color: _P.tertiary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _field(
                                  'Fecha Inicio *',
                                  dateBox(start, () => pick(true, setModal)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _field(
                                  'Fecha Término *',
                                  dateBox(end, () => pick(false, setModal)),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _field(
                                  'Estado de la promoción',
                                  _select(
                                    status,
                                    _promoStatuses,
                                    (v) => status = v,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _field(
                            'Condiciones o Restricciones (opcional)',
                            TextField(
                              controller: conditions,
                              style: _sans(13, color: _P.text),
                              decoration: _deco(
                                'Ej. Válido de lunes a jueves. Requiere reserva con 24h de anticipación.',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: const BoxDecoration(
                      border: Border(top: BorderSide(color: _P.line)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        _button(
                          'Cancelar',
                          () => Navigator.of(ctx).pop(),
                          primary: false,
                        ),
                        const SizedBox(width: 8),
                        _button('Guardar promoción', () {
                          final title = name.text.trim();
                          if (title.isEmpty) {
                            setModal(
                              () => error =
                                  'Por favor completa todos los campos requeridos.',
                            );
                            return;
                          }
                          if (selected.isEmpty) {
                            setModal(
                              () => error =
                                  'Selecciona al menos 1 servicio del catálogo.',
                            );
                            return;
                          }
                          if (end.isBefore(start)) {
                            setModal(
                              () => error =
                                  'La fecha de término no puede ser anterior a la de inicio.',
                            );
                            return;
                          }
                          if (f <= 0) {
                            setModal(
                              () => error =
                                  'El precio promocional final debe ser mayor a \$0.',
                            );
                            return;
                          }
                          spa.savePromotion(
                            PromotionModel(
                              id: editing?.id ?? newId(),
                              name: title,
                              description: desc.text.trim(),
                              type: type,
                              serviceNames: selected.toList(),
                              normalPrice: n,
                              finalPrice: f,
                              startDate: start,
                              endDate: end,
                              status: status,
                              conditions: conditions.text.trim(),
                              sessions: isPackage()
                                  ? {
                                      for (final s in selected)
                                        s: sessionsOf(s),
                                    }
                                  : const {},
                            ),
                          );
                          Navigator.of(ctx).pop();
                          _toast(
                            'Promoción sincronizada',
                            'La promoción ha sido guardada en tiempo real.',
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openPromoDetail(PromotionModel p) {
    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => Dialog(
        backgroundColor: _P.lowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(p.name, style: _serif(18))),
                    _promoStatusBadge(p.status),
                  ],
                ),
                const SizedBox(height: 4),
                Text(p.type.toUpperCase(), style: _caption(color: _P.primary)),
                if (p.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(p.description, style: _sans(13)),
                ],
                const SizedBox(height: 14),
                Text('SERVICIOS INCLUIDOS', style: _caption()),
                const SizedBox(height: 4),
                for (final s in p.serviceNames)
                  Text(
                    p.isPackage ? '• $s × ${p.sessionsFor(s)} sesión(es)' : '• $s',
                    style: _sans(13, color: _P.text),
                  ),
                if (p.isPackage) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Se vende desde la ficha del cliente (Clientes → Paquetes).',
                    style: _caption(),
                  ),
                ],
                const SizedBox(height: 14),
                _pricesBlock(p),
                const SizedBox(height: 14),
                Text(
                  'Vigencia: ${DateFormat('dd/MM/yyyy').format(p.startDate)} — ${DateFormat('dd/MM/yyyy').format(p.endDate)}',
                  style: _sans(13, color: _P.text),
                ),
                if (p.conditions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text('Condiciones: ${p.conditions}', style: _sans(13)),
                ],
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: _button('Cerrar', () => Navigator.of(ctx).pop()),
                ),
              ],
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
    final activePromos = spa.promotions
        .where((p) => p.status == 'Activa')
        .length;

    Widget tab(
      String label,
      IconData icon,
      bool selected,
      VoidCallback onTap, {
      Widget? badge,
    }) => InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? _P.primary : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20, color: selected ? _P.primary : _P.textVariant),
            const SizedBox(width: 8),
            Text(
              label,
              style: _sans(
                15,
                color: selected ? _P.primary : _P.text,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            if (badge != null) ...[const SizedBox(width: 8), badge],
          ],
        ),
      ),
    );

    return Container(
      color: _P.bg,
      child: Column(
        children: [
          const DesktopTopBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                Container(
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _P.line)),
                  ),
                  child: Wrap(
                    children: [
                      tab(
                        'Catálogo de servicios',
                        Icons.spa_outlined,
                        !_promosTab,
                        () => setState(() => _promosTab = false),
                      ),
                      tab(
                        'Promociones y paquetes',
                        Icons.sell_outlined,
                        _promosTab,
                        () => setState(() => _promosTab = true),
                        badge: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _P.secondaryContainer,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            '$activePromos ${activePromos == 1 ? 'activa' : 'activas'}',
                            style: _caption(color: _P.onSecondaryContainer),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (_promosTab)
                  ..._promosSection(spa)
                else
                  ..._servicesSection(spa),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableShell(
    List<(String, int)> cols,
    List<Widget> rows,
    String empty,
  ) => Container(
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
                    style: _sans(11, weight: FontWeight.w600, spacing: 0.6),
                  ),
                ),
            ],
          ),
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(28),
            child: Text(empty, style: _sans(13)),
          ),
        for (var r = 0; r < rows.length; r++) ...[
          if (r > 0) const Divider(height: 1, color: _P.line),
          rows[r],
        ],
      ],
    ),
  );

  Widget _iconAction(IconData icon, String tip, VoidCallback onTap) => Tooltip(
    message: tip,
    child: InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Icon(icon, size: 18, color: _P.textVariant),
      ),
    ),
  );

  List<Widget> _servicesSection(SpaDataService spa) {
    final all = spa.services;
    // Búsqueda sin distinguir tildes, por nombre o categoría (como el diseño).
    final q = normalize(_search.trim());
    final rows = all.where((s) {
      if (_category != 'all' && s.category != _category) return false;
      return q.isEmpty ||
          normalize(s.name).contains(q) ||
          normalize(s.category).contains(q);
    }).toList();

    return [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _P.lowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _P.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              children: [
                Text('Catálogo de Servicios', style: _serif(18)),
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
                    // Cuenta los servicios filtrados, como el diseño.
                    '${rows.length} ${rows.length == 1 ? 'servicio' : 'servicios'}',
                    style: _caption(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 10,
              children: [
                _searchBox(
                  'Buscar servicio...',
                  (v) => setState(() => _search = v),
                ),
                _chips(
                  [('all', 'Todas'), for (final c in spa.categoryNames) (c, c)],
                  _category,
                  (v) => setState(() => _category = v),
                ),
                _button(
                  'Nuevo servicio',
                  () => _openServiceDrawer(spa),
                  icon: Icons.add,
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _tableShell(
        const [
          ('Servicio', 7),
          ('Categoría', 4),
          ('Duración', 3),
          ('Precio', 3),
          ('Estado', 3),
          ('Acciones', 2),
        ],
        [
          for (final s in rows)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    flex: 7,
                    child: Text(
                      s.name,
                      style: _sans(
                        13,
                        color: s.isActive ? _P.text : _P.textVariant,
                        weight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _P.container,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          s.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _sans(
                            11,
                            color: _P.text,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text('${s.durationMinutes} min', style: _sans(13)),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      money.format(s.price),
                      style: _sans(
                        13,
                        color: s.isActive ? _P.primary : _P.textVariant,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _dotBadge(
                        s.isActive ? 'Activo' : 'Inactivo',
                        s.isActive ? _P.tertiaryFixed : _P.high,
                        s.isActive ? _P.onTertiaryFixed : _P.textVariant,
                        s.isActive ? _P.tertiary : const Color(0xFF94A3B8),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: _iconAction(
                        Icons.edit_outlined,
                        'Editar servicio',
                        () => _openServiceDrawer(spa, editing: s),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        'No hay servicios que coincidan con la búsqueda.',
      ),
    ];
  }

  Widget _dotBadge(String text, Color bg, Color fg, Color dot) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(radius: 3, backgroundColor: dot),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _sans(11, color: fg, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _promoStatusBadge(String status) => switch (status) {
    'Activa' => _dotBadge(
      status,
      _P.tertiaryFixed,
      _P.onTertiaryFixed,
      _P.tertiary,
    ),
    'Programada' => _dotBadge(
      status,
      _P.container,
      _P.text,
      const Color(0xFF3B82F6),
    ),
    'Pausada' => _dotBadge(
      status,
      const Color(0xFFFEF3C7),
      const Color(0xFF78350F),
      const Color(0xFFF59E0B),
    ),
    _ => _dotBadge(status, _P.high, _P.textVariant, const Color(0xFF94A3B8)),
  };

  Widget _pricesBlock(PromotionModel p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.end,
        spacing: 6,
        children: [
          Text(
            money.format(p.finalPrice),
            style: _sans(15, color: _P.primary, weight: FontWeight.w700),
          ),
          Text(
            money.format(p.normalPrice),
            style: _sans(11, decoration: TextDecoration.lineThrough),
          ),
        ],
      ),
      Text(
        'Ahorro: ${money.format(p.savings)} (-${p.savingsPercent}%)',
        style: _caption(color: _P.tertiary),
      ),
    ],
  );

  List<Widget> _promosSection(SpaDataService spa) {
    final q = normalize(_promoSearch.trim());
    final rows = spa.promotions.where((p) {
      if (_promoStatus != 'all' && p.status != _promoStatus) return false;
      return q.isEmpty ||
          normalize(p.name).contains(q) ||
          normalize(p.description).contains(q) ||
          p.serviceNames.any((s) => normalize(s).contains(q));
    }).toList();

    return [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Promociones y paquetes', style: _serif(18)),
                Text(
                  'Diseña ofertas especiales, combina sesiones y calcula ahorros exclusivos para fidelizar clientes.',
                  style: _sans(13),
                ),
              ],
            ),
          ),
          _button(
            'Crear promoción',
            () => _openPromoModal(spa),
            icon: Icons.add_circle_outline,
          ),
        ],
      ),
      const SizedBox(height: 14),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 10,
        children: [
          _searchBox(
            'Buscar por nombre o servicio...',
            (v) => setState(() => _promoSearch = v),
          ),
          _chips(
            const [
              ('all', 'Todas'),
              ('Activa', 'Activas'),
              ('Programada', 'Programadas'),
              ('Pausada', 'Pausadas'),
              ('Finalizada', 'Finalizadas'),
            ],
            _promoStatus,
            (v) => setState(() => _promoStatus = v),
          ),
        ],
      ),
      const SizedBox(height: 16),
      _tableShell(
        const [
          ('Promoción / Paquete', 7),
          ('Tipo & Servicios Incluidos', 6),
          ('Precios & Ahorro', 4),
          ('Vigencia', 4),
          ('Estado', 3),
          ('Acciones', 4),
        ],
        [
          for (final p in rows)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    flex: 7,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: _sans(
                              13,
                              color: _P.text,
                              weight: FontWeight.w600,
                            ),
                          ),
                          if (p.description.isNotEmpty)
                            Text(
                              p.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _sans(11),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 6,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: _P.secondaryContainer,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              p.type,
                              style: _caption(color: _P.onSecondaryContainer),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            p.serviceNames.join(' + '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _sans(11),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(flex: 4, child: _pricesBlock(p)),
                  Expanded(
                    flex: 4,
                    child: Text(
                      'Desde: ${DateFormat('yyyy-MM-dd').format(p.startDate)}\nHasta: ${DateFormat('yyyy-MM-dd').format(p.endDate)}',
                      style: _sans(11),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _promoStatusBadge(p.status),
                    ),
                  ),
                  Expanded(
                    flex: 4,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        _iconAction(
                          Icons.visibility_outlined,
                          'Ver detalles',
                          () => _openPromoDetail(p),
                        ),
                        _iconAction(
                          p.status == 'Activa' ? Icons.pause : Icons.play_arrow,
                          p.status == 'Activa' ? 'Pausar' : 'Activar',
                          () {
                            final next = spa.togglePromotionStatus(p.id);
                            if (next == null) {
                              _toast(
                                'Promoción finalizada',
                                'Edita las fechas de "${p.name}" para volver a activarla.',
                              );
                              return;
                            }
                            _toast(
                              'Estado actualizado',
                              next == 'Pausada'
                                  ? 'Promoción "${p.name}" pausada temporalmente.'
                                  : 'Promoción "${p.name}" activada exitosamente.',
                            );
                          },
                        ),
                        _iconAction(Icons.content_copy, 'Duplicar', () {
                          spa.duplicatePromotion(p.id);
                          _toast(
                            'Promoción duplicada',
                            'Se ha creado una copia editable de "${p.name}".',
                          );
                        }),
                        _iconAction(
                          Icons.edit_outlined,
                          'Editar promoción',
                          () => _openPromoModal(spa, editing: p),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
        'No hay promociones que coincidan con el filtro.',
      ),
    ];
  }
}
