class Member {
  const Member({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.role,
    required this.createdAt,
    this.userId,
    this.username,
  });

  final int id;
  final int ownerId;
  final String name;
  final String role;
  final DateTime createdAt;
  final int? userId;
  final String? username;

  factory Member.fromMap(Map<String, Object?> map) {
    return Member(
      id: map['id'] as int,
      ownerId: map['owner_id'] as int,
      name: map['name'] as String,
      role: map['role'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      userId: map['user_id'] as int?,
      username: map['username'] as String?,
    );
  }
}
