import 'package:flutter/foundation.dart';
import '../models/appointment_model.dart';
import '../models/client_model.dart';
import '../models/service_model.dart';
import '../models/worker_model.dart';
import '../models/schedule_request_model.dart';
import '../models/payment_model.dart';

class SpaDataService extends ChangeNotifier {
  // Estado en memoria reactivo
  List<AppointmentModel> _appointments = [];
  List<ClientModel> _clients = [];
  List<ServiceModel> _services = [];
  List<WorkerModel> _workers = [];
  List<ScheduleRequestModel> _scheduleRequests = [];

  SpaDataService() {
    _seedInitialData();
  }

  // Getters
  List<AppointmentModel> get appointments => List.unmodifiable(_appointments);
  List<ClientModel> get clients => List.unmodifiable(_clients);
  List<ServiceModel> get services => List.unmodifiable(_services);
  List<WorkerModel> get workers => List.unmodifiable(_workers);
  List<ScheduleRequestModel> get scheduleRequests =>
      List.unmodifiable(_scheduleRequests);

  // Inicialización con el conjunto de datos de Stitch
  void _seedInitialData() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dayAfterTomorrow = today.add(const Duration(days: 2));

    _clients = [
      ClientModel(
        id: 'c-1',
        name: 'Valentina Rossi',
        email: 'valentina.rossi@email.com',
        phone: '+56 9 8765 4321',
        avatarUrl:
            'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=120',
        status: 'Activa',
        totalVisits: 12,
        lastVisit: today.subtract(const Duration(days: 4)),
        notes: 'Clienta VIP preferencial. Le gusta té verde de bienvenida.',
        allergies: 'Alérgica a aceite de eucalipto.',
        preferences:
            'Aromaterapia de lavanda francesa y música ambiental a bajo volumen.',
      ),
      ClientModel(
        id: 'c-2',
        name: 'Mariana Costa',
        email: 'mariana.costa@email.com',
        phone: '+56 9 7654 3210',
        avatarUrl:
            'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=120',
        status: 'Activa',
        totalVisits: 8,
        lastVisit: today.subtract(const Duration(days: 8)),
        notes: 'Piel con tendencia seca y sensible.',
        allergies: 'Ninguna conocida.',
        preferences:
            'Tratamientos dermocosméticos hidratantes y cabina templada.',
      ),
      ClientModel(
        id: 'c-3',
        name: 'Sofía Morales',
        email: 'sofia.m@email.com',
        phone: '+56 9 6543 2109',
        avatarUrl:
            'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=120',
        status: 'Activa',
        totalVisits: 5,
        lastVisit: today.subtract(const Duration(days: 10)),
        notes: 'Contrató Pack Serenidad en septiembre.',
        preferences: 'Presión media-alta en masajes descontracturantes.',
      ),
      ClientModel(
        id: 'c-4',
        name: 'Camila Silva',
        email: 'camila.s@email.com',
        phone: '+56 9 5432 1098',
        avatarUrl:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120',
        status: 'Activa',
        totalVisits: 3,
        lastVisit: today.subtract(const Duration(days: 13)),
        notes: 'Frecuenta horario de media tarde.',
      ),
      ClientModel(
        id: 'c-5',
        name: 'Lucía Méndez',
        email: 'lucia.m@email.com',
        phone: '+56 9 4321 0987',
        avatarUrl:
            'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?w=120',
        status: 'Activa',
        totalVisits: 2,
        lastVisit: today.subtract(const Duration(days: 18)),
      ),
      ClientModel(
        id: 'c-6',
        name: 'Claudia Soto',
        email: 'claudia.soto@email.com',
        phone: '+56 9 3210 9876',
        avatarUrl:
            'https://images.unsplash.com/photo-1508214751196-bcfd4ca60f91?w=120',
        status: 'Inactiva',
        totalVisits: 4,
        lastVisit: today.subtract(const Duration(days: 45)),
      ),
    ];

