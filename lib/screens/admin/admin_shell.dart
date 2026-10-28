import 'package:flutter/material.dart';
import '../../widgets/app_sidebar.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          AppSidebar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
          ),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: [
                DashboardScreen(
                  onNavigateTab: (idx) => setState(() => _selectedIndex = idx),
                ),
                const AppointmentsScreen(),
                const CalendarScreen(),
                const ClientsScreen(),
                const ServicesScreen(),
                const WorkersScreen(),
                const ScheduleRequestsScreen(),
                const ReportsScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
