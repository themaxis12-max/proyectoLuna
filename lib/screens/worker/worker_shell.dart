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
    0 => DesignScale(
      child: WorkerHomeScreen(
        onNavigateTab: (index) => setState(() => _selectedIndex = index),
      ),
    ),
    1 => WorkerAgendaScreen(
      onNavigateTab: (index) => setState(() => _selectedIndex = index),
    ),
    2 => WorkerRequestScreen(
      onNavigateTab: (index) => setState(() => _selectedIndex = index),
    ),
    _ => const SizedBox.shrink(),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // Barra lateral de 256 px como en el diseño cuando la ventana es
          // ancha (la barra se construyó a 220 px).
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