    _services = [
      const ServiceModel(
        id: 'srv-1',
        name: 'Masaje Relajante Aromático',
        category: 'Masajes',
        description:
            'Terapia corporal con aceites esenciales botánicos y técnicas de relajación profunda.',
        durationMinutes: 60,
        price: 45000,
      ),
      const ServiceModel(
        id: 'srv-2',
        name: 'Masaje Piedras Calientes',
        category: 'Masajes',
        description:
            'Piedras volcánicas a temperatura ideal para distender contracturas y armonizar la energía.',
        durationMinutes: 75,
        price: 55000,
      ),
      const ServiceModel(
        id: 'srv-3',
        name: 'Masaje Tejido Profundo',
        category: 'Masajes',
        description:
            'Presión firme para liberar nudos musculares crónicos y fatiga postural acumulada.',
        durationMinutes: 60,
        price: 50000,
      ),
      const ServiceModel(
        id: 'srv-4',
        name: 'Facial Hidratación Profunda',
        category: 'Faciales',
        description:
            'Nutrición dérmica con ácido hialurónico, velo de colágeno y fototerapia LED regeneradora.',
        durationMinutes: 60,
        price: 48000,
      ),
      const ServiceModel(
        id: 'srv-5',
        name: 'Limpieza Facial Purificante',
        category: 'Faciales',
        description:
            'Exfoliación enzimática, extracción suave y mascarilla calmante de arcilla rosada.',
        durationMinutes: 50,
        price: 42000,
      ),
      const ServiceModel(
        id: 'srv-6',
        name: 'Ritual Luna Serenidad',
        category: 'Rituales',
        description:
            'Experiencia premium que combina hidroterapia con sales del Mar Muerto, masaje y facial botánico.',
        durationMinutes: 90,
        price: 75000,
      ),
      const ServiceModel(
        id: 'srv-7',
        name: 'Ritual Renacer de Oro',
        category: 'Rituales',
        description:
            'Envoltura corporal con micropartículas de oro coloidal, masaje holístico y champán de cortesía.',
        durationMinutes: 120,
        price: 95000,
      ),
      const ServiceModel(
        id: 'srv-8',
        name: 'Hidroterapia & Sauna Herbal',
        category: 'Hidroterapia',
        description:
            'Circuito termal privado con jacuzzi de eucalipto y sauna seco aromático.',
        durationMinutes: 45,
        price: 35000,
      ),
      // Promociones y Packs
      const ServiceModel(
        id: 'srv-promo-1',
        name: 'Pack Parejas Serenidad',
        category: 'Rituales',
        description:
            'Circuito privado para 2 personas: Masaje de lavanda + jacuzzi con pétalos y espumante.',
        durationMinutes: 90,
        price: 120000,
        isPromotion: true,
        originalPrice: 150000,
        discountPercentage: 20,
      ),
      const ServiceModel(
        id: 'srv-promo-2',
        name: 'Dúo Facial Glow + Espalda',
        category: 'Faciales',
        description:
            'Higiene facial con vitamina C combinada con masaje express descontracturante de espalda.',
        durationMinutes: 75,
        price: 68000,
        isPromotion: true,
        originalPrice: 85000,
        discountPercentage: 20,
      ),
      const ServiceModel(
        id: 'srv-promo-3',
        name: 'Plan Detox Primavera',
        category: 'Hidroterapia',
        description:
            'Sesión de hidroterapia con sales marinas seguida de drenaje linfático suave y tisana détox.',
        durationMinutes: 100,
        price: 80000,
        isPromotion: true,
        originalPrice: 100000,
        discountPercentage: 20,
      ),
    ];

