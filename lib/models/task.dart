enum TaskStatus {
  pending('Pending'),
  inProgress('In Progress'),
  completed('Completed');

  const TaskStatus(this.label);

  final String label;

  static TaskStatus fromLabel(String label) {
    return TaskStatus.values.firstWhere(
      (status) => status.label == label,
      orElse: () => TaskStatus.pending,
    );
  }
}

enum TaskPriority {
  low('Low'),
  medium('Medium'),
  high('High');

  const TaskPriority(this.label);

  final String label;

  static TaskPriority fromLabel(String label) {
    return TaskPriority.values.firstWhere(
      (priority) => priority.label == label,
      orElse: () => TaskPriority.medium,
    );
  }
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.description,
    required this.memberId,
    required this.deadline,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.memberName,
  });

  final int id;
  final int ownerId;
  final String title;
  final String description;
  final int? memberId;
  final DateTime? deadline;
  final TaskPriority priority;
  final TaskStatus status;
  final DateTime createdAt;
  final String? memberName;

  factory TaskItem.fromMap(Map<String, Object?> map) {
    return TaskItem(
      id: map['id'] as int,
      ownerId: map['owner_id'] as int,
      title: map['title'] as String,
      description: map['description'] as String,
      memberId: map['member_id'] as int?,
      deadline: map['deadline'] == null
          ? null
          : DateTime.parse(map['deadline'] as String),
      priority: TaskPriority.fromLabel(map['priority'] as String),
      status: TaskStatus.fromLabel(map['status'] as String),
      createdAt: DateTime.parse(map['created_at'] as String),
      memberName: map['member_name'] as String?,
    );
  }
}
