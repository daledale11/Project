import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/member.dart';
import '../models/task.dart';
import '../models/user.dart';
import '../widgets/app_helpers.dart';

class TaskDetailsScreen extends StatefulWidget {
  const TaskDetailsScreen({
    super.key,
    required this.user,
    required this.database,
    this.taskId,
  });

  final User user;
  final DatabaseHelper database;
  final int? taskId;

  @override
  State<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends State<TaskDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  late bool _isEditing = widget.taskId == null && widget.user.isLeader;
  bool _isLoading = true;
  bool _isSaving = false;
  TaskItem? _task;
  List<Member> _members = [];
  int? _memberId;
  DateTime? _deadline;
  TaskPriority _priority = TaskPriority.medium;
  TaskStatus _status = TaskStatus.pending;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final members = widget.user.isLeader
          ? await widget.database.getMembers(widget.user)
          : <Member>[];
      final task = widget.taskId == null
          ? null
          : await widget.database.getTask(widget.taskId!, widget.user);
      if (!mounted) return;
      if (task != null) _fillForm(task);
      setState(() {
        _members = members;
        _task = task;
        _isLoading = false;
        if (widget.taskId != null && task == null) {
          _error = 'This task may have been deleted.';
        }
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load task details: $error';
        _isLoading = false;
      });
    }
  }

  void _fillForm(TaskItem task) {
    _titleController.text = task.title;
    _descriptionController.text = task.description;
    _memberId = task.memberId;
    _deadline = task.deadline;
    _priority = task.priority;
    _status = task.status;
  }

  Future<void> _pickDeadline() async {
    final today = DateTime.now();
    final deadline = await showDatePicker(
      context: context,
      initialDate: _deadline ?? today,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (deadline != null) setState(() => _deadline = deadline);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);
    try {
      await widget.database.saveTask(
        id: _task?.id,
        actor: widget.user,
        title: _titleController.text,
        description: _descriptionController.text,
        memberId: _memberId,
        deadline: _deadline,
        priority: _priority,
        status: _status,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on InvalidTaskMemberException {
      if (mounted) {
        showMessage(
          context,
          'That member is no longer available. Choose another.',
          isError: true,
        );
        await _load();
      }
    } on TaskNotFoundException {
      if (mounted) {
        showMessage(
          context,
          'This task was deleted by another action.',
          isError: true,
        );
        Navigator.of(context).pop(true);
      }
    } on Exception catch (error) {
      if (mounted) {
        showMessage(context, 'Could not save task: $error', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _delete() async {
    final task = _task;
    if (task == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('Delete “${task.title}”? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.database.deleteTask(task.id, widget.user);
      if (mounted) Navigator.of(context).pop(true);
    } on Exception catch (error) {
      if (mounted) {
        showMessage(context, 'Could not delete task: $error', isError: true);
      }
    }
  }

  Future<void> _changeStatus(TaskStatus status) async {
    final task = _task;
    if (task == null || widget.user.isLeader) return;
    try {
      await widget.database.updateTaskStatus(widget.user, task.id, status);
      await _load();
    } on Exception catch (error) {
      if (mounted) {
        showMessage(context, 'Could not update task: $error', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.taskId == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          isNew
              ? 'New task'
              : _isEditing
              ? 'Edit task'
              : 'Task details',
        ),
        actions: [
          if (widget.user.isLeader && !isNew && !_isEditing && _task != null)
            IconButton(
              tooltip: 'Edit task',
              onPressed: () => setState(() => _isEditing = true),
              icon: const Icon(Icons.edit_outlined),
            ),
          if (widget.user.isLeader && !isNew && !_isEditing && _task != null)
            IconButton(
              tooltip: 'Delete task',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? emptyState(
              _error!,
              'Return to your task list to continue.',
              Icons.info_outline,
            )
          : _isEditing
          ? _buildForm()
          : _buildDetails(),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          TextFormField(
            controller: _titleController,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Task title',
              prefixIcon: Icon(Icons.checklist_rounded),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter a task title.'
                : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _descriptionController,
            minLines: 3,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<int>(
            initialValue: _memberId ?? 0,
            decoration: const InputDecoration(
              labelText: 'Assigned member',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            items: [
              const DropdownMenuItem(value: 0, child: Text('Unassigned')),
              ..._members.map(
                (member) => DropdownMenuItem(
                  value: member.id,
                  child: Text(member.name),
                ),
              ),
            ],
            onChanged: (value) => setState(
              () => _memberId = value == null || value == 0 ? null : value,
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _pickDeadline,
            icon: const Icon(Icons.event_outlined),
            label: Text(
              _deadline == null
                  ? 'Set deadline'
                  : 'Deadline: ${formatDate(_deadline)}',
            ),
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            ),
          ),
          if (_deadline != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() => _deadline = null),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Clear deadline'),
              ),
            ),
          const SizedBox(height: 14),
          DropdownButtonFormField<TaskPriority>(
            initialValue: _priority,
            decoration: const InputDecoration(
              labelText: 'Priority',
              prefixIcon: Icon(Icons.flag_outlined),
            ),
            items: TaskPriority.values
                .map(
                  (priority) => DropdownMenuItem(
                    value: priority,
                    child: Text(priority.label),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _priority = value);
            },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<TaskStatus>(
            initialValue: _status,
            decoration: const InputDecoration(
              labelText: 'Status',
              prefixIcon: Icon(Icons.track_changes_rounded),
            ),
            items: TaskStatus.values
                .map(
                  (status) => DropdownMenuItem(
                    value: status,
                    child: Text(status.label),
                  ),
                )
                .toList(),
            onChanged: (value) {
              if (value != null) setState(() => _status = value);
            },
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      widget.taskId == null ? 'Create task' : 'Save changes',
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails() {
    final task = _task;
    if (task == null) {
      return emptyState(
        'Task not found',
        'It may have been deleted.',
        Icons.search_off_rounded,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Text(
          task.title,
          style: const TextStyle(
            color: Color(0xFF17365D),
            fontSize: 26,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text(task.status.label)),
            Chip(label: Text('${task.priority.label} priority')),
          ],
        ),
        if (!widget.user.isLeader) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<TaskStatus>(
            initialValue: task.status,
            decoration: const InputDecoration(
              labelText: 'Update your task status',
              prefixIcon: Icon(Icons.track_changes_rounded),
            ),
            items: TaskStatus.values
                .map(
                  (status) => DropdownMenuItem(
                    value: status,
                    child: Text(status.label),
                  ),
                )
                .toList(),
            onChanged: (status) {
              if (status != null && status != task.status) {
                _changeStatus(status);
              }
            },
          ),
        ],
        const SizedBox(height: 16),
        _DetailSection(
          title: 'Description',
          value: task.description.isEmpty ? 'No description' : task.description,
          icon: Icons.notes_rounded,
        ),
        _DetailSection(
          title: 'Assigned member',
          value: task.memberName ?? 'Unassigned',
          icon: Icons.person_outline_rounded,
        ),
        _DetailSection(
          title: 'Deadline',
          value: formatDate(task.deadline),
          icon: Icons.event_outlined,
        ),
        _DetailSection(
          title: 'Date created',
          value: formatDate(task.createdAt),
          icon: Icons.calendar_today_outlined,
        ),
        const SizedBox(height: 20),
        if (widget.user.isLeader) ...[
          OutlinedButton.icon(
            onPressed: () => setState(() => _isEditing = true),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit task'),
          ),
          TextButton.icon(
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete task'),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
          ),
        ],
      ],
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.title,
    required this.value,
    required this.icon,
  });

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF2878E5)),
        title: Text(
          title,
          style: const TextStyle(fontSize: 12, color: Color(0xFF6D7F95)),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFF17365D),
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