    _workers = [
      const WorkerModel(
        id: 'w-1',
        name: 'Martín Vega',
        roleName: 'Terapeuta Holístico Senior',
        email: 'martin@lunaspa.com',
        phone: '+56 9 7234 5678',
        avatarUrl:
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
        status: 'Activo',
        workingHours: '09:00 - 18:00',
        specialties: ['Masajes', 'Hidroterapia', 'Rituales'],
        assignedAppointmentsCount: 4,
      ),
      const WorkerModel(
        id: 'w-2',
        name: 'Camila Navarrete',
        roleName: 'Especialista Facial & Dermoestética',
        email: 'camila.n@lunaspa.com',
        phone: '+56 9 8345 6789',
        avatarUrl:
            'https://images.unsplash.com/photo-1573497019940-1c28c88b4f3e?w=120',
        status: 'Activo',
        workingHours: '10:00 - 19:00',
        specialties: ['Faciales', 'Rituales'],
        assignedAppointmentsCount: 3,
      ),
      const WorkerModel(
        id: 'w-3',
        name: 'Daniela Paz',
        roleName: 'Masoterapeuta & Quiromasaje',
        email: 'daniela.p@lunaspa.com',
        phone: '+56 9 9456 7890',
        avatarUrl:
            'https://images.unsplash.com/photo-1580489944761-15a19d654956?w=120',
        status: 'Activo',
        workingHours: '09:00 - 18:00',
        specialties: ['Masajes', 'Descontracturante'],
        assignedAppointmentsCount: 2,
      ),
      const WorkerModel(
        id: 'w-4',
        name: 'Laura Rojas',
        roleName: 'Terapeuta Floral & Spa',
        email: 'laura.r@lunaspa.com',
        phone: '+56 9 6567 8901',
        avatarUrl:
            'https://images.unsplash.com/photo-1567532939604-b6b5b0db2604?w=120',
        status: 'Permiso',
        workingHours: '11:00 - 20:00',
        specialties: ['Rituales', 'Hidroterapia'],
        assignedAppointmentsCount: 0,
      ),
    ];

