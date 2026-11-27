/// Estados de una cita, tal como se muestran en pantalla. Usar estas
/// constantes en lugar de escribir el texto evita que un error de dedo
/// ("Finalisada") pase sin aviso: el compilador lo detecta.
abstract final class AppointmentStatus {
  static const pending = 'Pendiente';
  static const confirmed = 'Confirmada';
  static const inProgress = 'En curso';
  static const finished = 'Finalizada';
  static const cancelled = 'Cancelada';

  /// En el orden en que se ofrecen en los formularios.
  static const all = [confirmed, inProgress, pending, finished, cancelled];

  /// Una cita cerrada ya no cambia de estado, no se cobra ni se mueve.
  static bool isClosed(String status) =>
      status == finished || status == cancelled;

  /// Vigente: todavía ocupa agenda y cabina.
  static bool isOpen(String status) => !isClosed(status);
}
