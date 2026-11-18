import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Reloj del spa: fechas y horas en la zona horaria del spa
/// (`configuracion_spa.zona_horaria`), no en la de la computadora.
///
/// La app maneja fechas como `DateTime` "de pared" (año, mes, día, hora y
/// minuto tal como se ven en el spa). Así, aunque una computadora tenga mal
/// configurada la zona horaria, todas ven y guardan las mismas horas.
///
/// Mientras no se llame a [init] (por ejemplo en las pruebas) se usa la zona
/// de la computadora.
abstract final class SpaClock {
  /// Zona del spa si la base no dice otra.
  static const defaultZone = 'America/Hermosillo';

  static tz.Location? _location;

  /// Carga la base de zonas horarias y fija la zona del spa por omisión.
  static void init() {
    tzdata.initializeTimeZones();
    _location = tz.getLocation(defaultZone);
  }

  /// Cambia a la zona [name] (p. ej. 'America/Hermosillo'). Devuelve false
  /// y conserva la actual si el nombre no existe o [init] no se llamó.
  static bool setZone(String? name) {
    if (_location == null || name == null || name.trim().isEmpty) return false;
    try {
      _location = tz.getLocation(name.trim());
      return true;
    } on tz.LocationNotFoundException {
      return false;
    }
  }

  /// Nombre de la zona en uso (null: la de la computadora).
  static String? get zoneName => _location?.name;

  /// Fecha y hora actuales en el spa.
  static DateTime now() {
    final loc = _location;
    if (loc == null) return DateTime.now();
    return _wall(tz.TZDateTime.now(loc));
  }

  /// Hoy en el spa (a medianoche).
  static DateTime today() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Instante (de la base, en UTC) → fecha y hora del spa.
  static DateTime fromInstant(DateTime instant) {
    final loc = _location;
    if (loc == null) return instant.toLocal();
    return _wall(tz.TZDateTime.from(instant, loc));
  }

  /// Fecha y hora del spa → instante en UTC para la base.
  static DateTime toInstant(DateTime wall) {
    final loc = _location;
    if (loc == null) {
      return DateTime(
        wall.year,
        wall.month,
        wall.day,
        wall.hour,
        wall.minute,
        wall.second,
      ).toUtc();
    }
    return tz.TZDateTime(
      loc,
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      wall.second,
    ).toUtc();
  }

  /// Indica si la computadora está en la misma zona que el spa (misma
  /// diferencia con UTC en este momento).
  static bool get deviceMatchesSpa {
    final loc = _location;
    if (loc == null) return true;
    return DateTime.now().timeZoneOffset ==
        tz.TZDateTime.now(loc).timeZoneOffset;
  }

  static DateTime _wall(tz.TZDateTime t) => DateTime(
    t.year,
    t.month,
    t.day,
    t.hour,
    t.minute,
    t.second,
    t.millisecond,
  );

  /// Solo para pruebas: vuelve a usar la zona de la computadora.
  static void resetForTests() => _location = null;
}