    _appointments = [
      AppointmentModel(
        id: 'apt-101',
        clientName: 'Valentina Rossi',
        clientPhone: '+56 9 8765 4321',
        clientEmail: 'valentina.rossi@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1544005313-94ddf0286df2?w=120',
        serviceName: 'Masaje Relajante Aromático',
        serviceCategory: 'Masajes',
        durationMinutes: 60,
        totalAmount: 45000,
        workerName: 'Martín Vega',
        workerAvatar:
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
        date: today,
        time: '09:30',
        status: 'En curso',
        amountPaid: 45000, // Totalmente pagado
        cabinNumber: 'Cabina 1',
        notes: 'Aceite de lavanda, temperatura de cabina 23°C.',
        payments: [
          PaymentModel(
            id: 'pay-1',
            appointmentId: 'apt-101',
            amount: 13500,
            paymentMethod: 'Transferencia',
            type: 'Anticipo 30%',
            date: today.subtract(const Duration(days: 2)),
            receiptNumber: 'TRF-88210',
          ),
          PaymentModel(
            id: 'pay-2',
            appointmentId: 'apt-101',
            amount: 31500,
            paymentMethod: 'POS Redelcom (Débito)',
            type: 'Saldo Restante',
            date: today,
            receiptNumber: 'POS-44021',
          ),
        ],
      ),
      AppointmentModel(
        id: 'apt-102',
        clientName: 'Mariana Costa',
        clientPhone: '+56 9 7654 3210',
        clientEmail: 'mariana.costa@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1494790108377-be9c29b29330?w=120',
        serviceName: 'Facial Hidratación Profunda',
        serviceCategory: 'Faciales',
        durationMinutes: 60,
        totalAmount: 48000,
        workerName: 'Camila Navarrete',
        workerAvatar:
            'https://images.unsplash.com/photo-1573497019940-1c28c88b4f3e?w=120',
        date: today,
        time: '11:00',
        status: 'Confirmada',
        amountPaid: 14400, // 30% pagado, saldo $33.600
        cabinNumber: 'Cabina 2',
        notes: 'Piel sensible, no usar retinol ni ácidos fuertes.',
        payments: [
          PaymentModel(
            id: 'pay-3',
            appointmentId: 'apt-102',
            amount: 14400,
            paymentMethod: 'Transferencia',
            type: 'Anticipo 30%',
            date: today.subtract(const Duration(days: 1)),
            receiptNumber: 'TRF-88245',
          ),
        ],
      ),
      AppointmentModel(
        id: 'apt-103',
        clientName: 'Sofía Morales',
        clientPhone: '+56 9 6543 2109',
        clientEmail: 'sofia.m@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=120',
        serviceName: 'Ritual Luna Serenidad',
        serviceCategory: 'Rituales',
        durationMinutes: 90,
        totalAmount: 75000,
        workerName: 'Martín Vega',
        workerAvatar:
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
        date: today,
        time: '14:00',
        status: 'Confirmada',
        amountPaid: 22500, // 30% pagado, saldo $52.500
        cabinNumber: 'Cabina 3 - Suite',
        notes:
            'Tiene conflicto con solicitud de horario médico de Martín Vega.',
        payments: [
          PaymentModel(
            id: 'pay-4',
            appointmentId: 'apt-103',
            amount: 22500,
            paymentMethod: 'Tarjeta Crédito',
            type: 'Anticipo 30%',
            date: today.subtract(const Duration(days: 3)),
            receiptNumber: 'TC-99120',
          ),
        ],
      ),
      AppointmentModel(
        id: 'apt-104',
        clientName: 'Camila Silva',
        clientPhone: '+56 9 5432 1098',
        clientEmail: 'camila.s@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=120',
        serviceName: 'Masaje Piedras Calientes',
        serviceCategory: 'Masajes',
        durationMinutes: 75,
        totalAmount: 55000,
        workerName: 'Daniela Paz',
        workerAvatar:
            'https://images.unsplash.com/photo-1580489944761-15a19d654956?w=120',
        date: today,
        time: '15:30',
        status: 'Pendiente',
        amountPaid: 0, // Pendiente de anticipo
        cabinNumber: 'Cabina 1',
        notes: 'Confirmación telefónica pendiente.',
      ),
      AppointmentModel(
        id: 'apt-105',
        clientName: 'Lucía Méndez',
        clientPhone: '+56 9 4321 0987',
        clientEmail: 'lucia.m@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?w=120',
        serviceName: 'Limpieza Facial Purificante',
        serviceCategory: 'Faciales',
        durationMinutes: 50,
        totalAmount: 42000,
        workerName: 'Camila Navarrete',
        workerAvatar:
            'https://images.unsplash.com/photo-1573497019940-1c28c88b4f3e?w=120',
        date: today,
        time: '17:00',
        status: 'Confirmada',
        amountPaid: 42000,
        cabinNumber: 'Cabina 2',
        notes: 'Sesión pagada en su totalidad.',
        payments: [
          PaymentModel(
            id: 'pay-5',
            appointmentId: 'apt-105',
            amount: 42000,
            paymentMethod: 'Transferencia',
            type: 'Pago Completo',
            date: today,
            receiptNumber: 'TRF-88310',
          ),
        ],
      ),
      // Citas de mañana
      AppointmentModel(
        id: 'apt-106',
        clientName: 'Andrea Herrera',
        clientPhone: '+56 9 2198 7654',
        clientEmail: 'andrea.h@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1548142813-c348350df52b?w=120',
        serviceName: 'Masaje Tejido Profundo',
        serviceCategory: 'Masajes',
        durationMinutes: 60,
        totalAmount: 50000,
        workerName: 'Daniela Paz',
        workerAvatar:
            'https://images.unsplash.com/photo-1580489944761-15a19d654956?w=120',
        date: tomorrow,
        time: '10:00',
        status: 'Confirmada',
        amountPaid: 15000,
        cabinNumber: 'Cabina 1',
        notes: 'Contractura en hombro izquierdo.',
        payments: [
          PaymentModel(
            id: 'pay-6',
            appointmentId: 'apt-106',
            amount: 15000,
            paymentMethod: 'POS Redelcom (Débito)',
            type: 'Anticipo 30%',
            date: today,
            receiptNumber: 'POS-44099',
          ),
        ],
      ),
      AppointmentModel(
        id: 'apt-107',
        clientName: 'Beatriz Castro',
        clientPhone: '+56 9 1087 6543',
        clientEmail: 'beatriz.c@email.com',
        clientAvatar:
            'https://images.unsplash.com/photo-1517841905240-472988babdf9?w=120',
        serviceName: 'Ritual Renacer de Oro',
        serviceCategory: 'Rituales',
        durationMinutes: 120,
        totalAmount: 95000,
        workerName: 'Martín Vega',
        workerAvatar:
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
        date: dayAfterTomorrow,
        time: '11:30',
        status: 'Confirmada',
        amountPaid: 28500,
        cabinNumber: 'Cabina 3 - Suite',
        notes: 'Celebración de aniversario.',
        payments: [
          PaymentModel(
            id: 'pay-7',
            appointmentId: 'apt-107',
            amount: 28500,
            paymentMethod: 'Transferencia',
            type: 'Anticipo 30%',
            date: today,
            receiptNumber: 'TRF-88355',
          ),
        ],
      ),
    ];

