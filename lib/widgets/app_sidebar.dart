import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/format.dart';
import '../services/auth_service.dart';
import '../services/spa_data_service.dart';
import 'design_scale.dart';
import 'pressable.dart';
import 'modals/change_password_dialog.dart';

/// Barra lateral con el ancho del diseño: 256 px en ventanas anchas y 220 px
/// en las demás (se construyó a 220 px y se amplía con [DesignScale]).
class ScaledSidebar extends StatelessWidget {
  const ScaledSidebar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: MediaQuery.sizeOf(context).width >= 1240 ? 256 : 220,
      child: DesignScale(
        minLogicalWidth: 220,
        maxFactor: 256 / 220,
        child: AppSidebar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onDestinationSelected,
        ),
      ),
    );
  }
}

/// Barra lateral principal (diseño Stitch – "Luna Spa Desktop").
class AppSidebar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const AppSidebar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  static const Color _bg = Color(0xFF2B3845);
  static const Color _divider = Color(0xFF3A4856);
  static const Color _text = Color(0xFFD5DCE4);

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final isAdmin = auth.isAdmin;
    final user = auth.currentUser;

    // Solo se reconstruye cuando cambia la cantidad de solicitudes
    // pendientes, no con cada cambio de la agenda.
    final pendingRequestsCount = context.select<SpaDataService, int>(
      (s) => s.pendingRequestCount,
    );

    // El orden visual sigue el diseño; el índice conserva la pantalla original.
    final items = isAdmin
        ? <_NavEntry>[
            const _NavEntry(Icons.home_outlined, 'Inicio', 0),
            const _NavEntry(Icons.calendar_month_outlined, 'Agenda', 2),
            const _NavEntry(Icons.receipt_long_outlined, 'Citas', 1),
            const _NavEntry(Icons.people_outline, 'Clientes', 3),
            const _NavEntry(Icons.badge_outlined, 'Especialistas', 5),
            const _NavEntry(Icons.spa_outlined, 'Servicios', 4),
            _NavEntry(
              Icons.schedule_outlined,
              'Solicitudes de horarios',
              6,
              badge: pendingRequestsCount > 0 ? pendingRequestsCount : null,
            ),
            const _NavEntry(Icons.bar_chart_rounded, 'Reportes', 7),
          ]
        : const <_NavEntry>[
            _NavEntry(Icons.home_outlined, 'Inicio', 0),
            _NavEntry(Icons.calendar_month_outlined, 'Agenda', 1),
            _NavEntry(
              Icons.edit_calendar_outlined,
              'Solicitar horario fuera',
              2,
            ),
          ];

    final name = user?.name ?? 'Usuario';
    final userInitials = initials(name);

    return Container(
      width: 220,
      color: _bg,
      child: Column(
        children: [
          // Marca
          if (isAdmin) ...[
            _adminBrand(),
            const Divider(color: _divider, height: 1),
            const SizedBox(height: 10),
          ] else ...[
            _specialistBrand(),
            const SizedBox(height: 4),
          ],

          // Navegación
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              children: [
                for (final item in items)
                  _NavItem(
                    entry: item,
                    selected: selectedIndex == item.index,
                    onTap: () => onDestinationSelected(item.index),
                  ),
              ],
            ),
          ),

          // Usuario + cerrar sesión
          if (isAdmin) ...[
            const Divider(color: _divider, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
              child: _userBlock(context, auth, isAdmin, name, userInitials),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _userBlock(context, auth, isAdmin, name, userInitials),
              ),
            ),
        ],
      ),
    );
  }

  Widget _adminBrand() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.spa_outlined,
              color: AppColors.primary,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Luna Spa',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFC77B84),
                    height: 1.1,
                  ),
                ),
                // Antes decía "ESCRITORIO V2.5", una versión de adorno que no
                // coincidía con la del login.
                Text(
                  'ADMINISTRACIÓN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _specialistBrand() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.spa_outlined,
                color: Color(0xFFE7A2AA),
                size: 18,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Luna Spa',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Flexible(
                child: Text(
                  'PORTAL DEL ESPECIALISTA',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFE7A2AA),
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                width: 4,
                height: 4,
                decoration: const BoxDecoration(
                  color: Color(0xFFB9D59A),
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _userBlock(
    BuildContext context,
    AuthService auth,
    bool isAdmin,
    String name,
    String initials,
  ) {
    final user = auth.currentUser;
    return Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: isAdmin
                  ? AppColors.primary
                  : AppColors.primaryContainer,
              child: Text(
                initials.isEmpty ? 'U' : initials,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isAdmin ? Colors.white : AppColors.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  Text(
                    user?.roleDisplayName ?? '',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      color: _text,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: isAdmin ? 12 : 10),
        SizedBox(
          width: double.infinity,
          height: isAdmin ? 28 : 24,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: isAdmin ? _text : Colors.white,
              backgroundColor: isAdmin ? null : const Color(0xFF1E2833),
              side: isAdmin
                  ? const BorderSide(color: _divider)
                  : BorderSide.none,
              padding: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(isAdmin ? 6 : 4),
              ),
            ),
            icon: const Icon(Icons.logout_rounded, size: 12),
            label: Text(
              'Cerrar sesión',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w500,
              ),
            ),
            onPressed: () => _showLogoutDialog(context, auth),
          ),
        ),
        TextButton.icon(
          style: TextButton.styleFrom(
            foregroundColor: isAdmin ? _text : Colors.white70,
            padding: const EdgeInsets.symmetric(vertical: 2),
            minimumSize: const Size(0, 22),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.key_outlined, size: 11),
          label: Text(
            'Cambiar contraseña',
            style: GoogleFonts.plusJakartaSans(fontSize: 9.5),
          ),
          onPressed: () => showChangePasswordDialog(context, auth),
        ),
      ],
    );
  }

  void _showLogoutDialog(BuildContext context, AuthService auth) {
    final spa = context.read<SpaDataService>();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          '¿Cerrar sesión?',
          style: GoogleFonts.playfairDisplay(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Volverás a la pantalla de inicio de sesión.',
          style: GoogleFonts.plusJakartaSans(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              Navigator.of(ctx).pop();
              // Primero terminan los guardados en cola: sin sesión la base
              // ya no los aceptaría y se perderían sin aviso.
              spa.pendingWrites.whenComplete(auth.logout);
            },
            child: const Text('Cerrar Sesión'),
          ),
        ],
      ),
    );
  }
}

class _NavEntry {
  final IconData icon;
  final String label;
  final int index;
  final int? badge;

  const _NavEntry(this.icon, this.label, this.index, {this.badge});
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    final color = selected || _hover ? Colors.white : AppSidebar._text;

    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      // Con ratón o teclado (Tab + Enter), con contorno visible al foco.
      child: Pressable(
        onTap: widget.onTap,
        semanticLabel: widget.entry.label,
        selected: selected,
        focusColor: Colors.white,
        borderRadius: BorderRadius.circular(6),
        onHighlight: (v) => setState(() => _hover = v),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary
                : _hover
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              Icon(widget.entry.icon, size: 15, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.entry.label,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (widget.entry.badge != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : AppColors.primary,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${widget.entry.badge}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.primary : Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
