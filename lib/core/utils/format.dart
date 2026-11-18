import 'spa_clock.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Convierte "09:30" (o "09:30:00", como lo entrega Postgres) en minutos
/// desde medianoche; los segundos se ignoran. Null si no es válido.
int? parseMinutes(String hhmm) {
  final m = RegExp(r'^\s*(\d{1,2}):(\d{2})(?::\d{2})?\s*$').firstMatch(hhmm);
  if (m == null) return null;
  final h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  if (h > 23 || min > 59) return null;
  return h * 60 + min;
}

/// Lee una franja como "14:00 a 17:00" o "14:00 - 18:00 (Tarde)".
/// Devuelve (inicio, fin) en minutos, o null si no se entiende.
(int, int)? parseTimeRange(String slot) {
  final m = RegExp(
    r'(\d{1,2}:\d{2})\s*(?:-|a|–|hasta)\s*(\d{1,2}:\d{2})',
  ).firstMatch(slot);
  if (m == null) return null;
  final start = parseMinutes(m.group(1)!);
  final end = parseMinutes(m.group(2)!);
  if (start == null || end == null || end <= start) return null;
  return (start, end);
}

/// Texto en minúsculas y sin tildes, para búsquedas ("Martín" → "martin").
String normalize(String s) {
  const from = 'áéíóúüñÁÉÍÓÚÜÑ';
  const to = 'aeiouunaeiouun';
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    buf.write(i == -1 ? ch : to[i]);
  }
  return buf.toString().toLowerCase();
}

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
    formatHm((parseMinutes(hhmm) ?? 0) + duration);

/// Franja "inicio - término" de un servicio, e.g. "09:30 - 10:30".
String timeRange(String start, int duration) =>
    '$start - ${addMinutes(start, duration)}';

/// Hora de un [TimeOfDay] como "HH:mm".
String hmOf(TimeOfDay t) => formatHm(t.hour * 60 + t.minute);

/// La fecha más tardía de las dos (p. ej., límite de un selector de fecha).
DateTime laterDate(DateTime a, DateTime b) => a.isAfter(b) ? a : b;

/// Hora actual como "HH:mm".
String nowHm() {
  final n = SpaClock.now();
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
