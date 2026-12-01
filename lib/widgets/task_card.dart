import 'package:flutter/material.dart';

import '../models/task.dart';
import 'app_helpers.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.task,
    required this.onTap,
    this.onStatusChanged,
  });

  final TaskItem task;
  final VoidCallback onTap;
  final ValueChanged<TaskStatus>? onStatusChanged;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (task.status) {
      TaskStatus.pending => const Color(0xFFE59B27),
      TaskStatus.inProgress => const Color(0xFF2878E5),
      TaskStatus.completed => const Color(0xFF2D9B70),
    };
    final priorityColor = switch (task.priority) {
      TaskPriority.low => const Color(0xFF2D9B70),
      TaskPriority.medium => const Color(0xFFE59B27),
      TaskPriority.high => const Color(0xFFD95757),
    };

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF17365D),
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _Tag(label: task.priority.label, color: priorityColor),
                ],
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 7),
                Text(
                  task.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF6D7F95)),
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _IconLabel(
                    icon: Icons.person_outline_rounded,
                    label: task.memberName ?? 'Unassigned',
                  ),
                  _IconLabel(
                    icon: Icons.event_outlined,
                    label: formatDate(task.deadline),
                  ),
                ],
              ),
              if (onStatusChanged != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PopupMenuButton<TaskStatus>(
                    tooltip: 'Change task status',
                    onSelected: onStatusChanged,
                    itemBuilder: (context) => TaskStatus.values
                        .map(
                          (status) => PopupMenuItem(
                            value: status,
                            child: Text(status.label),
                          ),
                        )
                        .toList(),
                    child: _Tag(
                      label: task.status.label,
                      color: statusColor,
                      trailing: Icons.expand_more_rounded,
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 12),
                _Tag(label: task.status.label, color: statusColor),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _IconLabel extends StatelessWidget {
  const _IconLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF8193A8)),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: Color(0xFF63758A))),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, this.trailing});

  final String label;
  final Color color;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 2),
            Icon(trailing, color: color, size: 16),
          ],
        ],
      ),
    );
  }
}
