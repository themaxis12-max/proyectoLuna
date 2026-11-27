import '../models/appointment_model.dart';
import '../models/client_model.dart';
import '../models/client_package_model.dart';
import '../models/payment_model.dart';
import '../models/promotion_model.dart';
import '../models/schedule_request_model.dart';
import '../models/service_model.dart';
import '../models/staff_payment_model.dart';
import '../models/worker_model.dart';

/// Aviso de un cambio en la base: la tabla y, cuando se sabe, la cita a la
/// que pertenece (cambios en citas, sus servicios o sus pagos). Con la cita
/// basta recargar esa; sin ella se recarga todo.
class SpaChange {
  const SpaChange(this.table, {this.appointmentId});

  final String table;
  final String? appointmentId;
}

/// Todo lo que la cuenta con sesión puede ver. RLS decide el alcance: la
/// administración recibe la operación completa y una especialista solo sus
/// citas, clientas, solicitudes y pagos.
class SpaSnapshot {
  const SpaSnapshot({
    this.clients = const [],
    this.services = const [],
    this.workers = const [],
    this.appointments = const [],
    this.scheduleRequests = const [],
    this.promotions = const [],
    this.staffPayments = const [],
    this.cabins = const [],
    this.categories = const [],
    this.staffAccounts = const [],
    this.packages = const [],
  });

  final List<ClientModel> clients;
  final List<ServiceModel> services;
  final List<WorkerModel> workers;
  final List<AppointmentModel> appointments;
  final List<ScheduleRequestModel> scheduleRequests;
  final List<PromotionModel> promotions;
  final List<StaffPaymentModel> staffPayments;

  /// Nombres de las cabinas activas, en el orden en que se asignan.
  final List<String> cabins;

  /// Nombres de las categorías de servicio activas.
  final List<String> categories;

  /// Cuentas de acceso con rol de especialista (solo las ve la
  /// administración), para vincularlas a una ficha de trabajador.
  final List<StaffAccount> staffAccounts;

  /// Paquetes de servicios vendidos a clientes (solo administración).
  final List<ClientPackageModel> packages;
}

/// Cuenta de acceso (perfil de Supabase) que se puede vincular a una ficha
/// de especialista.
class StaffAccount {
  const StaffAccount({
    required this.id,
    required this.name,
    this.active = true,
  });

  final String id;
  final String name;
  final bool active;
}

/// Datos de una cita listos para guardarse, ya resueltos a ids de la base.
class AppointmentDraft {
  const AppointmentDraft({
    required this.id,
    required this.clientId,
    required this.serviceId,
    required this.workerId,
    required this.cabinName,
    required this.day,
    required this.time,
    required this.durationMinutes,
    required this.price,
    required this.status,
    required this.notes,
  });

  final String id;
  final String clientId;
  final String serviceId;
  final String workerId;
  final String cabinName;
  final DateTime day;
  final String time;
  final int durationMinutes;
  final double price;
  final String status;
  final String notes;
}

/// Lectura y escritura de la operación del spa. [SpaDataService] aplica las
/// reglas y mantiene el estado en pantalla; el repositorio solo guarda.
/// Cada método lanza una excepción si la base rechaza el cambio.
abstract class SpaRepository {
  Future<SpaSnapshot> loadAll();

  /// Crea la cuenta de acceso (correo y contraseña) de la especialista
  /// [workerId] y la vincula a su ficha. Lanza una excepción con el motivo
  /// si no se pudo (correo ya usado, sin permiso, etc.).
  Future<void> createStaffAccount({
    required String workerId,
    required String email,
    required String password,
  });

  /// Asigna una contraseña nueva a la cuenta vinculada a la especialista
  /// [workerId] (cuando la olvidó). Lanza una excepción con el motivo.
  Future<void> resetStaffPassword({
    required String workerId,
    required String password,
  });

  /// Llama a [onChange] cada vez que se guarda algo en la base (desde esta u
  /// otra computadora). Devuelve la función para dejar de escuchar.
  void Function() listenForChanges(void Function(SpaChange change) onChange);

  /// Trae de nuevo solo las citas [ids]. Las que no vuelven se borraron o
  /// ya no son visibles para la cuenta.
  Future<List<AppointmentModel>> loadAppointments(List<String> ids);

  Future<void> saveClient(ClientModel client);

  Future<void> saveService(ServiceModel service);

  /// Guarda la ficha, la jornada y los servicios habilitados (por id), todo
  /// junto. La cuenta vinculada solo se escribe con [linkChanged]: así una
  /// copia vieja de la ficha no desvincula una cuenta creada en otra
  /// computadora.
  Future<void> saveWorker(
    WorkerModel worker, {
    required List<String> serviceIds,
    bool linkChanged = false,
  });

  /// Crea la cita si no existe o la actualiza completa (horario, servicio,
  /// especialista, cabina, clienta, notas y estado).
  Future<void> saveAppointment(AppointmentDraft draft);

  /// Cambia solo el estado (y el motivo, al cancelar).
  Future<void> setAppointmentStatus(String id, String status, {String? reason});

  Future<void> startAppointment(String id);

  Future<void> finishAppointment(String id);

  Future<void> registerPayment(PaymentModel payment);

  /// La administración confirma (el efectivo llegó) o rechaza un cobro que
  /// quedó por validar.
  Future<void> resolveCashPayment(String paymentId, {required bool approve});

  /// Vende la promoción tipo paquete [promotionId] al cliente.
  Future<void> sellPackage({
    required String id,
    required String clientId,
    required String promotionId,
    required String method,
    String? reference,
  });

  /// La cita usa una sesión del paquete [packageId] (null: la libera).
  Future<void> setAppointmentPackage(String appointmentId, String? packageId);

  Future<void> createScheduleRequest(ScheduleRequestModel request);

  /// Aprueba o rechaza. Al aprobar, las citas [reassignedAppointmentIds]
  /// pasan a [replacementWorkerId]; sin sustituta quedan "por reasignar".
  Future<void> resolveScheduleRequest({
    required String id,
    required bool approved,
    String? response,
    String? replacementWorkerId,
    List<String> reassignedAppointmentIds = const [],
  });

  /// Guarda la promoción y los servicios que incluye (por id), con las
  /// sesiones de cada uno en el mismo orden.
  Future<void> savePromotion(
    PromotionModel promotion, {
    required List<String> serviceIds,
    List<int>? sessions,
  });

  Future<void> addStaffPayment(
    StaffPaymentModel payment, {
    required String workerId,
  });
}
