import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';

/// Colores específicos de la pantalla de inicio (diseño Stitch).
class _LoginPalette {
  static const Color background = Color(0xFFF7F9FD);
  static const Color slate = Color(0xFF263241);
  static const Color rose = AppColors.primary;
  static const Color olive = Color(0xFF55603C);
  static const Color blueSoft = Color(0xFFDCE8FB);
  static const Color blueChip = Color(0xFFEDF2FA);
  static const Color blueInput = Color(0xFFEEF3FC);
  static const Color pinkSoft = Color(0xFFFFE3E7);
  static const Color pinkChip = Color(0xFFFFF1F3);
  static const Color text = Color(0xFF1B2430);
  static const Color textSoft = Color(0xFF5B6472);
  static const Color line = Color(0xFFE3E8EF);
  static const Color green = Color(0xFF4F6B3A);
}

enum _LoginRole { admin, therapist }

TextStyle _serif({
  double size = 16,
  FontWeight weight = FontWeight.w500,
  Color color = _LoginPalette.text,
}) => GoogleFonts.playfairDisplay(
  fontSize: size,
  fontWeight: weight,
  color: color,
);

TextStyle _sans({
  double size = 12,
  FontWeight weight = FontWeight.w400,
  Color color = _LoginPalette.textSoft,
  double? spacing,
  double? height,
}) => GoogleFonts.plusJakartaSans(
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: spacing,
  height: height,
);

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _errorMessage;
  _LoginRole? _selectedRole;

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _errorMessage = 'Por favor ingresa tu correo y contraseña.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await context.read<AuthService>().login(email: email, password: password);
    } on AuthException catch (error) {
      // Sin red o servidor inexistente: mensaje claro en vez del error técnico.
      final offline =
          error.message.contains('SocketException') ||
          error.message.contains('Failed host lookup');
      if (mounted) {
        setState(
          () => _errorMessage = offline
              ? 'No se pudo conectar con el servidor de Luna Spa. Revisa tu conexión a internet e intenta de nuevo.'
              : error.message,
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage =
              'No se pudo conectar con Supabase. Intenta de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  /// Chips de "Acceso rápido para demostración": en depuración entran sin
  /// conexión (la app queda vacía hasta conectar la base de datos); en producción solo rellenan el correo.
  void _quickAccess({required bool admin}) {
    final auth = context.read<AuthService>();
    if (auth.demoAccessAvailable) {
      auth.loginDemo(admin: admin);
    } else {
      setState(
        () => _emailController.text = admin
            ? 'admin@lunaspa.cl'
            : 'm.vega@lunaspa.cl',
      );
    }
  }

  void _selectRole(_LoginRole? role) {
    setState(() {
      _selectedRole = role;
      _errorMessage = null;
      _passwordController.clear();
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _LoginPalette.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: Center(
                child: ConstrainedBox(
                  // 770 × 1,33 ≈ 1024 px, el ancho de las tarjetas del diseño.
                  constraints: const BoxConstraints(maxWidth: 770),
                  child: Column(
                    children: [
                      const _BrandHeader(),
                      const SizedBox(height: 28),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 280),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.03),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: _selectedRole == null
                            ? _RoleSelection(
                                key: const ValueKey('roles'),
                                onSelect: _selectRole,
                              )
                            : _buildLoginForm(_selectedRole!),
                      ),
                      const SizedBox(height: 28),
                      const _StatusBar(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Formulario de acceso
  // ---------------------------------------------------------------------------
  Widget _buildLoginForm(_LoginRole role) {
    final isAdmin = role == _LoginRole.admin;
    final accent = isAdmin ? _LoginPalette.slate : _LoginPalette.rose;

    return ConstrainedBox(
      key: ValueKey(role),
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        children: [
          // Volver + modo
          Row(
            children: [
              _BackButton(onTap: () => _selectRole(null)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _LoginPalette.blueSoft,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  isAdmin ? 'MODO: ADMINISTRADOR' : 'MODO: TERAPEUTA',
                  style: _sans(
                    size: 8.5,
                    weight: FontWeight.w700,
                    color: _LoginPalette.slate,
                    spacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: _LoginPalette.slate.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 5, color: accent),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildFormHeader(isAdmin),
                      const SizedBox(height: 18),
                      if (_errorMessage != null) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.errorContainer,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _errorMessage!,
                            style: _sans(size: 11, color: AppColors.error),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      _fieldLabel(
                        'USUARIO / CORREO LUNA SPA',
                        trailing: Text(
                          'requerido',
                          style: _sans(
                            size: 8.5,
                            color: _LoginPalette.textSoft,
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        style: _sans(size: 11.5, color: _LoginPalette.text),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: _LoginPalette.blueInput,
                          hintText: isAdmin
                              ? 'admin@lunaspa.cl'
                              : 'm.vega@lunaspa.cl',
                          hintStyle: _sans(size: 11.5, color: Colors.black38),
                          prefixIcon: const Icon(
                            Icons.alternate_email,
                            size: 15,
                            color: _LoginPalette.textSoft,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 34,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide: BorderSide(color: accent, width: 1.2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _fieldLabel(
                        'CONTRASEÑA DE ESTACIÓN',
                        trailing: InkWell(
                          onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Contacta a la administración para restablecer tu clave.',
                              ),
                            ),
                          ),
                          child: Text(
                            '¿Olvidaste tu clave?',
                            style: _sans(size: 8.5, color: _LoginPalette.rose),
                          ),
                        ),
                      ),
                      const SizedBox(height: 5),
                      TextField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        onSubmitted: (_) => _submitting ? null : _handleLogin(),
                        style: _sans(size: 11.5, color: _LoginPalette.text),
                        decoration: InputDecoration(
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          hintText: '••••••••••••',
                          hintStyle: _sans(size: 11.5, color: Colors.black45),
                          prefixIcon: const Icon(
                            Icons.key_outlined,
                            size: 15,
                            color: _LoginPalette.rose,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 34,
                          ),
                          suffixIcon: IconButton(
                            splashRadius: 16,
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              size: 15,
                              color: _LoginPalette.textSoft,
                            ),
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                          border: const UnderlineInputBorder(
                            borderSide: BorderSide(color: _LoginPalette.line),
                          ),
                          enabledBorder: const UnderlineInputBorder(
                            borderSide: BorderSide(color: _LoginPalette.line),
                          ),
                          focusedBorder: UnderlineInputBorder(
                            borderSide: BorderSide(color: accent, width: 1.4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _buildQuickAccess(),
                      const SizedBox(height: 22),
                      _SubmitButton(
                        label: _submitting
                            ? 'Ingresando...'
                            : isAdmin
                            ? 'Iniciar Sesión Administrativa'
                            : 'Iniciar Sesión en Mi Agenda',
                        onPressed: _submitting ? null : _handleLogin,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormHeader(bool isAdmin) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isAdmin ? _LoginPalette.blueSoft : _LoginPalette.pinkSoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            isAdmin
                ? Icons.admin_panel_settings_outlined
                : Icons.self_improvement,
            size: 20,
            color: isAdmin ? _LoginPalette.slate : _LoginPalette.rose,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    isAdmin
                        ? 'PERFIL ADMINISTRATIVO GENERAL'
                        : 'PORTAL ESPECIALISTA & CABINAS',
                    style: _sans(
                      size: 8.5,
                      weight: FontWeight.w700,
                      spacing: 0.8,
                      color: isAdmin
                          ? _LoginPalette.rose
                          : _LoginPalette.textSoft,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.verified_user_outlined,
                    size: 10,
                    color: isAdmin
                        ? _LoginPalette.rose
                        : _LoginPalette.textSoft,
                  ),
                ],
              ),
              Text(
                isAdmin ? 'Acceso Administrativo' : 'Acceso Especialista',
                style: _serif(size: 18),
              ),
              Text(
                isAdmin
                    ? 'Control maestro, auditoría financiera y despacho central.'
                    : 'Agenda personalizada, ficha clínica y control de atenciones.',
                style: _sans(size: 10),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _fieldLabel(String text, {Widget? trailing}) {
    return Row(
      children: [
        Text(
          text,
          style: _sans(
            size: 9,
            weight: FontWeight.w700,
            color: _LoginPalette.text,
            spacing: 0.4,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }

  Widget _buildQuickAccess() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 7, 8, 8),
      decoration: BoxDecoration(
        color: _LoginPalette.blueChip,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ACCESO RÁPIDO PARA DEMOSTRACIÓN:',
            style: _sans(
              size: 8,
              weight: FontWeight.w700,
              color: _LoginPalette.text,
              spacing: 0.3,
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              _QuickChip(
                icon: Icons.shield_outlined,
                label: 'Elena Morales (Admin)',
                onTap: () => _quickAccess(admin: true),
              ),
              _QuickChip(
                icon: Icons.self_improvement,
                label: 'Martín Vega (Terapeuta)',
                onTap: () => _quickAccess(admin: false),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// Encabezado de marca
// =============================================================================
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  String _greeting(int hour) {
    if (hour < 12) return 'Buenos días';
    if (hour < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final rawDate = DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES').format(now);
    final date = rawDate[0].toUpperCase() + rawDate.substring(1);
    final shift = now.hour < 14
        ? 'Turno Matutino Activo'
        : 'Turno Vespertino Activo';

    return Column(
      children: [
        // "● ESCRITORIO V2.6 • CONEXIÓN LOCAL SEGURA • 🔒 TLS 1.3"
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _LoginPalette.blueChip,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: _LoginPalette.green,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                'ESCRITORIO V2.6 • CONEXIÓN LOCAL SEGURA',
                style: _sans(
                  size: 8.5,
                  weight: FontWeight.w500,
                  color: _LoginPalette.text,
                  spacing: 0.3,
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: 3,
                height: 3,
                decoration: const BoxDecoration(
                  color: Colors.black26,
                  shape: BoxShape.circle,
                ),
              ),
              const Icon(
                Icons.lock_outline,
                size: 9,
                color: _LoginPalette.textSoft,
              ),
              const SizedBox(width: 3),
              Text('TLS 1.3', style: _sans(size: 8.5)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _LoginPalette.rose,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.spa, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Luna Spa',
                  style: _serif(
                    size: 20,
                    weight: FontWeight.w700,
                    color: Colors.black,
                  ),
                ),
                Text(
                  'SANCTUARY MANAGEMENT SYSTEM',
                  style: _sans(
                    size: 7,
                    weight: FontWeight.w700,
                    color: _LoginPalette.rose,
                    spacing: 0.8,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          '${_greeting(now.hour)}, Bienvenida a Luna Spa',
          textAlign: TextAlign.center,
          style: _serif(size: 15),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Text(
            'Sistema de gestión integral, armonización de cabinas y control operativo de alto estándar.',
            textAlign: TextAlign.center,
            style: _sans(size: 10, height: 1.5),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.calendar_month_outlined,
                size: 12,
                color: _LoginPalette.rose,
              ),
              const SizedBox(width: 6),
              Text(
                date,
                style: _sans(
                  size: 9.5,
                  weight: FontWeight.w600,
                  color: _LoginPalette.text,
                ),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 8),
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: Colors.black26,
                  shape: BoxShape.circle,
                ),
              ),
              const Icon(
                Icons.wb_sunny_outlined,
                size: 12,
                color: _LoginPalette.olive,
              ),
              const SizedBox(width: 6),
              Text(
                shift,
                style: _sans(
                  size: 9.5,
                  weight: FontWeight.w600,
                  color: _LoginPalette.text,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// Selección de perfil
// =============================================================================
class _RoleSelection extends StatelessWidget {
  const _RoleSelection({super.key, required this.onSelect});

  final ValueChanged<_LoginRole> onSelect;

  @override
  Widget build(BuildContext context) {
    final adminCard = _RoleCard(
      role: _LoginRole.admin,
      onTap: () => onSelect(_LoginRole.admin),
    );
    final therapistCard = _RoleCard(
      role: _LoginRole.therapist,
      onTap: () => onSelect(_LoginRole.therapist),
    );
    final adminCardRow = _RoleCard(
      role: _LoginRole.admin,
      expand: true,
      onTap: () => onSelect(_LoginRole.admin),
    );
    final therapistCardRow = _RoleCard(
      role: _LoginRole.therapist,
      expand: true,
      onTap: () => onSelect(_LoginRole.therapist),
    );

    return Column(
      children: [
        Text(
          'PASO 1 DE 2 • IDENTIFICACIÓN',
          style: _sans(
            size: 7.5,
            weight: FontWeight.w600,
            color: _LoginPalette.rose,
            spacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '¿Cómo deseas ingresar hoy?',
          textAlign: TextAlign.center,
          style: _serif(
            size: 19.5,
            weight: FontWeight.w700,
            color: _LoginPalette.text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Selecciona tu perfil de usuario para iniciar sesión en la estación de trabajo asignada.',
          textAlign: TextAlign.center,
          style: _sans(size: 10),
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 620) {
              return Column(
                children: [
                  adminCard,
                  const SizedBox(height: 16),
                  therapistCard,
                ],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: adminCardRow),
                  const SizedBox(width: 16),
                  Expanded(child: therapistCardRow),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.touch_app_outlined,
              size: 12,
              color: _LoginPalette.textSoft,
            ),
            const SizedBox(width: 5),
            Text(
              'Haz clic en tu perfil para cargar las credenciales autenticadas del turno.',
              style: _sans(size: 9, color: _LoginPalette.textSoft),
            ),
          ],
        ),
      ],
    );
  }
}

class _RoleCard extends StatefulWidget {
  const _RoleCard({
    required this.role,
    required this.onTap,
    this.expand = false,
  });

  final _LoginRole role;

  /// Cuando es true (vista en fila) el botón se alinea al fondo de la tarjeta.
  final bool expand;
  final VoidCallback onTap;

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isAdmin = widget.role == _LoginRole.admin;
    final accent = isAdmin ? _LoginPalette.slate : _LoginPalette.rose;
    final softBg = isAdmin ? _LoginPalette.blueSoft : _LoginPalette.pinkSoft;
    final chipBg = isAdmin ? _LoginPalette.blueChip : _LoginPalette.pinkChip;
    const duration = Duration(milliseconds: 220);

    final chips = isAdmin
        ? const [
            (Icons.check_circle_outline, 'Gestión Total'),
            (Icons.trending_up, 'Finanzas & Reportes'),
            (Icons.groups_outlined, 'Control de Equipo'),
          ]
        : const [
            (Icons.event_note_outlined, 'Mi Agenda del Día'),
            (Icons.receipt_long_outlined, 'Cobro de Atenciones'),
            (Icons.chat_bubble_outline, 'Mis Solicitudes'),
          ];

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _hover ? 1.035 : 1.0,
          duration: duration,
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: duration,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: _LoginPalette.slate.withValues(
                    alpha: _hover ? 0.16 : 0.05,
                  ),
                  blurRadius: _hover ? 28 : 10,
                  offset: Offset(0, _hover ? 12 : 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Barra superior en degradado
                AnimatedContainer(
                  duration: duration,
                  height: _hover ? 5 : 4,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isAdmin
                          ? [_LoginPalette.slate, _LoginPalette.rose]
                          : [_LoginPalette.rose, _LoginPalette.olive],
                    ),
                  ),
                ),
                Flexible(
                  fit: widget.expand ? FlexFit.tight : FlexFit.loose,
                  flex: widget.expand ? 1 : 0,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AnimatedContainer(
                              duration: duration,
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: _hover ? accent : softBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isAdmin
                                    ? Icons.admin_panel_settings_outlined
                                    : Icons.self_improvement,
                                size: 18,
                                color: _hover ? Colors.white : accent,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: softBg,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isAdmin
                                    ? 'Nivel Directivo'
                                    : 'Personal Asistencial',
                                style: _sans(
                                  size: 8.5,
                                  weight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        AnimatedDefaultTextStyle(
                          duration: duration,
                          style: _serif(
                            size: 17,
                            color: _hover
                                ? _LoginPalette.rose
                                : _LoginPalette.text,
                          ),
                          child: Text(
                            isAdmin ? 'Administrador' : 'Empleado / Terapeuta',
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isAdmin
                              ? 'Supervisa y gestiona la totalidad de citas, expedientes de clientes, balances financieros y asignaciones de personal del spa.'
                              : 'Accede a tu agenda del día, control de atenciones en cabina, registro de insumos y gestión directa de tratamientos asignados.',
                          style: _sans(size: 9.5, height: 1.55),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [
                            for (final (icon, label) in chips)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: chipBg,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(icon, size: 9, color: accent),
                                    const SizedBox(width: 4),
                                    Text(
                                      label,
                                      style: _sans(
                                        size: 8.5,
                                        color: _LoginPalette.textSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        if (widget.expand) const Spacer(),
                        AnimatedContainer(
                          duration: duration,
                          height: 34,
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(6),
                            boxShadow: [
                              if (!isAdmin || _hover)
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.30),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  isAdmin
                                      ? 'Ingresar como Administrador'
                                      : 'Ingresar como Terapeuta',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: _sans(
                                    size: 11,
                                    weight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.arrow_forward,
                                size: 13,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ],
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

// =============================================================================
// Pequeños componentes
// =============================================================================
class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _LoginPalette.blueChip,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.arrow_back, size: 11, color: _LoginPalette.text),
              const SizedBox(width: 5),
              Text(
                'Volver a selección de perfil',
                style: _sans(
                  size: 9,
                  weight: FontWeight.w600,
                  color: _LoginPalette.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 10, color: _LoginPalette.textSoft),
              const SizedBox(width: 4),
              Text(label, style: _sans(size: 8.5, color: _LoginPalette.text)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubmitButton extends StatefulWidget {
  const _SubmitButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_SubmitButton> createState() => _SubmitButtonState();
}

class _SubmitButtonState extends State<_SubmitButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 36,
          decoration: BoxDecoration(
            color: enabled
                ? (_hover ? AppColors.primaryDark : _LoginPalette.rose)
                : _LoginPalette.rose.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: _LoginPalette.rose.withValues(alpha: 0.30),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                widget.label,
                style: _sans(
                  size: 11.5,
                  weight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.login, size: 14, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Barra de estado inferior y pie de página
// =============================================================================
class _StatusBar extends StatelessWidget {
  const _StatusBar();

  @override
  Widget build(BuildContext context) {
    Widget separator() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Text('|', style: _sans(size: 9, color: AppColors.primaryLight)),
    );

    Widget labeled(String label, String value) => Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$label  ',
            style: _sans(
              size: 8.5,
              weight: FontWeight.w700,
              color: _LoginPalette.text,
            ),
          ),
          TextSpan(text: value, style: _sans(size: 8.5)),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 24,
        runSpacing: 6,
        children: [
          // Wrap: en ventanas angostas baja de línea en vez de desbordarse.
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                  color: _LoginPalette.green,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              labeled('Base de datos:', 'Supabase'),
              separator(),
              const Icon(
                Icons.desktop_windows_outlined,
                size: 10,
                color: _LoginPalette.rose,
              ),
              const SizedBox(width: 5),
              labeled('Terminal:', 'Sanctuary Estación Principal 01'),
            ],
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 4,
            children: [
              const Icon(
                Icons.verified_user,
                size: 10,
                color: _LoginPalette.green,
              ),
              const SizedBox(width: 5),
              Text('Políticas de Privacidad Activas', style: _sans(size: 8.5)),
              separator(),
              Text(
                'Build V2.6.4-Desktop',
                style: _sans(
                  size: 8.5,
                  weight: FontWeight.w700,
                  color: _LoginPalette.text,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

