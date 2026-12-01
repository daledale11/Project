class User {
  const User({
    required this.id,
    required this.username,
    required this.role,
    required this.groupOwnerId,
    required this.createdAt,
    this.memberId,
  });

  final int id;
  final String username;
  final String role;
  final int groupOwnerId;
  final int? memberId;
  final DateTime createdAt;

  bool get isLeader => role == 'Leader';

  factory User.fromMap(Map<String, Object?> map) {
    return User(
      id: map['id'] as int,
      username: map['username'] as String,
      role: map['role'] as String,
      groupOwnerId: map['group_owner_id'] as int,
      memberId: map['member_id'] as int?,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }
}
