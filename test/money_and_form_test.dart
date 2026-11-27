import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luna_spa/core/utils/format.dart';
import 'package:luna_spa/widgets/modals/appointment_form_dialog.dart';

import 'support/demo_data.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es_ES', null));

  group('pesos mexicanos', () {
    test('coma de miles y dos decimales', () {
      expect(money.format(1250), r'$1,250.00');
      expect(money.format(450.5), r'$450.50');
      expect(money.format(0), r'$0.00');
    });

    test('lee montos escritos en formato mexicano', () {
      expect(parseMoney(r'$1,250.50'), 1250.5);
      expect(parseMoney('450'), 450);
      expect(parseMoney('1,250'), 1250);
      expect(parseMoney(''), 0);
    });

    test('monto para un campo de texto', () {
      expect(moneyInput(1250), '1250');
      expect(moneyInput(1250.5), '1250.50');
    });
  });

  Future<void> open(WidgetTester tester, {required bool edit}) async {
    await tester.binding.setSurfaceSize(const Size(1366, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final spa = demoSpaData();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => showAppointmentFormDialog(
                c,
                spa,
                editing: edit ? spa.appointments.first : null,
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('una cita nueva no pide estado', (tester) async {
    await open(tester, edit: false);
    expect(find.text('Estado de Cita'), findsNothing);
  });

  testWidgets('al editar sí se puede cambiar el estado', (tester) async {
    await open(tester, edit: true);
    expect(find.text('Estado de Cita'), findsOneWidget);
  });
}
