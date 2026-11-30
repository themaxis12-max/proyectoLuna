import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:luna_spa/data/db_mappers.dart';
import 'package:luna_spa/main.dart';
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/payment_model.dart';
import 'package:luna_spa/models/promotion_model.dart';
import 'package:luna_spa/models/staff_payment_model.dart';
import 'package:luna_spa/models/user_model.dart';
import 'package:luna_spa/screens/admin/admin_shell.dart';
import 'package:luna_spa/screens/worker/worker_shell.dart';
import 'package:luna_spa/services/auth_service.dart';
import 'package:luna_spa/services/cash_summary.dart';
import 'package:luna_spa/services/spa_data_service.dart';
import 'package:luna_spa/widgets/discard_guard.dart';
import 'package:luna_spa/widgets/modals/appointment_modals.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'support/demo_data.dart';

final _day = DateTime(2030, 6, 10);

PaymentModel _pay(double amount, String method, {String type = 'Abono'}) =>
    PaymentModel(
      id: 'p$amount$method$type',
      appointmentId: 'a',
      amount: amount,
      paymentMethod: method,
      type: type,
      date: _day,
      receiptNumber: '',
    );

AppointmentModel _apt(
  String id, {
  required double total,
  required double paid,
  String status = 'Confirmada',
  List<PaymentModel> payments = const [],
}) => AppointmentModel(
  id: id,
  clientName: 'Cliente',
  clientPhone: '',
  clientEmail: '',
  clientAvatar: '',
  serviceName: 'Masaje',
  serviceCategory: 'Masajes',
  durationMinutes: 60,
  totalAmount: total,
  workerName: 'Ana',
  workerAvatar: '',
  date: _day,
  time: '10:00',
  status: status,
  amountPaid: paid,
  cabinNumber: 'Cabina 1',
  notes: '',
  payments: payments,
);

