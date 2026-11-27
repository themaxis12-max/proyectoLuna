// Conversión entre los valores que muestra la app y los que guarda Supabase.
//
// La app trabaja con textos de pantalla ("En curso", "Tarjeta de débito")
// y con fecha + hora "HH:mm" en la hora local del equipo. La base guarda
// valores fijos en minúsculas (`en_proceso`, `tarjeta`) y marcas de tiempo
// con zona horaria. Todo lo que cruza de un lado al otro pasa por aquí.

import '../core/utils/format.dart';
import '../core/utils/spa_clock.dart';
import '../models/appointment_model.dart';
import '../models/appointment_status.dart';
import '../models/client_model.dart';
import '../models/client_package_model.dart';
import '../models/payment_model.dart';
import '../models/promotion_model.dart';
import '../models/schedule_request_model.dart';
import '../models/service_model.dart';
import '../models/staff_payment_model.dart';
import '../models/worker_model.dart';

typedef Row = Map<String, dynamic>;

// ---------------------------------------------------------------------------
// Valores fijos
// ---------------------------------------------------------------------------

const _statusToDb = {
  AppointmentStatus.pending: 'pendiente',
  AppointmentStatus.confirmed: 'confirmada',
  AppointmentStatus.inProgress: 'en_proceso',
  AppointmentStatus.finished: 'finalizada',
  AppointmentStatus.cancelled: 'cancelada',
};

/// Estado de cita de la app → valor de `citas.estado`.
String appointmentStatusToDb(String status) =>
    _statusToDb[status] ??
    (throw ArgumentError('Estado de cita desconocido: $status'));

/// Valor de `citas.estado` → estado de la app. "No asistió" se muestra como
/// cancelada (la app no tiene ese estado aparte).
String appointmentStatusFromDb(String estado) => switch (estado) {
  'pendiente' => AppointmentStatus.pending,
  'confirmada' => AppointmentStatus.confirmed,
  'en_proceso' => AppointmentStatus.inProgress,
  'finalizada' => AppointmentStatus.finished,
  _ => AppointmentStatus.cancelled,
};

/// Método de cobro de la app (texto libre del formulario) → `pagos.metodo`.
String paymentMethodToDb(String method) {
  final m = normalize(method);
  if (m.contains('efectivo')) return 'efectivo';
  if (m.contains('transfer')) return 'transferencia';
  if (m.contains('tarjeta') ||
      m.contains('pos') ||
      m.contains('debito') ||
      m.contains('credito')) {
    return 'tarjeta';
  }
  return 'otro';
}

String paymentMethodFromDb(String metodo) => switch (metodo) {
  'efectivo' => 'Efectivo',
  'transferencia' => 'Transferencia',
  'tarjeta' => 'Tarjeta',
  _ => 'Otro',
};

/// Tipo de pago de la app → `pagos.tipo`. "Saldo Restante" y "Pago Completo"
/// son una liquidación.
String paymentTypeToDb(String type) {
  final t = normalize(type);
  if (t.contains('anticipo')) return 'anticipo';
  if (t.contains('abono')) return 'abono';
  if (t.contains('reembolso')) return 'reembolso';
  return 'liquidacion';
}

/// `pagos.tipo` → texto de la app. Una liquidación que cubre todo el total
/// por sí sola se muestra como "Pago Completo".
String paymentTypeFromDb(String tipo, {bool coversTotal = false}) =>
    switch (tipo) {
      'anticipo' => 'Anticipo',
      'abono' => 'Abono',
      'reembolso' => 'Reembolso',
      _ => coversTotal ? 'Pago Completo' : 'Saldo Restante',
    };

/// Motivo de la solicitud (texto del formulario) → `solicitudes_horario.tipo`.
/// El texto original se guarda aparte, en `categoria`.
String requestTypeToDb(String category) {
  final c = normalize(category);
  if (c.contains('medic') || c.contains('salud')) return 'ausencia';
  if (c.contains('personal') || c.contains('familiar')) return 'permiso';
  if (c.contains('cambio')) return 'cambio';
  return 'otro';
}

String requestStatusToDb(String status) => switch (status) {
  'Aprobada' => 'aprobada',
  'Rechazada' => 'rechazada',
  'Cancelada' => 'cancelada',
  _ => 'pendiente',
};

String requestStatusFromDb(String estado) => switch (estado) {
  'aprobada' => 'Aprobada',
  'rechazada' => 'Rechazada',
  'cancelada' => 'Cancelada',
  _ => 'Pendiente',
};

