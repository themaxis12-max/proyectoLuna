import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../core/theme/app_colors.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final Color? backgroundColor;
  final Color? textColor;

  const StatusBadge({
    super.key,
    required this.label,
    this.backgroundColor,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;

    if (backgroundColor != null && textColor != null) {
      bg = backgroundColor!;
      fg = textColor!;
    } else {
      switch (label.toLowerCase()) {
        case 'confirmada':
        case 'pagado':
        case 'al día':
        case 'activo':
        case 'activa':
        case 'aprobada':
          bg = AppColors.statusConfirmedBg;
          fg = AppColors.statusConfirmedText;
          break;
        case 'pendiente':
        case 'anticipo 30%':
        case 'permiso':
          bg = AppColors.statusPendingBg;
          fg = AppColors.statusPendingText;
          break;
        case 'en curso':
          bg = AppColors.statusInProgressBg;
          fg = AppColors.statusInProgressText;
          break;
        case 'finalizada':
        case 'inactivo':
        case 'inactiva':
          bg = AppColors.statusFinishedBg;
          fg = AppColors.statusFinishedText;
          break;
        case 'cancelada':
        case 'rechazada':
          bg = AppColors.statusCancelledBg;
          fg = AppColors.statusCancelledText;
          break;
        default:
          bg = AppColors.surfaceContainer;
          fg = AppColors.textSecondary;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
