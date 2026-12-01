import 'package:flutter/material.dart';

import '../models/user.dart';
import '../widgets/app_helpers.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.user, required this.onLogout});

  final User user;
  final VoidCallback onLogout;

  Future<void> _confirmLogout(BuildContext context) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'Your saved group data will remain on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (shouldLogout == true) onLogout();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          sectionTitle('Settings'),
          const SizedBox(height: 18),
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFFE8F1FF),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: Color(0xFF2878E5),
                ),
              ),
              title: Text(user.username),
              subtitle: Text('${user.role} account · Logged-in username'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: const ListTile(
              leading: Icon(
                Icons.info_outline_rounded,
                color: Color(0xFF2878E5),
              ),
              title: Text('Group Task Manager'),
              subtitle: Text(
                'Plan group work, share responsibilities, and track progress. '
                'Your account and tasks are stored locally on this device.',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton.tonalIcon(
            onPressed: () => _confirmLogout(context),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Log out'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }
}