const _promoTypeToDb = {
  'Paquete de servicios': 'paquete',
  'Descuento %': 'descuento_porcentaje',
  'Descuento fijo': 'descuento_fijo',
  'Beneficio adicional': 'beneficio',
};

String promotionTypeToDb(String type) => _promoTypeToDb[type] ?? 'beneficio';

String promotionTypeFromDb(String tipo) =>
    _promoTypeToDb.entries
        .where((e) => e.value == tipo)
        .map((e) => e.key)
        .firstOrNull ??
    'Beneficio adicional';

/// "Activa" ↔ `activa`, "Programada" ↔ `programada`, etc.
String promotionStatusToDb(String status) => normalize(status);
String promotionStatusFromDb(String estado) => capFirst(estado);

String staffMethodToDb(String method) =>
    normalize(method).contains('efectivo') ? 'efectivo' : 'transferencia';
String staffMethodFromDb(String metodo) =>
    metodo == 'efectivo' ? 'Efectivo' : 'Transferencia';

// ---------------------------------------------------------------------------
// Fechas y horas
// ---------------------------------------------------------------------------

/// Día + "HH:mm" (+ [plusMinutes]) en la hora del spa → marca de tiempo UTC
/// en ISO 8601 para la base.
String toDbTimestamp(DateTime day, String hhmm, {int plusMinutes = 0}) {
  final minutes = (parseMinutes(hhmm) ?? 0) + plusMinutes;
  // DateTime normaliza los minutos que pasan de 60 (o de medianoche).
  return toDbInstant(DateTime(day.year, day.month, day.day, 0, minutes));
}

/// Fecha y hora del spa → marca de tiempo UTC en ISO 8601 para la base.
String toDbInstant(DateTime wall) => SpaClock.toInstant(wall).toIso8601String();

/// Marca de tiempo de la base → fecha y hora del spa.
DateTime fromDbTimestamp(String value) =>
    SpaClock.fromInstant(DateTime.parse(value));

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Hora local "HH:mm" de una marca de tiempo.
String hmOfDate(DateTime d) => formatHm(d.hour * 60 + d.minute);

/// Inicio y fin (exclusivo) de un permiso. Una jornada completa, o una franja
/// que no se entiende, cubre el día entero.
({String inicio, String fin}) requestRangeToDb(ScheduleRequestModel req) {
  final range = parseTimeRange(req.timeSlot);
  final first = dayOf(req.requestDate);
  final last = req.lastDay;
  // Se arma con año/mes/día/minutos (no sumando duraciones) para que un
  // cambio de horario en la computadora no corra las horas.
  final start = DateTime(first.year, first.month, first.day, 0, range?.$1 ?? 0);
  final end = range == null
      ? DateTime(last.year, last.month, last.day + 1)
      : DateTime(last.year, last.month, last.day, 0, range.$2);
  return (inicio: toDbInstant(start), fin: toDbInstant(end));
}

/// Inverso de [requestRangeToDb]: primer día, último día (null si es uno
/// solo) y franja ("Jornada completa" o "HH:mm - HH:mm").
({DateTime first, DateTime? last, String slot}) requestRangeFromDb(
  String inicio,
  String fin,
) {
  final start = fromDbTimestamp(inicio);
  final end = fromDbTimestamp(fin);
  final fullDays =
      start.hour == 0 && start.minute == 0 && end.hour == 0 && end.minute == 0;
  final first = dayOf(start);
  final last = fullDays
      ? DateTime(end.year, end.month, end.day - 1)
      : dayOf(end);
  return (
    first: first,
    last: last == first ? null : last,
    slot: fullDays
        ? 'Jornada completa'
        : '${hmOfDate(start)} - ${hmOfDate(end)}',
  );
}

// ---------------------------------------------------------------------------
// Filas → modelos
// ---------------------------------------------------------------------------

double _num(dynamic v) => switch (v) {
  num n => n.toDouble(),
  String s => double.tryParse(s) ?? 0,
  _ => 0,
};

String _text(dynamic v) => v as String? ?? '';

String? _textOrNull(dynamic v) {
  final s = v as String?;
  return s == null || s.trim().isEmpty ? null : s;
}

/// Texto vacío → null, para no guardar cadenas vacías en la base.
String? emptyToNull(String? s) =>
    s == null || s.trim().isEmpty ? null : s.trim();

Row? _one(dynamic v) => switch (v) {
  Map m => m.cast<String, dynamic>(),
  List l when l.isNotEmpty => (l.first as Map).cast<String, dynamic>(),
  _ => null,
};

/// Lista anidada (modificable: quien la recibe puede ordenarla). Vacía si la
/// relación no vino en la consulta.
List<Row> _many(dynamic v) => [
  if (v is List)
    for (final e in v) (e as Map).cast<String, dynamic>(),
];