class _Auth extends AuthService {
  _Auth(this.user)
    : super(
        client: SupabaseClient(
          'https://example.supabase.co',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      );

  final UserModel user;
  @override
  bool get isLoading => false;
  @override
  UserModel? get currentUser => user;
  @override
  bool get isAuthenticated => true;
  @override
  bool get isAdmin => user.isAdmin;
  @override
  bool get isSpecialist => user.isSpecialist;
}

void main() {
  receiptTests();
  setUpAll(() => initializeDateFormatting('es_ES', null));

  group('Reporte de caja', () {
    test('efectivo + transferencia + tarjeta = ingresos, con reembolsos', () {
      final s = CashSummary.of([
        _apt(
          'a1',
          total: 1000,
          paid: 500, // 1000 cobrados - 500 reembolsados
          payments: [
            _pay(1000, 'Efectivo Caja'),
            _pay(500, 'Efectivo Caja', type: 'Reembolso'),
          ],
        ),
        _apt(
          'a2',
          total: 800,
          paid: 800,
          payments: [
            _pay(300, 'Transferencia'),
            _pay(500, 'Tarjeta de débito'),
          ],
        ),
      ], const []);
      expect(s.cash, 500);
      expect(s.transfer, 300);
      expect(s.card, 500);
      expect(s.cash + s.transfer + s.card, s.income);
      expect(s.card, greaterThanOrEqualTo(0));
    });

    test('las canceladas no cuentan y los pagos al personal restan', () {
      final s = CashSummary.of(
        [
          _apt('a1', total: 1000, paid: 1000),
          _apt('c1', total: 700, paid: 200, status: 'Cancelada'),
          _apt('a2', total: 500, paid: 100, status: 'Pendiente'),
        ],
        [
          StaffPaymentModel(
            id: 's1',
            workerName: 'Ana',
            concept: 'Comisión',
            method: 'Efectivo',
            amount: 300,
            date: _day,
          ),
        ],
      );
      expect(s.totalAmount, 1500);
      expect(s.received, 1100);
      expect(s.balance, 400);
      expect(s.cancelled, 1);
      expect(s.pending, 2);
      expect(s.expenses, 300);
      expect(s.result, 800);
    });
  });

  group('Datos que se envían a la base', () {
    test(
      'guardar_trabajador lleva jornada, servicios y si cambia la cuenta',
      () {
        final w = demoSpaData().workers.first.copyWith(
          workingHours: '09:00 - 18:00',
        );
        final p = workerParams(w, serviceIds: const ['s1'], linkChanged: false);
        expect(p['p_id'], w.id);
        expect(p['p_hora_inicio'], '09:00:00');
        expect(p['p_hora_fin'], '18:00:00');
        expect(p['p_servicios'], ['s1']);
        expect(p['p_cambiar_perfil'], isFalse);
      },
    );

    test('guardar_promocion usa los mismos campos que la tabla', () {
      final promo = PromotionModel(
        id: 'p1',
        name: ' Paquete ',
        description: '',
        type: 'Paquete',
        normalPrice: 1000,
        finalPrice: 800,
        startDate: DateTime(2030, 1, 1),
        endDate: DateTime(2030, 1, 31),
        status: 'Activa',
        conditions: '',
        serviceNames: const ['Masaje'],
      );
      final p = promotionParams(promo, serviceIds: const ['s1']);
      expect(p['p_nombre'], 'Paquete');
      expect(p['p_vigente_desde'], '2030-01-01');
      expect(p['p_precio_final'], 800);
      expect(p['p_servicios'], ['s1']);
      expect(p.keys.every((k) => k.startsWith('p_')), isTrue);
    });
  });

  group('Entrada según el rol', () {
    Future<void> pumpGate(WidgetTester tester, UserModel user) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthService>(create: (_) => _Auth(user)),
            ChangeNotifierProvider<SpaDataService>(
              create: (_) => demoSpaData(),
            ),
          ],
          child: const MaterialApp(home: AuthGate()),
        ),
      );
      await tester.pump();
    }

    testWidgets('la administradora entra a su panel', (tester) async {
      await pumpGate(
        tester,
        const UserModel(
          id: 'a',
          name: 'Elena',
          email: 'a@test.local',
          role: UserRole.administradora,
        ),
      );
      expect(find.byType(AdminShell), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('la especialista entra a su agenda', (tester) async {
      await pumpGate(
        tester,
        const UserModel(
          id: 'w',
          name: 'Martín Vega',
          email: 'w@test.local',
          role: UserRole.especialista,
        ),
      );
      expect(find.byType(WorkerShell), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Descartar cambios', () {
    Future<void> openForm(WidgetTester tester, {required bool dirty}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () => showDialog<void>(
                context: c,
                builder: (_) => DiscardGuard(
                  isDirty: () => dirty,
                  child: const AlertDialog(content: Text('Formulario')),
                ),
              ),
              child: const Text('abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('con cambios pregunta antes de cerrar', (tester) async {
      await openForm(tester, dirty: true);
      await tester.tapAt(const Offset(5, 5)); // clic fuera
      await tester.pumpAndSettle();
      expect(find.text('¿Descartar los cambios?'), findsOneWidget);
      await tester.tap(find.text('Seguir editando'));
      await tester.pumpAndSettle();
      expect(find.text('Formulario'), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Descartar'));
      await tester.pumpAndSettle();
      expect(find.text('Formulario'), findsNothing);
    });

    testWidgets('sin cambios cierra sin preguntar', (tester) async {
      await openForm(tester, dirty: false);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('¿Descartar los cambios?'), findsNothing);
      expect(find.text('Formulario'), findsNothing);
    });
  });
}

void receiptTests() {
  testWidgets('"Imprimir comprobante" muestra la vista previa del ticket', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1366, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final spa = demoSpaData();
    final apt = spa.appointments.first;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () =>
                  AppointmentModals.showAppointmentDetail(c, spa, apt),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Imprimir comprobante'));
    await tester.pumpAndSettle();
    expect(find.text('Luna Spa'), findsOneWidget);
    expect(find.text('Comprobante de atención'), findsWidgets);
    expect(find.text(apt.clientName), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
