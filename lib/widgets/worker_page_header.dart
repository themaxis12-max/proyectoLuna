import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';

/// Encabezado de las páginas internas del especialista (diseño Stitch):
/// etiqueta superior, título serif, subtítulo y botón "Volver a Inicio".
class WorkerPageHeader extends StatelessWidget {
  const WorkerPageHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.onBack,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow.toUpperCase(),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 8,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF1B2430),
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  color: const Color(0xFF5B6472),
                ),
              ),
            ],
          ),
        ),
        if (onBack != null) ...[
          const SizedBox(width: 16),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: WorkerSoftButton(
              icon: Icons.arrow_back,
              label: 'Volver a Inicio',
              onTap: onBack!,
            ),
          ),
        ],
      ],
    );
  }
}

/// Botón celeste suave con resaltado al pasar el cursor.
class WorkerSoftButton extends StatefulWidget {
  const WorkerSoftButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  @override
  State<WorkerSoftButton> createState() => _WorkerSoftButtonState();
}

class _WorkerSoftButtonState extends State<WorkerSoftButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    const text = Color(0xFF1B2430);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _hover ? const Color(0xFFD3E0F5) : const Color(0xFFE1E9F8),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 13, color: text),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: GoogleFonts.plusJakartaSans(fontSize: 11, color: text),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón principal rosado con resaltado al pasar el cursor.
class WorkerPrimaryButton extends StatefulWidget {
  const WorkerPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.bold = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  final bool bold;

  @override
  State<WorkerPrimaryButton> createState() => _WorkerPrimaryButtonState();
}

class _WorkerPrimaryButtonState extends State<WorkerPrimaryButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _hover
                ? Color.lerp(AppColors.primary, Colors.black, 0.12)
                : AppColors.primary,
            borderRadius: BorderRadius.circular(6),
            boxShadow: _hover
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 13, color: Colors.white),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: Colors.white,
                  fontWeight: widget.bold ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Tarjeta que se resalta al pasar el cursor: se eleva levemente y gana
/// sombra. Dibuja su propio fondo, borde y radio.
class HoverCard extends StatefulWidget {
  const HoverCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.gradient,
    this.radius = 8,
    this.padding,
    this.border,
    this.leftAccent,
    this.shadowColor = const Color(0xFF1B2430),
  });

  final Widget child;
  final Color color;
  final Gradient? gradient;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final BoxBorder? border;
  final Color? leftAccent;
  final Color shadowColor;

  @override
  State<HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<HoverCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    Widget content = widget.child;
    if (widget.padding != null || widget.leftAccent != null) {
      content = Container(
        padding: widget.padding,
        decoration: widget.leftAccent == null
            ? null
            : BoxDecoration(
                border: Border(
                  left: BorderSide(color: widget.leftAccent!, width: 3),
                ),
              ),
        child: content,
      );
    }

    content = _HoverScope(hovered: _hover, child: content);

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: widget.gradient == null ? widget.color : null,
          gradient: widget.gradient,
          borderRadius: BorderRadius.circular(widget.radius),
          border: widget.border,
          boxShadow: [
            BoxShadow(
              color: widget.shadowColor.withValues(alpha: _hover ? 0.12 : 0.03),
              blurRadius: _hover ? 16 : 8,
              offset: Offset(0, _hover ? 6 : 2),
            ),
          ],
        ),
        child: content,
      ),
    );
  }
}

/// Comparte con los hijos si la [HoverCard] más cercana está resaltada.
class _HoverScope extends InheritedWidget {
  const _HoverScope({required this.hovered, required super.child});

  final bool hovered;

  @override
  bool updateShouldNotify(_HoverScope old) => old.hovered != hovered;
}

/// Envuelve el ícono de una tarjeta: crece un poco cuando la [HoverCard]
/// que lo contiene está resaltada.
class HoverGrow extends StatelessWidget {
  const HoverGrow({super.key, required this.child, this.scale = 1.12});

  final Widget child;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final hovered =
        context.dependOnInheritedWidgetOfExactType<_HoverScope>()?.hovered ??
        false;
    return AnimatedScale(
      scale: hovered ? scale : 1,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutBack,
      child: child,
    );
  }
}

/// Aviso oscuro flotante en la esquina inferior derecha.
void showWorkerToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  final width = MediaQuery.sizeOf(context).width;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: const Color(0xFF1B2430),
        elevation: 4,
        duration: const Duration(seconds: 2),
        margin: EdgeInsets.only(
          left: (width - 260).clamp(16, double.infinity).toDouble(),
          right: 20,
          bottom: 20,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        content: Row(
          children: [
            const Icon(Icons.info_outline, size: 14, color: Color(0xFFE5EDD6)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
}