/// Fila de `clientes`. Visitas y última visita se calculan con las citas
/// finalizadas (si no hay, la última visita es la fecha de alta).
ClientModel clientFromRow(Row r, {int visits = 0, DateTime? lastVisit}) =>
    ClientModel(
      id: r['id'] as String,
      name: _text(r['nombre']),
      email: _text(r['email']),
      phone: _text(r['telefono']),
      avatarUrl: '',
      status: r['activo'] == false ? 'Inactiva' : 'Activa',
      totalVisits: visits,
      lastVisit: lastVisit ?? fromDbTimestamp(r['creado_en'] as String),
      notes: _textOrNull(r['notas']),
      allergies: _textOrNull(r['alergias']),
      preferences: _textOrNull(r['preferencias']),
    );

Row clientToRow(ClientModel c) => {
  'id': c.id,
  'nombre': c.name.trim(),
  'telefono': emptyToNull(c.phone),
  'email': emptyToNull(c.email),
  'notas': emptyToNull(c.notes),
  'alergias': emptyToNull(c.allergies),
  'preferencias': emptyToNull(c.preferences),
  'activo': c.status != 'Inactiva',
};

/// Fila de `servicios` con `categorias_servicio(nombre)` incluida.
ServiceModel serviceFromRow(Row r) => ServiceModel(
  id: r['id'] as String,
  name: _text(r['nombre']),
  category: _text(_one(r['categorias_servicio'])?['nombre']),
  description: _text(r['descripcion']),
  durationMinutes: (r['duracion_min'] as num).toInt(),
  price: _num(r['precio']),
  isActive: r['activo'] != false,
);

/// Fila de `trabajadores` con `horarios_laborales` y
/// `trabajador_servicio(activo, servicios(nombre))` incluidos.
WorkerModel workerFromRow(Row r, {String defaultHours = ''}) {
  final hours = _many(
    r['horarios_laborales'],
  )..sort((a, b) => (a['dia_semana'] as num).compareTo(b['dia_semana'] as num));
  final specialties = [
    for (final ts in _many(r['trabajador_servicio']))
      if (ts['activo'] != false)
        if (_one(ts['servicios'])?['nombre'] case final String name) name,
  ];
  return WorkerModel(
    id: r['id'] as String,
    name: _text(r['nombre']),
    roleName: _text(r['puesto']),
    email: _text(r['email']),
    phone: _text(r['telefono']),
    avatarUrl: '',
    // La pantalla de especialistas llama "En pausa" a quien no está activo.
    status: r['activo'] == false ? 'En pausa' : 'Activo',
    workingHours: hours.isEmpty
        ? defaultHours
        : '${_hm(hours.first['hora_inicio'])} - ${_hm(hours.first['hora_fin'])}',
    specialties: specialties,
    profileId: r['perfil_id'] as String?,
  );
}

/// "09:00:00" (columna `time`) → "09:00".
String _hm(dynamic time) => formatHm(parseMinutes(_text(time)) ?? 0);

/// Jornada "09:00 - 18:00" → filas de `horarios_laborales` (los 7 días: la
/// app maneja una sola jornada para toda la semana). Vacío si no se entiende.
List<Row> workingHoursToRows(String workerId, String workingHours) {
  final range = parseTimeRange(workingHours);
  if (range == null) return const [];
  return [
    for (var day = 1; day <= 7; day++)
      {
        'trabajador_id': workerId,
        'dia_semana': day,
        'hora_inicio': '${formatHm(range.$1)}:00',
        'hora_fin': '${formatHm(range.$2)}:00',
      },
  ];
}

Row workerToRow(WorkerModel w) => {
  'id': w.id,
  'nombre': w.name.trim(),
  'telefono': emptyToNull(w.phone),
  'email': emptyToNull(w.email),
  'puesto': emptyToNull(w.roleName),
  // "En pausa", "Inactivo" o "Permiso" no reciben citas nuevas.
  'activo': w.isActive,
  'perfil_id': w.profileId,
};

/// Parámetros de `guardar_trabajador`: ficha, jornada (una para los 7 días;
/// null si no se entiende) y servicios, en una sola llamada.
Row workerParams(
  WorkerModel w, {
  required List<String> serviceIds,
  required bool linkChanged,
}) {
  final range = parseTimeRange(w.workingHours);
  return {
    'p_id': w.id,
    'p_nombre': w.name.trim(),
    'p_telefono': emptyToNull(w.phone),
    'p_email': emptyToNull(w.email),
    'p_puesto': emptyToNull(w.roleName),
    'p_activo': w.isActive,
    'p_perfil_id': w.profileId,
    'p_cambiar_perfil': linkChanged,
    'p_hora_inicio': range == null ? null : '${formatHm(range.$1)}:00',
    'p_hora_fin': range == null ? null : '${formatHm(range.$2)}:00',
    'p_servicios': serviceIds,
  };
}

