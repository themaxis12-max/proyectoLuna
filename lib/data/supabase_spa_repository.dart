import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/spa_clock.dart';
import '../models/appointment_model.dart';
import '../models/client_model.dart';
import '../models/payment_model.dart';
import '../models/promotion_model.dart';
import '../models/schedule_request_model.dart';
import '../models/service_model.dart';
import '../models/staff_payment_model.dart';
import '../models/worker_model.dart';
import 'db_mappers.dart';
import 'spa_repository.dart';

/// [SpaRepository] sobre el proyecto de Supabase. Las reglas que deben
/// cumplirse aunque dos equipos guarden a la vez (traslapes, saldo, estados)
/// las valida la base; aquí solo se traducen los datos.
class SupabaseSpaRepository implements SpaRepository {
  SupabaseSpaRepository(this._db);

  final SupabaseClient _db;

  /// Nombre → id, llenados en [loadAll] para traducir lo que la app guarda
  /// por nombre.
  final Map<String, String> _cabinIds = {};
  final Map<String, String> _categoryIds = {};

  static const _appointmentSelect =
      '*, clientes(id, nombre, telefono, email), cabinas(nombre), pagos(*), '
      'paquete_consumos(paquete_id), '
      'cita_servicios(inicio, precio_acordado, duracion_min, servicio_id, trabajador_id, '
      'servicios(nombre, categorias_servicio(nombre)), trabajadores(nombre))';

  static const _packageSelect =
      '*, paquete_cliente_servicios(servicio_id, sesiones, servicios(nombre)), '
      'paquete_consumos(servicio_id, cita_id)';

  static const _requestSelect =
      '*, trabajador:trabajadores!solicitudes_horario_trabajador_id_fkey(nombre, puesto), '
      'reemplazo:trabajadores!solicitudes_horario_reemplazo_trabajador_id_fkey(nombre)';

  @override
  Future<SpaSnapshot> loadAll() async {
    final results = await Future.wait([
      _db.from('clientes').select().order('nombre'),
      _db
          .from('servicios')
          .select('*, categorias_servicio(nombre)')
          .order('nombre'),
      _db
          .from('trabajadores')
          .select(
            '*, horarios_laborales(*), trabajador_servicio(activo, servicios(nombre))',
          )
          .order('nombre'),
      _db
          .from('citas')
          .select(_appointmentSelect)
          .order('inicio', ascending: false),
      _db
          .from('solicitudes_horario')
          .select(_requestSelect)
          .order('creado_en', ascending: false),
      _db
          .from('promociones')
          .select('*, promocion_servicios(sesiones, servicios(nombre))')
          .order('creado_en', ascending: false),
      _db
          .from('pagos_personal')
          .select('*, trabajadores(nombre)')
          .eq('estado', 'pagado')
          .order('fecha_pago', ascending: false),
      _db.from('cabinas').select().eq('activo', true).order('orden'),
      _db
          .from('categorias_servicio')
          .select('id, nombre, activo')
          .order('nombre'),
      _db.from('configuracion_spa').select().maybeSingle(),
      // RLS: la administración ve todas las cuentas; una especialista, la suya.
      _db
          .from('perfiles')
          .select('id, nombre, activo')
          .eq('rol', 'trabajador')
          .order('nombre'),
      // Paquetes vendidos (solo los ve la administración).
      _db
          .from('paquetes_cliente')
          .select(_packageSelect)
          .order('vendido_en', ascending: false),
    ]);

    final cabins = results[7] as List<Row>;
    _cabinIds
      ..clear()
      ..addEntries(
        cabins.map((c) => MapEntry(c['nombre'] as String, c['id'] as String)),
      );
    _categoryIds
      ..clear()
      ..addEntries(
        (results[8] as List<Row>).map(
          (c) => MapEntry(c['nombre'] as String, c['id'] as String),
        ),
      );

    final config = results[9] as Row?;
    // La zona del spa se fija antes de convertir las fechas de las filas.
    SpaClock.setZone(config?['zona_horaria'] as String?);
    final defaultHours = config == null
        ? ''
        : '${formatTime(config['hora_apertura'])} - ${formatTime(config['hora_cierre'])}';

    final appointments = (results[3] as List<Row>)
        .map(appointmentFromRow)
        .toList();

    // Visitas: citas finalizadas de cada clienta.
    final visits = <String, int>{};
    final lastVisit = <String, DateTime>{};
    for (final a in appointments) {
      final id = a.clientId;
      if (id == null || a.status != 'Finalizada') continue;
      visits[id] = (visits[id] ?? 0) + 1;
      final last = lastVisit[id];
      if (last == null || a.date.isAfter(last)) lastVisit[id] = a.date;
    }

    return SpaSnapshot(
      clients: [
        for (final r in results[0] as List<Row>)
          clientFromRow(
            r,
            visits: visits[r['id']] ?? 0,
            lastVisit: lastVisit[r['id']],
          ),
      ],
      services: (results[1] as List<Row>).map(serviceFromRow).toList(),
      workers: [
        for (final r in results[2] as List<Row>)
          workerFromRow(r, defaultHours: defaultHours),
      ],
      appointments: appointments,
      scheduleRequests: (results[4] as List<Row>).map(requestFromRow).toList(),
      promotions: (results[5] as List<Row>).map(promotionFromRow).toList(),
      staffPayments: (results[6] as List<Row>)
          .map(staffPaymentFromRow)
          .toList(),
      cabins: [for (final c in cabins) c['nombre'] as String],
      categories: [
        for (final c in results[8] as List<Row>)
          if (c['activo'] != false) c['nombre'] as String,
      ],
      staffAccounts: [
        for (final p in results[10] as List<Row>)
          StaffAccount(
            id: p['id'] as String,
            name: p['nombre'] as String? ?? '',
            active: p['activo'] != false,
          ),
      ],
      packages: (results[11] as List<Row>).map(clientPackageFromRow).toList(),
    );
  }

