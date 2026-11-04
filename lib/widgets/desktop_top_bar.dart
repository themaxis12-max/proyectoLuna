import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_colors.dart';

/// Barra superior del escritorio (diseño Stitch):
/// "Luna Spa Desktop | ● EN LÍNEA" a la izquierda; fecha, notificaciones y
/// avatar a la derecha.
class DesktopTopBar extends StatelessWidget {
  const DesktopTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    final raw = DateFormat("EEEE, d 'de' MMMM 'de' y", 'es_ES')
        .format(DateTime.now());
    // "Martes, 24 de Octubre de 2024"
    final date = raw
        .split(' ')
        .map(
          (w) => w == 'de' || w.isEmpty ? w : w[0].toUpperCase() + w.substring(1),
        )
        .join(' ');

    return Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      color: const Color(0xFFF4F7FB),
      child: Row(
        children: [
          Text(
            'Luna Spa Desktop',
            style: GoogleFonts.playfairDisplay(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF1B2430),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            width: 1,
            height: 14,
            color: const Color(0xFFCBD3DD),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFE5EDD6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 5,
                  height: 5,
                  decoration: const BoxDecoration(
                    color: Color(0xFF3F5A2A),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  'EN LÍNEA / CONEXIÓN LOCAL ACTIVA',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF3F5A2A),
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          const Icon(
            Icons.calendar_today_outlined,
            size: 12,
            color: Color(0xFF5B6472),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              date,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                color: const Color(0xFF5B6472),
              ),
            ),
          ),
          const SizedBox(width: 14),
          IconButton(
            tooltip: 'Notificaciones',
            visualDensity: VisualDensity.compact,
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('No hay notificaciones críticas pendientes.'),
                duration: Duration(seconds: 2),
              ),
            ),
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  size: 18,
                  color: Color(0xFF1B2430),
                ),
                Positioned(
                  right: 0,
                  top: -1,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFF4F7FB)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const CircleAvatar(
            radius: 13,
            backgroundColor: AppColors.primary,
            child: Icon(Icons.person, size: 15, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

