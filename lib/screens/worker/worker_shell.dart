import 'package:flutter/material.dart';
import '../../widgets/app_sidebar.dart';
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
                WorkerHomeScreen(
                  onNavigateTab: (idx) => setState(() => _selectedIndex = idx),
                ),
                const WorkerAgendaScreen(),
                const WorkerRequestScreen(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