/// Fila de `pagos` → modelo. [coversTotal] decide si una liquidación se
/// muestra como "Pago Completo".
PaymentModel paymentFromRow(Row p, {bool coversTotal = false}) => PaymentModel(
  id: p['id'] as String,
  appointmentId: p['cita_id'] as String,
  amount: _num(p['monto']),
  paymentMethod: paymentMethodFromDb(_text(p['metodo'])),
  type: paymentTypeFromDb(_text(p['tipo']), coversTotal: coversTotal),
  date: fromDbTimestamp(p['fecha_pago'] as String),
  receiptNumber: _text(p['referencia']),
  notes: _textOrNull(p['notas']),
  pendingValidation: p['estado'] == 'por_validar',
);

/// Fila de `citas` con `clientes`, `cabinas`, `pagos` y
/// `cita_servicios(..., servicios(nombre, categorias_servicio(nombre)),
/// trabajadores(nombre))` incluidos. La app muestra un servicio por cita: se
/// toma el primero para nombre y especialista, y se suman precio y duración.
AppointmentModel appointmentFromRow(Row r) {
  final start = fromDbTimestamp(r['inicio'] as String);
  final end = fromDbTimestamp(r['fin'] as String);
  final items = _many(r['cita_servicios'])
    ..sort((a, b) => _text(a['inicio']).compareTo(_text(b['inicio'])));
  final first = items.firstOrNull;
  final service = _one(first?['servicios']);
  final client = _one(r['clientes']);
  final total = items.fold<double>(0, (s, i) => s + _num(i['precio_acordado']));
  final duration = items.isEmpty
      ? end.difference(start).inMinutes
      : items.fold<int>(0, (s, i) => s + (i['duracion_min'] as num).toInt());

  final rows = _many(r['pagos']).where((p) => p['estado'] != 'anulado').toList()
    ..sort((a, b) => _text(a['fecha_pago']).compareTo(_text(b['fecha_pago'])));
  final paid = rows.fold<double>(
    0,
    (s, p) =>
        s + (p['tipo'] == 'reembolso' ? -_num(p['monto']) : _num(p['monto'])),
  );
  final estado = _text(r['estado']);
  final startedAt = r['inicio_real'] as String?;
  final finishedAt = r['fin_real'] as String?;

  return AppointmentModel(
    id: r['id'] as String,
    clientId: client?['id'] as String? ?? r['cliente_id'] as String?,
    clientName: _text(client?['nombre']),
    clientPhone: _text(client?['telefono']),
    clientEmail: _text(client?['email']),
    clientAvatar: '',
    serviceName: _text(service?['nombre']),
    serviceCategory: _text(_one(service?['categorias_servicio'])?['nombre']),
    durationMinutes: duration,
    totalAmount: total,
    workerName: _text(_one(first?['trabajadores'])?['nombre']),
    workerId: first?['trabajador_id'] as String?,
    serviceId: first?['servicio_id'] as String?,
    workerAvatar: '',
    date: dayOf(start),
    time: hmOfDate(start),
    status: appointmentStatusFromDb(estado),
    amountPaid: paid.clamp(0, total),
    cabinNumber: _text(_one(r['cabinas'])?['nombre']),
    notes: _text(r['notas']),
    cancellationReason: estado == 'no_asistio'
        ? 'No asistió'
        : _textOrNull(r['motivo_cancelacion']),
    payments: [
      for (final p in rows)
        paymentFromRow(
          p,
          coversTotal: rows.length == 1 && _num(p['monto']) >= total,
        ),
    ],
    startedAt: startedAt == null ? null : hmOfDate(fromDbTimestamp(startedAt)),
    finishedAt: finishedAt == null
        ? null
        : hmOfDate(fromDbTimestamp(finishedAt)),
    needsReassignment: r['por_reasignar'] == true,
    packageId: _one(r['paquete_consumos'])?['paquete_id'] as String?,
  );
}