    _scheduleRequests = [
      ScheduleRequestModel(
        id: 'req-1',
        workerId: 'w-1',
        workerName: 'Martín Vega',
        workerAvatar:
            'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?w=120',
        workerRole: 'Terapeuta Holístico Senior',
        requestDate: today,
        timeSlot: '14:00 - 18:00',
        reasonCategory: 'Cita médica especialista',
        justification:
            'Control oftalmológico anual con dilatación pupilar programado en Clínica Alemana.',
        status: 'Pendiente',
        hasConflict: true,
        conflictingAppointmentId: 'apt-103',
        conflictingClientName: 'Sofía Morales',
        conflictingServiceName: 'Ritual Luna Serenidad (14:00)',
      ),
      ScheduleRequestModel(
        id: 'req-2',
        workerId: 'w-4',
        workerName: 'Laura Rojas',
        workerAvatar:
            'https://images.unsplash.com/photo-1567532939604-b6b5b0db2604?w=120',
        workerRole: 'Terapeuta Floral & Spa',
        requestDate: today.add(const Duration(days: 4)),
        timeSlot: '09:00 - 13:00',
        reasonCategory: 'Asunto personal urgente',
        justification:
            'Trámite notarial y bancario impostergable en el centro.',
        status: 'Pendiente',
        hasConflict: false,
      ),
    ];
  }

  // --- MÉTODOS DE NEGOCIO PARA CITAS ---

  void addAppointment(AppointmentModel newAppointment) {
    _appointments.insert(0, newAppointment);
    notifyListeners();
  }

  void updateAppointment(AppointmentModel updated) {
    final index = _appointments.indexWhere((a) => a.id == updated.id);
    if (index != -1) {
      _appointments[index] = updated;
      notifyListeners();
    }
  }

  void rescheduleAppointment(String id, DateTime newDate, String newTime) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index != -1) {
      // Se conserva el estado: reagendar no confirma una cita sin anticipo.
      _appointments[index] = _appointments[index].copyWith(
        date: DateTime(newDate.year, newDate.month, newDate.day),
        time: newTime,
      );
      notifyListeners();
    }
  }

  void cancelAppointment(String id, String reason) {
    final index = _appointments.indexWhere((a) => a.id == id);
    if (index != -1) {
      _appointments[index] = _appointments[index].copyWith(
        status: 'Cancelada',
        cancellationReason: reason,
      );
      notifyListeners();
    }
  }

  void registerPayment({
    required String appointmentId,
    required double amount,
    required String paymentMethod,
    required String type,
    String? notes,
  }) {
    final index = _appointments.indexWhere((a) => a.id == appointmentId);
    if (index != -1) {
      final current = _appointments[index];
      final newAmountPaid = (current.amountPaid + amount).clamp(
        0.0,
        current.totalAmount,
      );
      final newPayment = PaymentModel(
        id: 'pay-${DateTime.now().millisecondsSinceEpoch}',
        appointmentId: appointmentId,
        amount: amount,
        paymentMethod: paymentMethod,
        type: type,
        date: DateTime.now(),
        receiptNumber: 'REC-${DateTime.now().millisecondsSinceEpoch % 100000}',
        notes: notes,
      );

      final updatedPayments = List<PaymentModel>.from(current.payments)
        ..add(newPayment);

      String newStatus = current.status;
      if (newStatus == 'Pendiente' &&
          newAmountPaid >= current.advanceDepositRequired) {
        newStatus = 'Confirmada';
      }

      _appointments[index] = current.copyWith(
        amountPaid: newAmountPaid,
        status: newStatus,
        payments: updatedPayments,
      );
      notifyListeners();
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA CLIENTAS ---

  void addClient(ClientModel client) {
    _clients.insert(0, client);
    notifyListeners();
  }

  void updateClient(ClientModel client) {
    final index = _clients.indexWhere((c) => c.id == client.id);
    if (index != -1) {
      final old = _clients[index];
      _clients[index] = client;
      // Las citas guardan una copia de los datos de la clienta: se actualizan
      // para que su historial no se pierda al cambiarle el nombre.
      for (var i = 0; i < _appointments.length; i++) {
        final a = _appointments[i];
        if (a.clientName == old.name) {
          _appointments[i] = a.copyWith(
            clientName: client.name,
            clientPhone: client.phone,
            clientEmail: client.email,
          );
        }
      }
      notifyListeners();
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA SERVICIOS ---

  void addService(ServiceModel service) {
    _services.add(service);
    notifyListeners();
  }

  void updateService(ServiceModel service) {
    final index = _services.indexWhere((s) => s.id == service.id);
    if (index != -1) {
      _services[index] = service;
      notifyListeners();
    }
  }

  void toggleServiceStatus(String id) {
    final index = _services.indexWhere((s) => s.id == id);
    if (index != -1) {
      _services[index] = _services[index].copyWith(
        isActive: !_services[index].isActive,
      );
      notifyListeners();
    }
  }

  // --- MÉTODOS DE NEGOCIO PARA TRABAJADORES ---

  void addWorker(WorkerModel worker) {
    _workers.add(worker);
    notifyListeners();
  }

  void updateWorker(WorkerModel worker) {
    final index = _workers.indexWhere((w) => w.id == worker.id);
    if (index != -1) {
      final oldName = _workers[index].name;
      _workers[index] = worker;
      // Citas y solicitudes se enlazan por nombre: se renombran también para
      // que la especialista no pierda su agenda.
      if (oldName != worker.name) {
        for (var i = 0; i < _appointments.length; i++) {
          if (_appointments[i].workerName == oldName) {
            _appointments[i] = _appointments[i].copyWith(
              workerName: worker.name,
            );
          }
        }
        for (var i = 0; i < _scheduleRequests.length; i++) {
          if (_scheduleRequests[i].workerName == oldName) {
            _scheduleRequests[i] = _scheduleRequests[i].copyWith(
              workerName: worker.name,
            );
          }
        }
      }
      notifyListeners();
    }
  }

  // --- DISPONIBILIDAD ---

  /// Convierte "09:30" en minutos desde medianoche (null si no es válido).
  static int? parseMinutes(String hhmm) {
    final m = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*$').firstMatch(hhmm);
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    return h * 60 + min;
  }

  /// Lee una franja como "14:00 a 17:00" o "14:00 - 18:00 (Tarde)".
  /// Devuelve (inicio, fin) en minutos, o null si no se entiende.
  static (int, int)? parseTimeRange(String slot) {
    final m = RegExp(
      r'(\d{1,2}:\d{2})\s*(?:-|a|–|hasta)\s*(\d{1,2}:\d{2})',
    ).firstMatch(slot);
    if (m == null) return null;
    final start = parseMinutes(m.group(1)!);
    final end = parseMinutes(m.group(2)!);
    if (start == null || end == null || end <= start) return null;
    return (start, end);
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Primera cita activa que se superpone con el horario indicado, ya sea de
  /// la misma especialista o en la misma cabina. Null si está libre.
  AppointmentModel? findScheduleConflict({
    required DateTime date,
    required String time,
    required int durationMinutes,
    required String workerName,
    String? cabin,
    String? ignoreId,
  }) {
    final start = parseMinutes(time);
    if (start == null) return null;
    final end = start + durationMinutes;
    for (final a in _appointments) {
      if (a.id == ignoreId || a.status == 'Cancelada') continue;
      if (!_sameDay(a.date, date)) continue;
      if (a.workerName != workerName &&
          (cabin == null || a.cabinNumber != cabin)) {
        continue;
      }
      final aStart = parseMinutes(a.time);
      if (aStart == null) continue;
      final aEnd = aStart + a.durationMinutes;
      if (start < aEnd && aStart < end) return a;
    }
    return null;
  }

  /// Citas de una especialista que caen dentro de una franja de permiso.
  /// Si la franja no se entiende, se considera el día completo.
  List<AppointmentModel> appointmentsInSlot({
    required String workerName,
    required DateTime date,
    required String timeSlot,
  }) {
    final range = parseTimeRange(timeSlot);
    return _appointments.where((a) {
      if (a.workerName != workerName || a.status == 'Cancelada') return false;
      if (!_sameDay(a.date, date)) return false;
      if (range == null) return true;
      final aStart = parseMinutes(a.time);
      if (aStart == null) return true;
      return aStart < range.$2 && range.$1 < aStart + a.durationMinutes;
    }).toList()..sort((a, b) => a.time.compareTo(b.time));
  }

  // --- MÉTODOS DE NEGOCIO PARA SOLICITUDES DE HORARIO ---

  void createScheduleRequest(ScheduleRequestModel request) {
    _scheduleRequests.insert(0, request);
    notifyListeners();
  }

  void approveScheduleRequest(
    String requestId, {
    String? reassignedWorkerName,
  }) {
    final index = _scheduleRequests.indexWhere((r) => r.id == requestId);
    if (index != -1) {
      final req = _scheduleRequests[index];

      // Si existía conflicto y se asignó terapeuta sustituta, actualizar la cita correspondiente
      if (req.hasConflict &&
          req.conflictingAppointmentId != null &&
          reassignedWorkerName != null) {
        final aptIndex = _appointments.indexWhere(
          (a) => a.id == req.conflictingAppointmentId,
        );
        final matches = _workers.where((w) => w.name == reassignedWorkerName);
        if (aptIndex != -1 && matches.isNotEmpty) {
          final reassignedWorker = matches.first;
          _appointments[aptIndex] = _appointments[aptIndex].copyWith(
            workerName: reassignedWorker.name,
            workerAvatar: reassignedWorker.avatarUrl,
            notes:
                '${_appointments[aptIndex].notes} [Reasignada por permiso médico de ${req.workerName}]',
          );
        }
      }

      _scheduleRequests[index] = req.copyWith(
        status: 'Aprobada',
        reassignedWorkerName: reassignedWorkerName,
      );
      notifyListeners();
    }
  }

  void rejectScheduleRequest(String requestId) {
    final index = _scheduleRequests.indexWhere((r) => r.id == requestId);
    if (index != -1) {
      _scheduleRequests[index] = _scheduleRequests[index].copyWith(
        status: 'Rechazada',
      );
      notifyListeners();
    }
  }

  // --- MÉTRICAS Y REPORTES ---

  double get totalIncomeToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day,
        )
        .fold(0.0, (sum, a) => sum + a.amountPaid);
  }

  double get totalExpectedToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day &&
              a.status != 'Cancelada',
        )
        .fold(0.0, (sum, a) => sum + a.totalAmount);
  }

  double get totalPendingBalanceToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day &&
              a.status != 'Cancelada',
        )
        .fold(0.0, (sum, a) => sum + a.balanceDue);
  }

  int get appointmentsCountToday {
    final now = DateTime.now();
    return _appointments
        .where(
          (a) =>
              a.date.year == now.year &&
              a.date.month == now.month &&
              a.date.day == now.day &&
              a.status != 'Cancelada',
        )
        .length;
  }
}
