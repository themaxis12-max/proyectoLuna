import 'package:flutter/material.dart';
import '../../widgets/app_sidebar.dart';
import '../../widgets/design_scale.dart';
import 'appointments_screen.dart';
import 'calendar_screen.dart';
import 'clients_screen.dart';
import 'dashboard_screen.dart';
import 'reports_screen.dart';
import 'schedule_requests_screen.dart';
import 'services_screen.dart';
import 'workers_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _selectedIndex = 0;

  Widget _selectedScreen() => switch (_selectedIndex) {
    // Inicio y Calendario se construyeron a menor escala que el diseño:
    // DesignScale los amplía cuando la ventana lo permite.
    0 => DesignScale(
      child: DashboardScreen(
        onNavigateTab: (index) => setState(() => _selectedIndex = index),
      ),
    ),
    1 => const AppointmentsScreen(),
    2 => const DesignScale(child: CalendarScreen()),
    3 => const ClientsScreen(),
    4 => const ServicesScreen(),
    5 => const WorkersScreen(),
    6 => const ScheduleRequestsScreen(),
    7 => const ReportsScreen(),
    _ => const SizedBox.shrink(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // El diseño usa una barra lateral de 256 px; en ventanas anchas se
          // amplía la barra (construida a 220 px) hasta ese tamaño.
          SizedBox(
            width: MediaQuery.sizeOf(context).width >= 1240 ? 256 : 220,
            child: DesignScale(
              minLogicalWidth: 220,
              maxFactor: 256 / 220,
              child: AppSidebar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: (index) {
                  setState(() => _selectedIndex = index);
                },
              ),
            ),
          ),
          Expanded(child: _selectedScreen()),
        ],
      ),
    );
  }
}
