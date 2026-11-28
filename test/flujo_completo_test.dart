// Un día de trabajo completo, de punta a punta, contra un repositorio en
// memoria que anota lo que la app manda a la base: agendar, cobrar,
// iniciar, finalizar, pedir permiso, aprobarlo con sustituta, cancelar y
// ver el reporte de caja.
import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/data/spa_repository.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/client_model.dart';
import 'package:luna_spa/models/schedule_request_model.dart';
import 'package:luna_spa/services/cash_summary.dart';
import 'package:luna_spa/services/spa_data_service.dart';

import 'spa_sync_test.dart' show FakeRepository;
import 'support/demo_data.dart';

final _day = DateTime(2030, 6, 10);
final _nextDay = DateTime(2030, 6, 11);

AppointmentModel _cita(
  String id,
  ClientModel client, {
  required DateTime date,
  required String time,
  required String status,
}) => AppointmentModel(
  id: id,
  clientId: client.id,
  clientName: client.name,
  clientPhone: client.phone,
  clientEmail: client.email,
  clientAvatar: '',
  serviceName: 'Masaje Relajante Aromático',
  serviceCategory: 'Masajes',
  durationMinutes: 60,
  totalAmount: 1000,
  workerName: 'Martín Vega',
  workerAvatar: '',
  date: date,
  time: time,
  status: status,
  amountPaid: 0,
  cabinNumber: 'Cabina A',
  notes: '',
);

void main() {
  test('un día completo se guarda en la base en el orden correcto', () async {
    final base = demoSpaData();
    final repo = FakeRepository(
      SpaSnapshot(
        clients: [...base.clients],
        services: [...base.services],
        workers: [...base.workers],
        cabins: const ['Cabina A', 'Cabina B'],
      ),
    );
    final spa = SpaDataService(repository: repo);
    await spa.load();

    // 1. Recepción registra a una clienta nueva y le agenda una cita con
    //    anticipo.
    final client = ClientModel(
      id: 'cli-flujo',
      name: 'Ana Flujo',
      email: 'ana@test.local',
      phone: '5551234567',
      avatarUrl: '',
      status: 'Activa',
      totalVisits: 0,
      lastVisit: _day,
    );
    spa.addClient(client);
    final apt = _cita(
      'cita-1',
      client,
      date: _day,
      time: '10:00',
      status: 'Confirmada',
    );
    spa.addAppointment(apt);
    expect(
      spa.registerPayment(
        appointmentId: apt.id,
        amount: 300,
        paymentMethod: 'Transferencia',
        type: 'Anticipo',
        promote: false,
      ),
      isNull,
    );

    // 2. No se puede finalizar sin haber iniciado ni con saldo.
    expect(spa.changeStatus(apt.id, 'Finalizada'), isNotNull);

    // 3. La especialista inicia, cobra el resto y finaliza.
    expect(spa.startAppointment(apt.id), isNotNull);
    expect(spa.finishAppointment(apt.id), isNull, reason: 'aún debe 700');
    expect(
      spa.registerPayment(
        appointmentId: apt.id,
        amount: 700,
        paymentMethod: 'Efectivo Caja',
        type: 'Saldo Restante',
      ),
      isNull,
    );
    expect(spa.finishAppointment(apt.id), isNotNull);
    final done = spa.appointments.firstWhere((a) => a.id == apt.id);
    expect(done.status, 'Finalizada');
    expect(done.balanceDue, 0);
    // Una cita cerrada ya no se cobra, cancela ni reagenda.
    expect(
      spa.registerPayment(
        appointmentId: apt.id,
        amount: 1,
        paymentMethod: 'Efectivo Caja',
        type: 'Abono',
      ),
      isNotNull,
    );

    // 4. Al día siguiente Martín tiene una cita y pide permiso: la
    //    administración aprueba con una sustituta libre.
    final tomorrow = _cita(
      'cita-2',
      client,
      date: _nextDay,
      time: '11:00',
      status: 'Pendiente',
    );
    spa.addAppointment(tomorrow);
    final martin = spa.workers.firstWhere((w) => w.name == 'Martín Vega');
    final request = ScheduleRequestModel(
      id: 'perm-1',
      workerId: martin.id,
      workerName: martin.name,
      workerAvatar: '',
      workerRole: martin.roleName,
      requestDate: _nextDay,
      timeSlot: 'Jornada completa',
      reasonCategory: 'Cita médica',
      justification: 'Consulta',
      status: 'Pendiente',
    );
    expect(spa.leaveConflicts(request).map((a) => a.id), ['cita-2']);
    spa.createScheduleRequest(request);
    expect(
      spa.approveScheduleRequest(
        'perm-1',
        reassignedWorkerName: 'Daniela Paz',
      ),
      isNull,
    );
    final moved = spa.appointments.firstWhere((a) => a.id == 'cita-2');
    expect(moved.workerName, 'Daniela Paz');

    // 5. Otra cita se cancela con motivo.
    final third = _cita(
      'cita-3',
      client,
      date: _day,
      time: '15:00',
      status: 'Confirmada',
    );
    spa.addAppointment(third);
    spa.cancelAppointment(third.id, 'La clienta no puede venir');

    await spa.pendingWrites;
    expect(spa.syncError, isNull, reason: 'la base aceptó todo');

    // Lo que llegó a la base, en orden.
    final daniela = spa.workers.firstWhere((w) => w.name == 'Daniela Paz');
    expect(repo.calls, [
      'saveClient Ana Flujo',
      'saveAppointment Confirmada',
      'payment 300',
      'start',
      'payment 700',
      'finish',
      'saveAppointment Pendiente',
      'createRequest',
      'resolve aprobada ${daniela.id} 1',
      'saveAppointment Confirmada',
      'setStatus Cancelada (La clienta no puede venir)',
    ]);
    // Las citas se guardaron con los ids de especialista y servicio.
    expect(repo.drafts.first.workerId, martin.id);
    expect(repo.drafts.first.serviceId, 'srv-1');
    expect(repo.payments.map((p) => p.amount), [300, 700]);

    // 6. Reporte de caja del día: la cancelada no cuenta.
    final cash = CashSummary.of(
      spa.appointments.where((a) => a.date == _day),
      const [],
    );
    expect(cash.finished, 1);
    expect(cash.cancelled, 1);
    expect(cash.received, 1000);
    expect(cash.transfer, 300);
    expect(cash.cash, 700);
    expect(cash.card, 0);
    expect(cash.balance, 0);
  });
}
