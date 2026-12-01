import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/task.dart';
import '../models/user.dart';
import '../widgets/app_helpers.dart';
import '../widgets/task_card.dart';
import 'task_details_screen.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.user, required this.database});

  final User user;
  final DatabaseHelper database;

  @override
  State<TasksScreen> createState() => TasksScreenState();
}

class TasksScreenState extends State<TasksScreen> {
  TaskStatus? _selectedStatus;
  List<TaskItem> _tasks = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final tasks = await widget.database.getTasks(
        widget.user,
        status: _selectedStatus,
      );
      if (!mounted) return;
      setState(() {
        _tasks = tasks;
        _isLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load tasks: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _openTask([TaskItem? task]) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TaskDetailsScreen(
          user: widget.user,
          database: widget.database,
          taskId: task?.id,
        ),
      ),
    );
    await reload();
  }

  Future<void> _changeStatus(TaskItem task, TaskStatus status) async {
    try {
      await widget.database.updateTaskStatus(widget.user, task.id, status);
      await reload();
    } on Exception catch (error) {
      if (mounted) {
        showMessage(context, 'Could not update task: $error', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      floatingActionButton: widget.user.isLeader
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: () => _openTask(),
              icon: const Icon(Icons.add_rounded),
              label: const Text('New task'),
            )
          : null,
      body: Column(
        children: [
          SizedBox(
            height: 58,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              scrollDirection: Axis.horizontal,
              children: [
                _filterChip('All Tasks', null),
                ...TaskStatus.values.map(
                  (status) => _filterChip(status.label, status),
                ),
              ],
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton.tonal(
                            onPressed: reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _tasks.isEmpty
                ? emptyState(
                    _selectedStatus == null
                        ? 'No tasks yet'
                        : 'No ${_selectedStatus!.label.toLowerCase()} tasks',
                    widget.user.isLeader
                        ? 'Add a task to plan your group’s work.'
                        : 'Tasks assigned to you will appear here.',
                    Icons.checklist_rounded,
                  )
                : RefreshIndicator(
                    onRefresh: reload,
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: _tasks.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final task = _tasks[index];
                        return TaskCard(
                          task: task,
                          onTap: () => _openTask(task),
                          onStatusChanged: (status) =>
                              _changeStatus(task, status),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, TaskStatus? status) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: _selectedStatus == status,
        onSelected: (_) {
          setState(() => _selectedStatus = status);
          reload();
        },
      ),
    );
  }
}
