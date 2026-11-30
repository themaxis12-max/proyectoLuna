import '../../core/theme/readable.dart';
import '../../core/utils/spa_clock.dart';
import '../../core/utils/ids.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/utils/format.dart';
import '../../models/appointment_model.dart';
import '../../models/client_model.dart';
import '../../models/promotion_model.dart';
import '../../services/spa_data_service.dart';
import '../../widgets/desktop_top_bar.dart';
import '../../widgets/discard_guard.dart';
import '../../widgets/modals/appointment_form_dialog.dart';

/// Paleta del diseño Stitch aprobado ("Clientes - Gestión e Historial").
abstract final class _P {
  static const bg = Color(0xFFFAF7F6);
  static const lowest = Colors.white;
  static const low = Color(0xFFEDF4FF);
  static const high = Color(0xFFDCEAFB);
  static const primary = Color(0xFF8B4850);
  static const secondaryContainer = Color(0xFFFDCED9);
  static const onSecondaryContainer = Color(0xFF79555F);
  static const tertiaryFixed = Color(0xFFDBE8BA);
  static const onTertiaryFixed = Color(0xFF151F03);
  static const error = Color(0xFFBA1A1A);
  static const text = Color(0xFF0F1D29);
  static const textVariant = Color(0xFF534344);
}

const _pageSize = 5; // como en el diseño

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

TextStyle _serif(double size) => GoogleFonts.playfairDisplay(
  fontSize: size,
  color: _P.text,
  fontWeight: FontWeight.w600,
);

TextStyle _caption({Color color = _P.textVariant}) =>
    _sans(10, color: color, weight: FontWeight.w600, spacing: 0.4);

String _date(DateTime d) {
  final m = DateFormat('MMM', 'es_ES').format(d).replaceAll('.', '');
  return '${d.day.toString().padLeft(2, '0')} ${capFirst(m)} ${d.year}';
}

bool _isActive(ClientModel c) => c.status.startsWith('Activ');

