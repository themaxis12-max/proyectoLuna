import 'package:flutter/material.dart';
import '../../widgets/app_sidebar.dart';
import '../../widgets/design_scale.dart';
import 'worker_agenda_screen.dart';
import 'worker_home_screen.dart';
import 'worker_request_screen.dart';

class WorkerShell extends StatefulWidget {
  const WorkerShell({super.key});

  @override
  State<WorkerShell> createState() => _WorkerShellState();
}

class _WorkerShellState extends State<WorkerShell> {
  int _selectedIndex = 0;

  Widget _selectedScreen() => switch (_selectedIndex) {
    // El Inicio se construyó a menor escala que el diseño: se amplía cuando
    // la ventana lo permite.
    0 => const DesignScale(child: WorkerHomeScreen()),
    1 => const WorkerAgendaScreen(),
    2 => const WorkerRequestScreen(),
    _ => const SizedBox.shrink(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          ScaledSidebar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) {
              setState(() => _selectedIndex = index);
            },
          ),
          Expanded(child: _selectedScreen()),
        ],
      ),
    );
  }
}
