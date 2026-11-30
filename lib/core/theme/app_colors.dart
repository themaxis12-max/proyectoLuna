import 'package:flutter/material.dart';

/// Paleta de colores oficial de Luna Spa – "Serene Operational Luxury"
/// Extraída fielmente del sistema de diseño en Stitch
class AppColors {
  // Brand Colors
  static const Color primary = Color(0xFF8B4850); // Deep Dusty Rose
  static const Color primaryLight = Color(0xFFA86068);
  static const Color primaryDark = Color(0xFF652E34);
  static const Color primaryContainer = Color(0xFFFFD9DC);
  static const Color onPrimary = Colors.white;

  // Secondary
  static const Color secondary = Color(0xFF79545E); // Powder Rose Blush
  static const Color secondaryLight = Color(0xFF966C77);
  static const Color secondaryContainer = Color(0xFFFDCED9);

  // Tertiary (Sage / Olive Green accents)
  static const Color tertiary = Color(0xFF55603C);
  static const Color tertiaryContainer = Color(0xFFD8E7BA);
  static const Color onTertiary = Colors.white;

  // Surface & Backgrounds
  static const Color background = Color(0xFFFAF7F6); // Warm porcelain cream
  static const Color surface = Colors.white;
  static const Color surfaceContainerLow = Color(0xFFF7F4F3);
  static const Color surfaceContainer = Color(0xFFF1ECEB);
  static const Color surfaceContainerHigh = Color(0xFFEBE5E4);

  // Midnight Slate Sidebar & Dark Surfaces
  static const Color sidebarBg = Color(0xFF2D3A47);
  static const Color sidebarHover = Color(0xFF384654);
  static const Color sidebarActive = Color(0xFF3E4E5F);
  static const Color sidebarBorder = Color(0xFF3D4B59);
  static const Color sidebarText = Color(0xFFB0BDC9);
  static const Color sidebarTextActive = Colors.white;

  // Text Colors
  static const Color textPrimary = Color(0xFF1F1B1B);
  static const Color textSecondary = Color(0xFF665E5E);
  // Contraste 5.6:1 sobre blanco (antes #9B9091, 3.1:1: no alcanzaba el
  // mínimo de 4.5:1 para texto).
  static const Color textMuted = Color(0xFF6E6566);
  static const Color textInverse = Color(0xFFF5F3F2);

  // Borders & Dividers
  static const Color border = Color(0xFFE8E2DE);
  static const Color borderSubtle = Color(0xFFF2ECE9);
  static const Color borderFocus = Color(0xFF8B4850);

  // Status Badges & Alerts
  // Confirmada / Pagada
  static const Color statusConfirmedBg = Color(0xFFE7F3D6);
  static const Color statusConfirmedText = Color(0xFF285416);

  // Pendiente / Anticipo 30%
  static const Color statusPendingBg = Color(0xFFFEF3D6);
  static const Color statusPendingText = Color(0xFF855302);

  // En curso
  static const Color statusInProgressBg = Color(0xFFDCE8FE);
  static const Color statusInProgressText = Color(0xFF154884);

  // Finalizada
  static const Color statusFinishedBg = Color(0xFFEEEAE9);
  static const Color statusFinishedText = Color(0xFF5B4F51);

  // Cancelada / Error
  static const Color statusCancelledBg = Color(0xFFFFDAD6);
  static const Color statusCancelledText = Color(0xFFBA1A1A);

  // System Error
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
}