/// Fila de `solicitudes_horario` con la especialista (`trabajador`) y la
/// sustituta (`reemplazo`) incluidas.
ScheduleRequestModel requestFromRow(Row r) {
  final range = requestRangeFromDb(r['inicio'] as String, r['fin'] as String);
  final worker = _one(r['trabajador']);
  return ScheduleRequestModel(
    id: r['id'] as String,
    workerId: r['trabajador_id'] as String,
    workerName: _text(worker?['nombre']),
    workerAvatar: '',
    workerRole: _text(worker?['puesto']),
    requestDate: range.first,
    endDate: range.last,
    timeSlot: range.slot,
    reasonCategory: _text(r['categoria']).isEmpty
        ? capFirst(_text(r['tipo']))
        : _text(r['categoria']),
    justification: _text(r['motivo']),
    status: requestStatusFromDb(_text(r['estado'])),
    reassignedWorkerName: _textOrNull(_one(r['reemplazo'])?['nombre']),
    createdAt: fromDbTimestamp(r['creado_en'] as String),
    adminResponse: _textOrNull(r['respuesta_admin']),
  );
}

/// Fila de `promociones` con `promocion_servicios(servicios(nombre))`.
PromotionModel promotionFromRow(Row r) => PromotionModel(
  id: r['id'] as String,
  name: _text(r['nombre']),
  description: _text(r['descripcion']),
  type: promotionTypeFromDb(_text(r['tipo'])),
  serviceNames: [
    for (final ps in _many(r['promocion_servicios']))
      if (_one(ps['servicios'])?['nombre'] case final String name) name,
  ],
  normalPrice: _num(r['precio_normal']),
  finalPrice: _num(r['precio_final']),
  startDate: DateTime.parse(r['vigente_desde'] as String),
  endDate: DateTime.parse(r['vigente_hasta'] as String),
  status: promotionStatusFromDb(_text(r['estado'])),
  conditions: _text(r['condiciones']),
  sessions: {
    for (final ps in _many(r['promocion_servicios']))
      if (_one(ps['servicios'])?['nombre'] case final String name)
        name: (ps['sesiones'] as num?)?.toInt() ?? 1,
  },
);

/// Fila de `paquetes_cliente` con `paquete_cliente_servicios(servicio_id,
/// sesiones, servicios(nombre))` y `paquete_consumos(servicio_id)`.
ClientPackageModel clientPackageFromRow(Row r) {
  final used = <String, int>{};
  for (final c in _many(r['paquete_consumos'])) {
    final id = c['servicio_id'] as String;
    used[id] = (used[id] ?? 0) + 1;
  }
  return ClientPackageModel(
    id: r['id'] as String,
    clientId: r['cliente_id'] as String,
    promotionId: r['promocion_id'] as String?,
    name: _text(r['nombre']),
    price: _num(r['precio']),
    paymentMethod: paymentMethodFromDb(_text(r['metodo'])),
    soldAt: fromDbTimestamp(r['vendido_en'] as String),
    active: r['estado'] != 'anulado',
    items: [
      for (final s in _many(r['paquete_cliente_servicios']))
        PackageItem(
          serviceId: s['servicio_id'] as String,
          serviceName: _text(_one(s['servicios'])?['nombre']),
          sessions: (s['sesiones'] as num).toInt(),
          used: used[s['servicio_id']] ?? 0,
        ),
    ],
  );
}

String _date(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

Row promotionToRow(PromotionModel p) => {
  'id': p.id,
  'nombre': p.name.trim(),
  'descripcion': emptyToNull(p.description),
  'tipo': promotionTypeToDb(p.type),
  'precio_normal': p.normalPrice,
  'precio_final': p.finalPrice,
  'vigente_desde': _date(p.startDate),
  'vigente_hasta': _date(p.endDate),
  'estado': promotionStatusToDb(p.status),
  'condiciones': emptyToNull(p.conditions),
};

/// Parámetros de `guardar_promocion`: la fila de [promotionToRow] con
/// prefijo `p_`, más sus servicios.
/// Parámetros de `guardar_promocion`. [sessions] va en el mismo orden que
/// [serviceIds] (sesiones de cada servicio en un paquete).
Row promotionParams(
  PromotionModel p, {
  required List<String> serviceIds,
  List<int>? sessions,
}) => {
  for (final e in promotionToRow(p).entries) 'p_${e.key}': e.value,
  'p_servicios': serviceIds,
  'p_sesiones': ?sessions,
};

/// Fila de `pagos_personal` con `trabajadores(nombre)`.
StaffPaymentModel staffPaymentFromRow(Row r) => StaffPaymentModel(
  id: r['id'] as String,
  workerName: _text(_one(r['trabajadores'])?['nombre']),
  concept: _text(r['concepto']),
  method: staffMethodFromDb(_text(r['metodo'])),
  amount: _num(r['monto']),
  date: fromDbTimestamp(r['fecha_pago'] as String),
  status: r['estado'] == 'anulado' ? 'Anulado' : 'Pagado',
);
