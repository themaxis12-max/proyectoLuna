// Datos de ejemplo SOLO para las pruebas. La app arranca vacía y recibe los
// datos reales con SpaDataService.loadData (ver el texto para la base de datos).
import 'package:luna_spa/models/appointment_model.dart';
import 'package:luna_spa/models/client_model.dart';
import 'package:luna_spa/models/payment_model.dart';
import 'package:luna_spa/models/promotion_model.dart';
import 'package:luna_spa/models/schedule_request_model.dart';
import 'package:luna_spa/models/service_model.dart';
import 'package:luna_spa/models/staff_payment_model.dart';
import 'package:luna_spa/models/worker_model.dart';
import 'package:luna_spa/services/spa_data_service.dart';

/// Servicio cargado con el conjunto de datos de ejemplo del diseño.
SpaDataService demoSpaData() {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final tomorrow = today.add(const Duration(days: 1));
  final dayAfterTomorrow = today.add(const Duration(days: 2));

  final clients = [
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

  final services = [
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
      category: 'Tratamientos faciales',
      description:
          'Nutrición dérmica con ácido hialurónico, velo de colágeno y fototerapia LED regeneradora.',
      durationMinutes: 60,
      price: 48000,
    ),
    const ServiceModel(
      id: 'srv-5',
      name: 'Limpieza Facial Purificante',
      category: 'Tratamientos faciales',
      description:
          'Exfoliación enzimática, extracción suave y mascarilla calmante de arcilla rosada.',
      durationMinutes: 50,
      price: 42000,
    ),
    const ServiceModel(
      id: 'srv-6',
      name: 'Ritual Luna Serenidad',
      category: 'Extras',
      description:
          'Experiencia premium que combina hidroterapia con sales del Mar Muerto, masaje y facial botánico.',
      durationMinutes: 90,
      price: 75000,
    ),
    const ServiceModel(
      id: 'srv-7',
      name: 'Ritual Renacer de Oro',
      category: 'Extras',
      description:
          'Envoltura corporal con micropartículas de oro coloidal, masaje holístico y champán de cortesía.',
      durationMinutes: 120,
      price: 95000,
    ),
    const ServiceModel(
      id: 'srv-8',
      name: 'Hidroterapia & Sauna Herbal',
      category: 'Extras',
      description:
          'Circuito termal privado con jacuzzi de eucalipto y sauna seco aromático.',
      durationMinutes: 45,
      price: 35000,
    ),
    // Promociones y Packs
    const ServiceModel(
      id: 'srv-promo-1',
      name: 'Pack Parejas Serenidad',
      category: 'Extras',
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
      category: 'Tratamientos faciales',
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
      category: 'Extras',
      description:
          'Sesión de hidroterapia con sales marinas seguida de drenaje linfático suave y tisana détox.',
      durationMinutes: 100,
      price: 80000,
      isPromotion: true,
      originalPrice: 100000,
      discountPercentage: 20,
    ),
  ];

  final workers = [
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
      // Servicios autorizados (por nombre de servicio, como en el diseño).
      specialties: [
        'Masaje Relajante Aromático',
        'Masaje Piedras Calientes',
        'Masaje Tejido Profundo',
        'Ritual Luna Serenidad',
        'Ritual Renacer de Oro',
        'Hidroterapia & Sauna Herbal',
        'Pack Parejas Serenidad',
      ],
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
      specialties: [
        'Facial Hidratación Profunda',
        'Limpieza Facial Purificante',
        'Dúo Facial Glow + Espalda',
        'Ritual Luna Serenidad',
        'Ritual Renacer de Oro',
      ],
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
      specialties: [
        'Masaje Relajante Aromático',
        'Masaje Piedras Calientes',
        'Masaje Tejido Profundo',
      ],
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
      specialties: [
        'Ritual Luna Serenidad',
        'Ritual Renacer de Oro',
        'Hidroterapia & Sauna Herbal',
        'Pack Parejas Serenidad',
      ],
      assignedAppointmentsCount: 0,
    ),
  ];

  final appointments = [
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
      startedAt: '09:32',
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
      serviceCategory: 'Tratamientos faciales',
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
      serviceCategory: 'Extras',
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
      notes: 'Tiene conflicto con solicitud de horario médico de Martín Vega.',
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
      serviceCategory: 'Tratamientos faciales',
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
      serviceCategory: 'Extras',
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

  final scheduleRequests = [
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
      justification: 'Trámite notarial y bancario impostergable en el centro.',
      status: 'Pendiente',
      hasConflict: false,
    ),
  ];

  final staffPayments = [
    StaffPaymentModel(
      id: 'sp-1',
      workerName: 'Camila Navarrete',
      concept: 'Comisión servicio Limpieza Facial Purificante',
      method: 'Transferencia',
      amount: 22500,
      date: DateTime(now.year, now.month, now.day, 13, 30),
    ),
    StaffPaymentModel(
      id: 'sp-2',
      workerName: 'Martín Vega',
      concept: 'Comisión Ritual Luna Serenidad',
      method: 'Efectivo',
      amount: 26000,
      date: DateTime(now.year, now.month, now.day, 11, 45),
    ),
    StaffPaymentModel(
      id: 'sp-3',
      workerName: 'Daniela Paz',
      concept: 'Bono de puntualidad y turno matutino',
      method: 'Transferencia',
      amount: 9500,
      date: DateTime(now.year, now.month, now.day, 10, 15),
    ),
  ];

  final now2 = DateTime.now();
  final base = services.where((s) => s.isActive).take(2).toList();
  final normal = base.fold(0.0, (s, e) => s + e.price);
  final promotions = [
    PromotionModel(
      id: 'promo-1',
      name: 'Ritual Dúo Masaje & Masaje',
      description: 'Combinación de ${base[0].name} seguida de ${base[1].name}.',
      type: 'Paquete de servicios',
      serviceNames: [base[0].name, base[1].name],
      normalPrice: normal,
      finalPrice: normal - 15000,
      startDate: DateTime(now2.year, now2.month, 1),
      endDate: DateTime(now2.year, now2.month + 2, 0),
      status: 'Activa',
    ),
  ];

  return SpaDataService()..loadData(
    clients: clients,
    services: services,
    workers: workers,
    appointments: appointments,
    scheduleRequests: scheduleRequests,
    staffPayments: staffPayments,
    promotions: promotions,
  );
}
