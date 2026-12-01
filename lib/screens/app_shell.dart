import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/user.dart';
import 'dashboard_screen.dart';
import 'members_screen.dart';
import 'settings_screen.dart';
import 'tasks_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.user, required this.onLogout});

  final User user;
  final VoidCallback onLogout;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final _dashboardKey = GlobalKey<DashboardScreenState>();
  final _membersKey = GlobalKey<MembersScreenState>();
  final _tasksKey = GlobalKey<TasksScreenState>();
  int _selectedIndex = 0;

  void _selectDestination(int index) {
    setState(() => _selectedIndex = index);
    if (widget.user.isLeader) {
      switch (index) {
        case 0:
          _dashboardKey.currentState?.reload();
          break;
        case 1:
          _membersKey.currentState?.reload();
          break;
        case 2:
          _tasksKey.currentState?.reload();
          break;
      }
    } else {
      switch (index) {
        case 0:
          _dashboardKey.currentState?.reload();
          break;
        case 1:
          _tasksKey.currentState?.reload();
          break;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final database = DatabaseHelper.instance;
    final dashboard = DashboardScreen(
      key: _dashboardKey,
      user: widget.user,
      database: database,
      onOpenMembers: () => _selectDestination(1),
      onOpenTasks: () => _selectDestination(widget.user.isLeader ? 2 : 1),
    );
    final tasks = TasksScreen(
      key: _tasksKey,
      user: widget.user,
      database: database,
    );
    final pages = widget.user.isLeader
        ? [
            dashboard,
            MembersScreen(
              key: _membersKey,
              user: widget.user,
              database: database,
            ),
            tasks,
            SettingsScreen(user: widget.user, onLogout: widget.onLogout),
          ]
        : [
            dashboard,
            tasks,
            SettingsScreen(user: widget.user, onLogout: widget.onLogout),
          ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectDestination,
        destinations: widget.user.isLeader
            ? const [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  selectedIcon: Icon(Icons.space_dashboard_rounded),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups_rounded),
                  label: 'Members',
                ),
                NavigationDestination(
                  icon: Icon(Icons.checklist_rounded),
                  label: 'Tasks',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                ),
              ]
            : const [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  selectedIcon: Icon(Icons.space_dashboard_rounded),
                  label: 'Dashboard',
                ),
                NavigationDestination(
                  icon: Icon(Icons.checklist_rounded),
                  label: 'My tasks',
                ),
                NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_rounded),
                  label: 'Settings',
                ),
              ],
      ),
    );
  }
}