  @override
  Future<void> createStaffAccount({
    required String workerId,
    required String email,
    required String password,
  }) async {
    // La función del servidor tiene la clave secreta necesaria para crear
    // usuarios (ver supabase/functions/crear-cuenta-trabajador).
    await _invoke('crear-cuenta-trabajador', {
      'trabajador_id': workerId,
      'email': email,
      'password': password,
    });
  }

  @override
  Future<void> resetStaffPassword({
    required String workerId,
    required String password,
  }) => _invoke('restablecer-contrasena-trabajador', {
    'trabajador_id': workerId,
    'password': password,
  });

  /// Llama a una función del servidor; si responde con error, lanza su
  /// mensaje (ya viene en español).
  Future<void> _invoke(String function, Map<String, dynamic> body) async {
    try {
      await _db.functions.invoke(function, body: body);
    } on FunctionException catch (e) {
      final details = e.details;
      final message = details is Map ? details['error'] as String? : null;
      throw StateError(
        message ??
            (e.status == 404
                ? 'la función "$function" no está instalada en Supabase.'
                : 'el servidor respondió ${e.status}.'),
      );
    }
  }

  @override
  void Function() listenForChanges(void Function(SpaChange change) onChange) {
    // Un solo canal para todo el esquema: cualquier cambio visible para la
    // cuenta (RLS) dispara la recarga. Las tablas publicadas están en las
    // migraciones realtime_operacion y guardado_en_un_paso.
    final channel = _db
        .channel('luna-spa-cambios')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          callback: (payload) => onChange(changeOf(payload)),
        )
        .subscribe();
    return () => _db.removeChannel(channel);
  }

  /// Traduce un aviso de Realtime: en citas, sus servicios y sus pagos se
  /// identifica la cita para recargar solo esa. (De un borrado solo llega
  /// la llave: sin cita_id se recarga todo.)
  static SpaChange changeOf(PostgresChangePayload payload) {
    final record = payload.newRecord.isNotEmpty
        ? payload.newRecord
        : payload.oldRecord;
    final id = switch (payload.table) {
      'citas' => record['id'],
      'cita_servicios' || 'pagos' || 'paquete_consumos' => record['cita_id'],
      _ => null,
    };
    return SpaChange(payload.table, appointmentId: id is String ? id : null);
  }

  @override
  Future<List<AppointmentModel>> loadAppointments(List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _db
        .from('citas')
        .select(_appointmentSelect)
        .inFilter('id', ids);
    return rows.map(appointmentFromRow).toList();
  }

  /// "10:00:00" → "10:00".
  static String formatTime(dynamic t) {
    final s = t as String? ?? '';
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  @override
  Future<void> saveClient(ClientModel client) =>
      _db.from('clientes').upsert(clientToRow(client));

  @override
  Future<void> saveService(ServiceModel service) async {
    await _db.from('servicios').upsert({
      'id': service.id,
      'categoria_id': await _categoryId(service.category),
      'nombre': service.name.trim(),
      'descripcion': emptyToNull(service.description),
      'precio': service.price,
      'duracion_min': service.durationMinutes,
      'activo': service.isActive,
    });
  }

  /// Id de la categoría; la crea si es nueva.
  Future<String> _categoryId(String name) async {
    final clean = name.trim().isEmpty ? 'General' : name.trim();
    final known = _categoryIds[clean];
    if (known != null) return known;
    final row = await _db
        .from('categorias_servicio')
        .upsert({'nombre': clean}, onConflict: 'nombre')
        .select('id')
        .single();
    return _categoryIds[clean] = row['id'] as String;
  }

  @override
  Future<void> saveWorker(
    WorkerModel worker, {
    required List<String> serviceIds,
    bool linkChanged = false,
  }) => _db.rpc(
    'guardar_trabajador',
    params: workerParams(
      worker,
      serviceIds: serviceIds,
      linkChanged: linkChanged,
    ),
  );

  @override
  Future<void> saveAppointment(AppointmentDraft d) async {
    final cabinId = _cabinIds[d.cabinName];
    await _db.rpc(
      'guardar_cita',
      params: {
        'p_id': d.id,
        'p_cliente_id': d.clientId,
        'p_servicio_id': d.serviceId,
        'p_trabajador_id': d.workerId,
        'p_cabina_id': cabinId,
        'p_inicio': toDbTimestamp(d.day, d.time),
        'p_fin': toDbTimestamp(d.day, d.time, plusMinutes: d.durationMinutes),
        'p_precio': d.price,
        'p_estado': appointmentStatusToDb(d.status),
        'p_notas': emptyToNull(d.notes),
      },
    );
  }

  @override
  Future<void> setAppointmentStatus(
    String id,
    String status, {
    String? reason,
  }) =>
      // Por función y no con UPDATE directo: la especialista no puede
      // modificar citas por RLS y el UPDATE fallaría sin avisar (0 filas).
      _db.rpc(
        'cambiar_estado_cita',
        params: {
          'p_cita_id': id,
          'p_estado': appointmentStatusToDb(status),
          'p_motivo': reason,
        },
      );

  @override
  Future<void> startAppointment(String id) =>
      _db.rpc('iniciar_cita', params: {'p_cita_id': id});

  @override
  Future<void> finishAppointment(String id) =>
      _db.rpc('finalizar_cita', params: {'p_cita_id': id});

  @override
  Future<void> registerPayment(PaymentModel p) => _db.rpc(
    'registrar_pago',
    params: {
      'p_cita_id': p.appointmentId,
      'p_monto': p.amount,
      'p_metodo': paymentMethodToDb(p.paymentMethod),
      'p_tipo': paymentTypeToDb(p.type),
      'p_referencia': emptyToNull(p.receiptNumber),
      'p_notas': emptyToNull(p.notes),
    },
  );

  @override
  Future<void> resolveCashPayment(String paymentId, {required bool approve}) =>
      _db.rpc(
        'resolver_cobro',
        params: {'p_pago_id': paymentId, 'p_aprobar': approve},
      );

  @override
  Future<void> sellPackage({
    required String id,
    required String clientId,
    required String promotionId,
    required String method,
    String? reference,
  }) => _db.rpc(
    'vender_paquete',
    params: {
      'p_id': id,
      'p_cliente_id': clientId,
      'p_promocion_id': promotionId,
      'p_metodo': paymentMethodToDb(method),
      'p_referencia': emptyToNull(reference),
    },
  );

  @override
  Future<void> setAppointmentPackage(String appointmentId, String? packageId) =>
      _db.rpc(
        'usar_sesion_paquete',
        params: {'p_cita_id': appointmentId, 'p_paquete_id': packageId},
      );

  @override
  Future<void> createScheduleRequest(ScheduleRequestModel r) {
    final range = requestRangeToDb(r);
    return _db.from('solicitudes_horario').insert({
      'id': r.id,
      'trabajador_id': r.workerId,
      'inicio': range.inicio,
      'fin': range.fin,
      'tipo': requestTypeToDb(r.reasonCategory),
      'categoria': emptyToNull(r.reasonCategory),
      'motivo': emptyToNull(r.justification),
    });
  }

  @override
  Future<void> resolveScheduleRequest({
    required String id,
    required bool approved,
    String? response,
    String? replacementWorkerId,
    List<String> reassignedAppointmentIds = const [],
  }) => _db.rpc(
    'resolver_solicitud',
    params: {
      'p_id': id,
      'p_aprobar': approved,
      'p_respuesta': emptyToNull(response),
      'p_reemplazo': replacementWorkerId,
      'p_citas': reassignedAppointmentIds,
    },
  );

  @override
  Future<void> savePromotion(
    PromotionModel promotion, {
    required List<String> serviceIds,
    List<int>? sessions,
  }) => _db.rpc(
    'guardar_promocion',
    params: promotionParams(
      promotion,
      serviceIds: serviceIds,
      sessions: sessions,
    ),
  );

  @override
  Future<void> addStaffPayment(
    StaffPaymentModel payment, {
    required String workerId,
  }) => _db.from('pagos_personal').insert({
    'id': payment.id,
    'trabajador_id': workerId,
    'concepto': payment.concept.trim(),
    'metodo': staffMethodToDb(payment.method),
    'monto': payment.amount,
    'fecha_pago': toDbInstant(payment.date),
    'registrado_por': _db.auth.currentUser?.id,
  });
}
