import 'package:flutter_test/flutter_test.dart';
import 'package:luna_spa/core/utils/spa_clock.dart';
import 'package:luna_spa/data/db_mappers.dart';
import 'package:luna_spa/models/schedule_request_model.dart';

void main() {
  setUp(SpaClock.init);
  tearDown(SpaClock.resetForTests);

  test('una cita de las 09:30 en Hermosillo se guarda a las 16:30 UTC', () {
    expect(SpaClock.zoneName, 'America/Hermosillo');
    expect(
      toDbTimestamp(DateTime(2026, 12, 3), '09:30'),
      '2026-12-03T16:30:00.000Z',
    );
    expect(
      toDbTimestamp(DateTime(2026, 12, 3), '09:30', plusMinutes: 90),
      '2026-12-03T18:00:00.000Z',
    );
  });

  test('la base devuelve la hora del spa sin importar la computadora', () {
    final wall = fromDbTimestamp('2026-12-03T16:30:00+00:00');
    expect(wall, DateTime(2026, 12, 3, 9, 30));
  });

  test('con otra zona del spa cambian las horas guardadas', () {
    expect(SpaClock.setZone('America/Mexico_City'), isTrue);
    expect(
      toDbTimestamp(DateTime(2026, 12, 3), '09:30'),
      '2026-12-03T15:30:00.000Z',
    );
    expect(
      fromDbTimestamp('2026-12-03T15:30:00Z'),
      DateTime(2026, 12, 3, 9, 30),
    );
  });

  test('una zona que no existe no cambia la actual', () {
    expect(SpaClock.setZone('Marte/Olympus'), isFalse);
    expect(SpaClock.setZone(null), isFalse);
    expect(SpaClock.zoneName, 'America/Hermosillo');
  });

  test('cerca de medianoche el día es el del spa', () {
    // 06:30 UTC del día 4 = 23:30 del día 3 en Hermosillo.
    final wall = fromDbTimestamp('2026-12-04T06:30:00Z');
    expect(wall, DateTime(2026, 12, 3, 23, 30));
    expect(dayOf(wall), DateTime(2026, 12, 3));
  });

  test('permiso de jornada completa: de medianoche a medianoche del spa', () {
    final req = ScheduleRequestModel(
      id: 'r1',
      workerId: 'w1',
      workerName: 'Ana',
      workerAvatar: '',
      workerRole: '',
      requestDate: DateTime(2026, 12, 3),
      endDate: DateTime(2026, 12, 4),
      timeSlot: 'Jornada completa',
      reasonCategory: 'Permiso',
      justification: '',
      status: 'Pendiente',
    );
    final r = requestRangeToDb(req);
    expect(r.inicio, '2026-12-03T07:00:00.000Z');
    expect(r.fin, '2026-12-05T07:00:00.000Z');
    final back = requestRangeFromDb(r.inicio, r.fin);
    expect(back.first, DateTime(2026, 12, 3));
    expect(back.last, DateTime(2026, 12, 4));
    expect(back.slot, 'Jornada completa');
  });

  test('now() da la hora del spa', () {
    final spa = SpaClock.now();
    final utc = DateTime.now().toUtc();
    // Hermosillo es UTC-7 todo el año.
    final expected = utc.subtract(const Duration(hours: 7));
    expect(spa.hour, expected.hour);
    expect(spa.day, expected.day);
  });
}