/// Notas, alergias y preferencias en un solo texto, como en el diseño.
String _notesOf(ClientModel c) => [
  c.notes,
  if ((c.allergies ?? '').trim().isNotEmpty) 'Alergias: ${c.allergies}',
  if ((c.preferences ?? '').trim().isNotEmpty) 'Preferencias: ${c.preferences}',
].where((t) => (t ?? '').trim().isNotEmpty).join('\n');

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key});

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  String _search = '';
  String _filter = 'active'; // 'all' | 'active' | 'inactive'
  int _page = 0;

  void _toast(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  /// Cita de la clienta [c]: por id; solo las citas sin id se enlazan por
  /// nombre (así dos clientas homónimas no comparten historial).
  static bool _isOf(AppointmentModel a, ClientModel c) =>
      a.clientId != null ? a.clientId == c.id : a.clientName == c.name;

  List<AppointmentModel> _history(SpaDataService spa, ClientModel c) =>
      spa.appointments.where((a) => _isOf(a, c)).toList()
        ..sort((a, b) => b.date.compareTo(a.date));

  /// Visitas ya registradas más las citas vigentes aún no atendidas.
  int _bookings(SpaDataService spa, ClientModel c) =>
      c.totalVisits +
      spa.appointments
          .where(
            (a) =>
                _isOf(a, c) &&
                a.status != 'Cancelada' &&
                a.status != 'Finalizada',
          )
          .length;

  // ---- Diálogos -----------------------------------------------------------

  Widget _avatar(String name, double radius, TextStyle style) => CircleAvatar(
    radius: radius,
    backgroundColor: _P.secondaryContainer,
    child: Text(initials(name), style: style),
  );

  Widget _statusBadge(bool active) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: active ? _P.tertiaryFixed : _P.high,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      active ? 'Activo' : 'Inactivo',
      style: _caption(color: active ? _P.onTertiaryFixed : _P.textVariant),
    ),
  );

  Widget _primaryButton(String label, IconData icon, VoidCallback onTap) =>
      Material(
        color: _P.primary,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: Colors.white),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: _sans(
                      13,
                      color: Colors.white,
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  void _openClientForm(SpaDataService spa, {ClientModel? editing}) {
    final name = TextEditingController(text: editing?.name ?? '');
    final phone = TextEditingController(text: editing?.phone ?? '');
    final notes = TextEditingController(
      text: editing == null ? '' : _notesOf(editing),
    );
    var active = editing == null || _isActive(editing);
    var nameError = false, phoneError = false;
    // Las citas enlazan a la clienta por nombre: no puede repetirse.
    var nameTaken = false;
    // Otra clienta con el mismo teléfono (comparando solo los dígitos).
    ClientModel? phoneOwner;

    InputDecoration deco(String hint, bool error, {IconData? icon}) =>
        InputDecoration(
          hintText: hint,
          hintStyle: _sans(13),
          isDense: true,
          filled: true,
          fillColor: _P.low,
          hoverColor: Colors.transparent,
          prefixIcon: icon == null
              ? null
              : Icon(icon, size: 18, color: _P.textVariant),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: error
                ? const BorderSide(color: _P.error, width: 2)
                : BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(
              color: error ? _P.error : _P.primary,
              width: error ? 2 : 1,
            ),
          ),
        );
    Widget label(String text, {bool required = false, Widget? trailing}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: text,
                    style: _sans(11, color: _P.text, weight: FontWeight.w600),
                    children: [
                      if (required)
                        TextSpan(
                          text: ' *',
                          style: _sans(11, color: _P.error),
                        ),
                    ],
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
        );

    // Al cerrar con cambios sin guardar se pregunta antes de descartarlos.
    String formState() => [name.text, phone.text, notes.text, active].join("|");
    final initialState = formState();
    bool dirty() => formState() != initialState;

    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => DiscardGuard(
          isDirty: dirty,
          child: Dialog(
            backgroundColor: _P.lowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 512),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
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
                              Text(
                                editing == null
                                    ? 'NUEVO REGISTRO'
                                    : 'EDICIÓN DE FICHA',
                                style: _caption(color: _P.primary),
                              ),
                              Text(
                                editing == null
                                    ? 'Registrar Nuevo Cliente'
                                    : 'Editar Cliente',
                                style: _serif(22),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                editing == null
                                    ? 'Ingresa los datos esenciales para incorporar al cliente a la base de Luna Spa.'
                                    : 'Actualiza los datos de contacto y las notas del cliente.',
                                style: _sans(13),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, size: 20),
                          color: _P.textVariant,
                          onPressed: () => Navigator.of(ctx).maybePop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    label('Nombre Completo', required: true),
                    TextField(
                      controller: name,
                      style: _sans(13, color: _P.text),
                      decoration: deco(
                        'Ej. Francisca Valenzuela',
                        nameError || nameTaken,
                      ),
                    ),
                    if (nameError || nameTaken)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          nameError
                              ? 'El nombre completo es obligatorio (mínimo 3 caracteres).'
                              : 'Ya existe un cliente con ese nombre. Agrega un apellido para distinguirlo.',
                          style: _caption(color: _P.error),
                        ),
                      ),
                    const SizedBox(height: 14),
                    label('Teléfono Celular', required: true),
                    TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      style: _sans(13, color: _P.text),
                      decoration: deco(
                        '+56 9 1234 5678',
                        phoneError || phoneOwner != null,
                        icon: Icons.call_outlined,
                      ),
                    ),
                    if (phoneError || phoneOwner != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          phoneError
                              ? 'Ingresa un teléfono válido de contacto.'
                              : 'Este teléfono ya es de ${phoneOwner!.name}. '
                                    'Búscala en la lista en lugar de crearla de nuevo.',
                          style: _caption(color: _P.error),
                        ),
                      ),
                    const SizedBox(height: 14),
                    label('Estado'),
                    Row(
                      children: [
                        for (final option in const [
                          (true, 'Activo'),
                          (false, 'Inactivo'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 20),
                            child: InkWell(
                              onTap: () => setModal(() => active = option.$1),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    active == option.$1
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_unchecked,
                                    size: 18,
                                    color: _P.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    option.$2,
                                    style: _sans(13, color: _P.text),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    label(
                      'Notas, Alergias o Preferencias',
                      trailing: Text('Opcional', style: _caption()),
                    ),
                    TextField(
                      controller: notes,
                      maxLines: 3,
                      style: _sans(13, color: _P.text),
                      decoration: deco(
                        'Especifique sensibilidades, preferencias de aromaterapia o consideraciones para sus masajes...',
                        false,
                      ).copyWith(hintMaxLines: 3),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _P.tertiaryFixed,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.verified_outlined,
                            size: 18,
                            color: _P.onTertiaryFixed,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'El cliente queda disponible inmediatamente para agendamiento de citas en cabinas.',
                              style: _caption(color: _P.onTertiaryFixed),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).maybePop(),
                          child: Text(
                            'Cancelar',
                            style: _sans(
                              12,
                              color: _P.text,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _primaryButton(
                          editing == null
                              ? 'Guardar Cliente'
                              : 'Guardar Cambios',
                          Icons.check,
                          () {
                            final n = name.text.trim();
                            final p = phone.text.trim();
                            final digits = digitsOnly(p);
                            setModal(() {
                              nameError = n.length < 3;
                              phoneError = digits.length < 7;
                              nameTaken = spa.clients.any(
                                (c) =>
                                    c.id != editing?.id &&
                                    normalize(c.name.trim()) == normalize(n),
                              );
                              phoneOwner = digits.length < 7
                                  ? null
                                  : spa.clients
                                        .where(
                                          (c) =>
                                              c.id != editing?.id &&
                                              digitsOnly(c.phone) == digits,
                                        )
                                        .firstOrNull;
                            });
                            if (nameError ||
                                phoneError ||
                                nameTaken ||
                                phoneOwner != null) {
                              return;
                            }
                            final status = active ? 'Activa' : 'Inactiva';
                            if (editing == null) {
                              spa.addClient(
                                ClientModel(
                                  id: newId(),
                                  name: n,
                                  email: '',
                                  phone: p,
                                  avatarUrl:
                                      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120',
                                  status: status,
                                  totalVisits: 0,
                                  lastVisit: SpaClock.now(),
                                  notes: notes.text.trim(),
                                ),
                              );
                              // Como en el diseño, se vuelve a la primera página
                              // para ver al cliente recién creado.
                              setState(() => _page = 0);
                            } else {
                              // Se construye completo para dejar un solo
                              // campo de notas, como en el diseño.
                              spa.updateClient(
                                ClientModel(
                                  id: editing.id,
                                  name: n,
                                  email: editing.email,
                                  phone: p,
                                  avatarUrl: editing.avatarUrl,
                                  status: status,
                                  totalVisits: editing.totalVisits,
                                  lastVisit: editing.lastVisit,
                                  notes: notes.text.trim(),
                                  // Este formulario no los edita: se conservan.
                                  allergies: editing.allergies,
                                  preferences: editing.preferences,
                                ),
                              );
                            }
                            Navigator.of(ctx).pop();
                            _toast(
                              editing == null
                                  ? 'Cliente incorporado al registro de Luna Spa.'
                                  : 'Ficha de cliente actualizada exitosamente.',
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
      ),
    );
  }

  void _confirmStatus(SpaDataService spa, ClientModel c) {
    final deactivate = _isActive(c);
    showDialog<void>(
      context: context,
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.4),
      builder: (ctx) => Dialog(
        backgroundColor: _P.lowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: _P.secondaryContainer,
                  child: Icon(
                    deactivate
                        ? Icons.person_off_outlined
                        : Icons.how_to_reg_outlined,
                    size: 24,
                    color: _P.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  deactivate ? '¿Desactivar cliente?' : '¿Reactivar cliente?',
                  style: _serif(18),
                ),
                const SizedBox(height: 6),
                Text(
                  deactivate
                      ? 'El cliente "${c.name}" pasará al directorio de inactivos. Su historial y notas permanecerán intactos.'
                      : 'El cliente "${c.name}" volverá a estar activo para agendamiento directo.',
                  style: _sans(13, height: 1.54),
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: Text(
                          'Cancelar',
                          style: _sans(
                            12,
                            color: _P.text,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                      _primaryButton('Confirmar', Icons.check, () {
                        spa.updateClient(
                          c.copyWith(
                            status: deactivate ? 'Inactiva' : 'Activa',
                          ),
                        );
                        Navigator.of(ctx).pop();
                        _toast(
                          deactivate
                              ? 'Cliente ${c.name} desactivado.'
                              : 'Cliente ${c.name} reactivado.',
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
    );
  }

  /// Ficha lateral del cliente (panel derecho del diseño).
  void _openDrawer(ClientModel initial) {
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Ficha de cliente',
      barrierColor: const Color(0xFF25323E).withValues(alpha: 0.3),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (ctx, animation, _, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      ),
      pageBuilder: (ctx, _, _) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: _P.lowest,
          elevation: 16,
          child: SizedBox(
            width: 448,
            height: double.infinity,
            child: Consumer<SpaDataService>(
              builder: (ctx, spa, _) {
                final c = spa.clients
                    .where((x) => x.id == initial.id)
                    .firstOrNull;
                if (c == null) return const SizedBox.shrink();
                return _drawerContent(ctx, spa, c);
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Paquetes del cliente con las sesiones que le quedan de cada servicio,
  /// y el botón para venderle uno.
  List<Widget> _packagesSection(
    SpaDataService spa,
    ClientModel c,
    Widget Function(Widget child, {double alpha}) box,
  ) {
    final packages = spa.packagesOf(c.id);
    final forSale = spa.promotions
        .where((p) => p.isPackage && p.status == 'Activa')
        .toList();
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Paquetes',
              style: _sans(11, color: _P.text, weight: FontWeight.w600),
            ),
          ),
          if (forSale.isNotEmpty)
            TextButton.icon(
              icon: const Icon(Icons.add_shopping_cart, size: 16),
              label: const Text('Vender paquete'),
              onPressed: () => _openSellPackage(spa, c, forSale),
            ),
        ],
      ),
      const SizedBox(height: 6),
      if (packages.isEmpty)
        box(
          alpha: 0.4,
          Text(
            forSale.isEmpty
                ? 'Sin paquetes. Crea uno en Servicios → Promociones con el '
                      'tipo "Paquete de servicios".'
                : 'Este cliente no tiene paquetes.',
            style: _sans(13),
          ),
        ),
      for (final p in packages)
        Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _P.low),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.name,
                      style: _sans(13, color: _P.text, weight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    !p.active
                        ? 'Anulado'
                        : p.totalRemaining == 0
                        ? 'Completado'
                        : '${p.totalRemaining} sesión(es) disponibles',
                    style: _caption(color: _P.primary),
                  ),
                ],
              ),
              Text(
                'Vendido ${_date(p.soldAt)} · ${money.format(p.price)} '
                '(${p.paymentMethod})',
                style: _caption(),
              ),
              const SizedBox(height: 4),
              for (final i in p.items)
                Text(
                  '• ${i.serviceName}: usadas ${i.used} de ${i.sessions}',
                  style: _sans(12, color: _P.text),
                ),
            ],
          ),
        ),
    ];
  }

  void _openSellPackage(
    SpaDataService spa,
    ClientModel c,
    List<PromotionModel> forSale,
  ) {
    var promo = forSale.first;
    var method = 'Tarjeta de débito';
    final reference = TextEditingController();
    String? error;
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text('Vender paquete a ${c.name}'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<PromotionModel>(
                  initialValue: promo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Paquete'),
                  items: [
                    for (final p in forSale)
                      DropdownMenuItem(
                        value: p,
                        child: Text(
                          '${p.name} — ${money.format(p.finalPrice)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setModal(() => promo = v ?? promo),
                ),
                const SizedBox(height: 10),
                Text('Incluye:', style: _caption()),
                for (final s in promo.serviceNames)
                  Text(
                    '• $s × ${promo.sessionsFor(s)} sesión(es)',
                    style: _sans(13, color: _P.text),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: method,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Pago (se cobra completo al venderlo)',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'Tarjeta de débito',
                      child: Text('Tarjeta de débito'),
                    ),
                    DropdownMenuItem(
                      value: 'Tarjeta Crédito',
                      child: Text('Tarjeta Crédito'),
                    ),
                    DropdownMenuItem(
                      value: 'Transferencia',
                      child: Text('Transferencia Bancaria'),
                    ),
                    DropdownMenuItem(
                      value: 'Efectivo Caja',
                      child: Text('Efectivo Caja'),
                    ),
                  ],
                  onChanged: (v) => method = v ?? method,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: reference,
                  decoration: const InputDecoration(
                    labelText: 'Referencia (opcional)',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 10),
                  Text(error!, style: _sans(12, color: _P.error)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: () {
                final problem = spa.sellPackage(
                  client: c,
                  promotion: promo,
                  paymentMethod: method,
                  reference: reference.text.trim(),
                );
                if (problem != null) {
                  setModal(() => error = problem);
                  return;
                }
                Navigator.of(ctx).pop();
                _toast(
                  'Paquete "${promo.name}" vendido a ${c.name} por '
                  '${money.format(promo.finalPrice)}.',
                );
              },
              child: Text('Cobrar ${money.format(promo.finalPrice)}'),
            ),
          ],
        ),
      ),
    ).whenComplete(reference.dispose);
  }

  Widget _drawerContent(BuildContext ctx, SpaDataService spa, ClientModel c) {
    final history = _history(spa, c);
    final notes = _notesOf(c);
    Widget box(Widget child, {double alpha = 0.6}) => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _P.low.withValues(alpha: alpha),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _P.low),
      ),
      child: child,
    );
    Widget stat(String label, String value) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label.toUpperCase(), style: _caption()),
          Text(
            value,
            style: _sans(15, color: _P.text, weight: FontWeight.w600),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 12, 20),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _P.low)),
          ),
          child: Row(
            children: [
              _avatar(
                c.name,
                26,
                GoogleFonts.playfairDisplay(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _P.onSecondaryContainer,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('FICHA DE CLIENTE', style: _caption()),
                    Text(
                      c.name,
                      style: _sans(15, color: _P.text, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    _statusBadge(_isActive(c)),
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
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              box(
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('TELÉFONO DE CONTACTO', style: _caption()),
                          Text(
                            c.phone,
                            style: _sans(
                              15,
                              color: _P.text,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Tooltip(
                      message: 'Copiar teléfono',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: c.phone));
                          _toast('Teléfono copiado al portapapeles.');
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _P.lowest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.content_copy,
                            size: 18,
                            color: _P.text,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Llamar',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => _toast('Teléfono: ${c.phone}'),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: _P.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.call,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              box(
                alpha: 0.4,
                Row(
                  children: [
                    stat('Total Citas', '${_bookings(spa, c)} visitas'),
                    stat(
                      'Última Atención',
                      c.totalVisits > 0 ? _date(c.lastVisit) : 'Sin visitas',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Notas, Alergias y Preferencias',
                style: _sans(11, color: _P.text, weight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              box(
                alpha: 0.4,
                Text(
                  notes.isEmpty
                      ? 'Sin consideraciones ni notas especiales registradas.'
                      : notes,
                  style: _sans(13, height: 1.54),
                ),
              ),
              const SizedBox(height: 18),
              ..._packagesSection(spa, c, box),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Historial de Citas',
                      style: _sans(11, color: _P.text, weight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '${history.length} registrada${history.length == 1 ? '' : 's'}',
                    style: _caption(),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (history.isEmpty)
                box(
                  alpha: 0.4,
                  Text(
                    'Este cliente todavía no tiene citas registradas.',
                    style: _sans(13),
                  ),
                ),
              for (final a in history)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _P.low),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.serviceName,
                              style: _sans(
                                13,
                                color: _P.text,
                                weight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '${_date(a.date)} · ${a.durationMinutes} min',
                              style: _caption(),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            money.format(a.totalAmount),
                            style: _sans(
                              13,
                              color: _P.text,
                              weight: FontWeight.w600,
                            ),
                          ),
                          Text(a.status, style: _caption(color: _P.primary)),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: _P.low)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _P.text,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: _P.high),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(
                    'Editar',
                    style: _sans(15, color: _P.text, weight: FontWeight.w600),
                  ),
                  onPressed: () => _openClientForm(spa, editing: c),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _primaryButton(
                  'Agendar cita',
                  Icons.event_available_outlined,
                  () => showQuickBookingDialog(context, spa, c),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---- Construcción -------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final spa = context.watch<SpaDataService>();
    final all = spa.clients;
    // Búsqueda sin distinguir tildes.
    final query = normalize(_search.trim());
    final digits = digitsOnly(query);
    final filtered = all.where((c) {
      if (_filter == 'active' && !_isActive(c)) return false;
      if (_filter == 'inactive' && _isActive(c)) return false;
      if (query.isEmpty) return true;
      return normalize(c.name).contains(query) ||
          (digits.isNotEmpty && digitsOnly(c.phone).contains(digits));
    }).toList();

    final pages = filtered.isEmpty ? 1 : (filtered.length / _pageSize).ceil();
    final page = _page.clamp(0, pages - 1);
    final start = page * _pageSize;
    final end = (start + _pageSize).clamp(0, filtered.length);
    final rows = filtered.sublist(start, end);
    final filterLabel = switch (_filter) {
      'active' => 'clientes activos',
      'inactive' => 'clientes inactivos',
      _ => 'clientes',
    };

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
                    Text.rich(
                      TextSpan(
                        text: 'Clientes',
                        style: _serif(22),
                        children: [
                          TextSpan(
                            text: '   (${all.length})',
                            style: _sans(13),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SizedBox(
                          width: 320,
                          height: 36,
                          child: TextField(
                            onChanged: (v) => setState(() {
                              _search = v;
                              _page = 0;
                            }),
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
                              hintText: 'Buscar por nombre o teléfono...',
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
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: _P.low,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: _P.high),
                          ),
                          child: Wrap(
                            children: [
                              for (final f in const [
                                ('all', 'Todos'),
                                ('active', 'Activos'),
                                ('inactive', 'Inactivos'),
                              ])
                                InkWell(
                                  borderRadius: BorderRadius.circular(6),
                                  onTap: () => setState(() {
                                    _filter = f.$1;
                                    _page = 0;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: _filter == f.$1
                                        ? BoxDecoration(
                                            color: _P.lowest,
                                            borderRadius: BorderRadius.circular(
                                              6,
                                            ),
                                          )
                                        : null,
                                    child: Text(
                                      f.$2,
                                      style: _sans(
                                        11,
                                        spacing: 0.3,
                                        color: _filter == f.$1
                                            ? _P.primary
                                            : _P.textVariant,
                                        weight: _filter == f.$1
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _primaryButton(
                          'Nuevo cliente',
                          Icons.add,
                          () => _openClientForm(spa),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1, color: _P.low),
                const SizedBox(height: 14),
                _table(spa, rows),
                _footer(
                  filtered.isEmpty
                      ? 'No se encontraron clientes con el criterio actual'
                      : 'Mostrando ${start + 1} - $end de ${filtered.length} $filterLabel',
                  page,
                  pages,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(SpaDataService spa, List<ClientModel> rows) {
    const cols = [
      ('Nombre', 6),
      ('Teléfono', 4),
      ('Citas', 2),
      ('Última visita', 4),
      ('Estado', 3),
      ('Acciones', 2),
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: _P.lowest,
        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
        border: Border(
          top: BorderSide(color: _P.low),
          left: BorderSide(color: _P.low),
          right: BorderSide(color: _P.low),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: _P.low.withValues(alpha: 0.4),
              border: const Border(bottom: BorderSide(color: _P.low)),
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
                      textAlign: i == 2
                          ? TextAlign.center
                          : i == cols.length - 1
                          ? TextAlign.right
                          : TextAlign.left,
                      style: _sans(11, weight: FontWeight.w600, spacing: 0.6),
                    ),
                  ),
              ],
            ),
          ),
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) const Divider(height: 1, color: _P.low),
            _row(spa, rows[r]),
          ],
        ],
      ),
    );
  }

  Widget _row(SpaDataService spa, ClientModel c) {
    final active = _isActive(c);
    return InkWell(
      onTap: () => _openDrawer(c),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              flex: 6,
              child: Row(
                children: [
                  _avatar(c.name, 14, _caption(color: _P.onSecondaryContainer)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _sans(13, color: _P.text, weight: FontWeight.w500),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Text(c.phone, style: _sans(13, color: _P.text)),
            ),
            Expanded(
              flex: 2,
              child: Text(
                '${_bookings(spa, c)}',
                textAlign: TextAlign.center,
                style: _sans(13, color: _P.text, weight: FontWeight.w500),
              ),
            ),
            Expanded(
              flex: 4,
              child: Text(
                c.totalVisits > 0 ? _date(c.lastVisit) : 'Sin visitas',
                style: _sans(13),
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
              child: Align(
                alignment: Alignment.centerRight,
                child: PopupMenuButton<String>(
                  tooltip: 'Acciones',
                  padding: EdgeInsets.zero,
                  color: _P.lowest,
                  icon: const Icon(
                    Icons.more_vert,
                    size: 20,
                    color: _P.textVariant,
                  ),
                  onSelected: (action) {
                    switch (action) {
                      case 'ver':
                        _openDrawer(c);
                      case 'editar':
                        _openClientForm(spa, editing: c);
                      case 'estado':
                        _confirmStatus(spa, c);
                      case 'cita':
                        showQuickBookingDialog(context, spa, c);
                    }
                  },
                  itemBuilder: (_) => [
                    _menuItem('ver', Icons.visibility_outlined, 'Ver detalles'),
                    _menuItem('editar', Icons.edit_outlined, 'Editar cliente'),
                    _menuItem(
                      'estado',
                      active ? Icons.toggle_off_outlined : Icons.toggle_on,
                      active ? 'Desactivar cliente' : 'Reactivar cliente',
                    ),
                    const PopupMenuDivider(),
                    _menuItem(
                      'cita',
                      Icons.event_available_outlined,
                      'Agendar nueva cita',
                      color: _P.primary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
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
        Icon(icon, size: 18, color: color ?? _P.textVariant),
        const SizedBox(width: 10),
        Text(
          label,
          style: _sans(
            13,
            color: color ?? _P.text,
            weight: color == null ? FontWeight.w400 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _footer(String text, int page, int pages) {
    Widget nav(
      String label,
      IconData icon,
      bool leading,
      VoidCallback? onTap,
    ) => InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Opacity(
        opacity: onTap == null ? 0.4 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading) Icon(icon, size: 16, color: _P.textVariant),
              Text(label, style: _caption()),
              if (!leading) Icon(icon, size: 16, color: _P.textVariant),
            ],
          ),
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: _P.lowest,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
        border: Border.all(color: _P.low),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 6,
        children: [
          Text(text, style: _sans(11, weight: FontWeight.w500, spacing: 0.3)),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              nav(
                'Anterior',
                Icons.chevron_left,
                true,
                page > 0 ? () => setState(() => _page = page - 1) : null,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '${page + 1}',
                  style: _sans(11, color: _P.text, weight: FontWeight.w600),
                ),
              ),
              nav(
                'Siguiente',
                Icons.chevron_right,
                false,
                page < pages - 1
                    ? () => setState(() => _page = page + 1)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
