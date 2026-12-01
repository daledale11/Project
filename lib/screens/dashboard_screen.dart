import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/task.dart';
import '../models/user.dart';
import '../widgets/app_helpers.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/task_card.dart';
import 'task_details_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.user,
    required this.database,
    required this.onOpenMembers,
    required this.onOpenTasks,
  });

  final User user;
  final DatabaseHelper database;
  final VoidCallback onOpenMembers;
  final VoidCallback onOpenTasks;

  @override
  State<DashboardScreen> createState() => DashboardScreenState();
}

class DashboardScreenState extends State<DashboardScreen> {
  int _memberCount = 0;
  Map<TaskStatus, int> _taskCounts = {
    for (final status in TaskStatus.values) status: 0,
  };
  List<TaskItem> _recentTasks = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final members = widget.user.isLeader
          ? await widget.database.countMembers(widget.user)
          : 0;
      final tasks = await widget.database.countTasksByStatus(widget.user);
      final recent = await widget.database.getTasks(widget.user, limit: 5);
      if (!mounted) return;
      setState(() {
        _memberCount = members;
        _taskCounts = tasks;
        _recentTasks = recent;
        _isLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load dashboard data: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _openTask(TaskItem task) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TaskDetailsScreen(
          user: widget.user,
          database: widget.database,
          taskId: task.id,
        ),
      ),
    );
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Dashboard')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _LoadError(message: _error!, onRetry: reload)
          : RefreshIndicator(
              onRefresh: reload,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                    children: [
                      Text(
                        'Hello, ${widget.user.username}',
                        style: const TextStyle(
                          color: Color(0xFF17365D),
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.user.isLeader
                            ? 'Here is how your group is doing.'
                            : 'Here is your assigned task progress.',
                        style: const TextStyle(color: Color(0xFF6D7F95)),
                      ),
                      const SizedBox(height: 20),
                      GridView(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 190,
                          mainAxisExtent: 142,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: constraints.maxWidth < 380
                              ? 1.15
                              : 1.3,
                        ),
                        children: [
                          if (widget.user.isLeader)
                            DashboardCard(
                              title: 'Group members',
                              value: _memberCount,
                              icon: Icons.groups_rounded,
                              color: const Color(0xFF2878E5),
                            ),
                          DashboardCard(
                            title: 'Total tasks',
                            value: _taskCounts.values.fold(0, (a, b) => a + b),
                            icon: Icons.checklist_rounded,
                            color: const Color(0xFF6F67D8),
                          ),
                          DashboardCard(
                            title: 'Pending',
                            value: _taskCounts[TaskStatus.pending] ?? 0,
                            icon: Icons.schedule_rounded,
                            color: const Color(0xFFE59B27),
                          ),
                          DashboardCard(
                            title: 'In progress',
                            value: _taskCounts[TaskStatus.inProgress] ?? 0,
                            icon: Icons.autorenew_rounded,
                            color: const Color(0xFF2878E5),
                          ),
                          DashboardCard(
                            title: 'Completed',
                            value: _taskCounts[TaskStatus.completed] ?? 0,
                            icon: Icons.task_alt_rounded,
                            color: const Color(0xFF2D9B70),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: sectionTitle(
                              'Recent tasks',
                              subtitle: widget.user.isLeader
                                  ? 'Latest tasks added to your group'
                                  : 'Your latest assigned tasks',
                            ),
                          ),
                          TextButton(
                            onPressed: widget.onOpenTasks,
                            child: const Text('See all'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (_recentTasks.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: emptyState(
                              'No tasks yet',
                              'Create a task to get your group started.',
                              Icons.checklist_rounded,
                            ),
                          ),
                        )
                      else
                        ..._recentTasks.map(
                          (task) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: TaskCard(
                              task: task,
                              onTap: () => _openTask(task),
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (widget.user.isLeader)
                        OutlinedButton.icon(
                          onPressed: widget.onOpenMembers,
                          icon: const Icon(Icons.group_add_outlined),
                          label: const Text('Manage group members'),
                        ),
                    ],
                  );
                },
              ),
            ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
