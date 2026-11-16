import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../services/spa_data_service.dart';

/// Formato de montos en pesos: "$45.000".
final money = NumberFormat(r'$#,##0', 'es');

/// Lee un monto escrito por la usuaria: "45.000" se lee como 45000.
/// Cualquier carácter que no sea dígito se ignora; si queda vacío, 0.
double parseMoney(String text) =>
    double.tryParse(text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

/// Minutos desde medianoche a "HH:mm" (pasada la medianoche vuelve a 00).
String formatHm(int minutes) =>
    '${((minutes ~/ 60) % 24).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Suma minutos a una hora "HH:mm" (una hora no válida cuenta como 00:00).
String addMinutes(String hhmm, int duration) =>
    formatHm((SpaDataService.parseMinutes(hhmm) ?? 0) + duration);

/// Franja "inicio - término" de un servicio, e.g. "09:30 - 10:30".
String timeRange(String start, int duration) =>
    '$start - ${addMinutes(start, duration)}';

/// Hora de un [TimeOfDay] como "HH:mm".
String hmOf(TimeOfDay t) => formatHm(t.hour * 60 + t.minute);

/// Hora actual como "HH:mm".
String nowHm() {
  final n = DateTime.now();
  return formatHm(n.hour * 60 + n.minute);
}

/// Primera letra en mayúscula ("lunes" → "Lunes").
String capFirst(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Cada palabra con mayúscula inicial, salvo "de"
/// ("15 de enero de 2026" → "15 de Enero de 2026").
String capWords(String s) => s
    .split(' ')
    .map((w) => w == 'de' || w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
    .join(' ');

/// Iniciales (hasta dos) de un nombre: "Ana María Pérez" → "AM".
String initials(String name) => name
    .trim()
    .split(RegExp(r'\s+'))
    .where((p) => p.isNotEmpty)
    .take(2)
    .map((p) => p[0].toUpperCase())
    .join();
