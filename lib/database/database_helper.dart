import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import '../models/member.dart';
import '../models/task.dart';
import '../models/user.dart';
import 'password_hasher.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();
  static const _databaseName = 'group_task_manager.db';
  static const _databaseVersion = 2;

  Future<Database>? _databaseFuture;

  Future<void> close() async {
    final opening = _databaseFuture;
    if (opening == null) return;
    final opened = await opening;
    await opened.close();
    _databaseFuture = null;
  }

  Future<Database> get database => _databaseFuture ??= _openDatabase();

  Future<Database> _openDatabase() async {
    try {
      if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
      final databasePath = kIsWeb
          ? _databaseName
          : path.join(await getDatabasesPath(), _databaseName);
      return await openDatabase(
        databasePath,
        version: _databaseVersion,
        onConfigure: (db) async => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: _createTables,
        onUpgrade: _upgradeDatabase,
      );
    } catch (_) {
      _databaseFuture = null;
      rethrow;
    }
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL COLLATE NOCASE UNIQUE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('Leader', 'Member')),
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE members (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_id INTEGER NOT NULL,
        user_id INTEGER UNIQUE,
        name TEXT NOT NULL,
        role TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE tasks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        member_id INTEGER,
        deadline TEXT,
        priority TEXT NOT NULL CHECK (priority IN ('Low', 'Medium', 'High')),
        status TEXT NOT NULL CHECK (
          status IN ('Pending', 'In Progress', 'Completed')
        ),
        created_at TEXT NOT NULL,
        FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE,
        FOREIGN KEY (member_id) REFERENCES members(id) ON DELETE SET NULL
      )
    ''');
    await db.execute(
      "CREATE UNIQUE INDEX one_group_leader ON users(role) WHERE role = 'Leader'",
    );
    await db.execute('CREATE INDEX members_owner_idx ON members(owner_id)');
    await db.execute('CREATE INDEX tasks_owner_idx ON tasks(owner_id)');
    await db.execute('CREATE INDEX members_user_idx ON members(user_id)');
  }

  Future<void> _upgradeDatabase(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await db.execute(
        "ALTER TABLE users ADD COLUMN role TEXT NOT NULL DEFAULT 'Member'",
      );
      await db.execute(
        'ALTER TABLE members ADD COLUMN user_id INTEGER REFERENCES users(id) ON DELETE SET NULL',
      );
      final users = await db.query('users', orderBy: 'id');
      if (users.isNotEmpty) {
        final leaderId = users.first['id'] as int;
        await db.update(
          'users',
          {'role': 'Leader'},
          where: 'id = ?',
          whereArgs: [leaderId],
        );
        await db.update('members', {'owner_id': leaderId});
        await db.update('tasks', {'owner_id': leaderId});
        for (final row in users.skip(1)) {
          final memberId = row['id'] as int;
          await db.insert('members', {
            'owner_id': leaderId,
            'user_id': memberId,
            'name': row['username'] as String,
            'role': 'Member',
            'created_at': row['created_at'] as String,
          });
        }
      }
      await db.execute(
        "CREATE UNIQUE INDEX one_group_leader ON users(role) WHERE role = 'Leader'",
      );
      await db.execute('CREATE INDEX members_user_idx ON members(user_id)');
    }
  }

  Future<bool> canCreateLeaderAccount() async {
    final rows = await (await database).rawQuery(
      "SELECT COUNT(*) AS count FROM users WHERE role = 'Leader'",
    );
    return Sqflite.firstIntValue(rows) == 0;
  }

  Future<User> register(String username, String password) async {
    final cleanUsername = username.trim();
    final passwordHash = await hashPassword(password);
    final db = await database;
    try {
      return await db.transaction((txn) async {
        final rows = await txn.rawQuery('SELECT COUNT(*) AS count FROM users');
        if (Sqflite.firstIntValue(rows) != 0) {
          throw const LeaderAlreadyExistsException();
        }
        final createdAt = DateTime.now().toIso8601String();
        final id = await txn.insert('users', {
          'username': cleanUsername,
          'password_hash': passwordHash,
          'role': 'Leader',
          'created_at': createdAt,
        });
        return User(
          id: id,
          username: cleanUsername,
          role: 'Leader',
          groupOwnerId: id,
          createdAt: DateTime.parse(createdAt),
        );
      });
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const AccountAlreadyExistsException();
      }
      rethrow;
    }
  }

  Future<User> createMemberAccount({
    required User actor,
    required String username,
    required String password,
    required String name,
    required String memberRole,
  }) async {
    final db = await database;
    final passwordHash = await hashPassword(password);
    try {
      return await db.transaction((txn) async {
        await _requireLeader(txn, actor);
        final leaderId = actor.id;
        final createdAt = DateTime.now().toIso8601String();
        final userId = await txn.insert('users', {
          'username': username.trim(),
          'password_hash': passwordHash,
          'role': 'Member',
          'created_at': createdAt,
        });
        final memberId = await txn.insert('members', {
          'owner_id': leaderId,
          'user_id': userId,
          'name': name.trim(),
          'role': memberRole.trim(),
          'created_at': createdAt,
        });
        return User(
          id: userId,
          username: username.trim(),
          role: 'Member',
          groupOwnerId: leaderId,
          memberId: memberId,
          createdAt: DateTime.parse(createdAt),
        );
      });
    } on DatabaseException catch (error) {
      if (error.isUniqueConstraintError()) {
        throw const AccountAlreadyExistsException();
      }
      rethrow;
    }
  }

  Future<User?> login(String username, String password) async {
    final db = await database;
    final rows = await db.rawQuery(
      '''
      SELECT u.*,
        CASE WHEN u.role = 'Leader' THEN u.id
             ELSE COALESCE(m.owner_id, u.id) END AS group_owner_id,
        m.id AS member_id
      FROM users u
      LEFT JOIN members m ON m.user_id = u.id
      WHERE u.username = ? COLLATE NOCASE
      LIMIT 1
      ''',
      [username.trim()],
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final storedHash = row['password_hash'] as String;
    if (!await verifyPassword(password, storedHash)) return null;
    if (needsPasswordHashUpgrade(storedHash)) {
      await db.update(
        'users',
        {'password_hash': await hashPassword(password)},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    return User.fromMap(row);
  }

  Future<List<Member>> getMembers(User actor) async {
    await _requireLeader(await database, actor);
    final rows = await (await database).rawQuery(
      '''
      SELECT m.*, u.username
      FROM members m
      LEFT JOIN users u ON u.id = m.user_id
      WHERE m.owner_id = ?
      ORDER BY m.name COLLATE NOCASE
      ''',
      [actor.id],
    );
    return rows.map(Member.fromMap).toList();
  }

  Future<int> saveMember({
    int? id,
    required User actor,
    required String name,
    required String role,
  }) async {
    final db = await database;
    await _requireLeader(db, actor);
    final ownerId = actor.id;
    if (id == null) {
      return db.insert('members', {
        'owner_id': ownerId,
        'name': name.trim(),
        'role': role.trim(),
        'created_at': DateTime.now().toIso8601String(),
      });
    }
    final updated = await db.update(
      'members',
      {'name': name.trim(), 'role': role.trim()},
      where: 'id = ? AND owner_id = ?',
      whereArgs: [id, ownerId],
    );
    if (updated == 0) throw const MemberNotFoundException();
    return updated;
  }

  Future<void> deleteMember(int id, User actor) async {
    final db = await database;
    await db.transaction((txn) async {
      await _requireLeader(txn, actor);
      final rows = await txn.query(
        'members',
        columns: ['user_id'],
        where: 'id = ? AND owner_id = ?',
        whereArgs: [id, actor.id],
      );
      if (rows.isEmpty) return;
      final memberUserId = rows.single['user_id'] as int?;
      await txn.delete(
        'members',
        where: 'id = ? AND owner_id = ?',
        whereArgs: [id, actor.id],
      );
      if (memberUserId != null) {
        await txn.delete('users', where: 'id = ?', whereArgs: [memberUserId]);
      }
    });
  }

  Future<List<TaskItem>> getTasks(
    User actor, {
    TaskStatus? status,
    int? limit,
  }) async {
    final db = await database;
    final (groupOwnerId, assignedMemberId) = await _taskScope(db, actor);
    final clauses = ['t.owner_id = ?'];
    final args = <Object?>[groupOwnerId];
    if (assignedMemberId != null) {
      clauses.add('t.member_id = ?');
      args.add(assignedMemberId);
    }
    if (status != null) {
      clauses.add('t.status = ?');
      args.add(status.label);
    }
    final rows = await db.rawQuery('''
      SELECT t.*, m.name AS member_name
      FROM tasks t
      LEFT JOIN members m ON m.id = t.member_id
      WHERE ${clauses.join(' AND ')}
      ORDER BY t.created_at DESC
      ${limit == null ? '' : 'LIMIT ?'}
      ''', limit == null ? args : [...args, limit]);
    return rows.map(TaskItem.fromMap).toList();
  }

  Future<TaskItem?> getTask(int id, User actor) async {
    final (groupOwnerId, assignedMemberId) = await _taskScope(
      await database,
      actor,
    );
    final clauses = ['t.id = ?', 't.owner_id = ?'];
    final args = <Object?>[id, groupOwnerId];
    if (assignedMemberId != null) {
      clauses.add('t.member_id = ?');
      args.add(assignedMemberId);
    }
    final rows = await (await database).rawQuery('''
      SELECT t.*, m.name AS member_name
      FROM tasks t
      LEFT JOIN members m ON m.id = t.member_id
      WHERE ${clauses.join(' AND ')}
      ''', args);
    return rows.isEmpty ? null : TaskItem.fromMap(rows.first);
  }

  Future<int> saveTask({
    int? id,
    required User actor,
    required String title,
    required String description,
    required int? memberId,
    required DateTime? deadline,
    required TaskPriority priority,
    required TaskStatus status,
  }) async {
    final db = await database;
    await _requireLeader(db, actor);
    final ownerId = actor.id;
    if (memberId != null) {
      final rows = await db.query(
        'members',
        columns: ['id'],
        where: 'id = ? AND owner_id = ?',
        whereArgs: [memberId, ownerId],
        limit: 1,
      );
      if (rows.isEmpty) throw const InvalidTaskMemberException();
    }

    final values = <String, Object?>{
      'title': title.trim(),
      'description': description.trim(),
      'member_id': memberId,
      'deadline': deadline?.toIso8601String(),
      'priority': priority.label,
      'status': status.label,
    };
    if (id == null) {
      return db.insert('tasks', {
        ...values,
        'owner_id': ownerId,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
    final updated = await db.update(
      'tasks',
      values,
      where: 'id = ? AND owner_id = ?',
      whereArgs: [id, ownerId],
    );
    if (updated == 0) throw const TaskNotFoundException();
    return updated;
  }

  Future<void> updateTaskStatus(User actor, int id, TaskStatus status) async {
    final db = await database;
    final (groupOwnerId, memberId) = await _taskScope(db, actor);
    final where = memberId == null
        ? 'id = ? AND owner_id = ?'
        : 'id = ? AND owner_id = ? AND member_id = ?';
    final args = memberId == null
        ? <Object?>[id, groupOwnerId]
        : <Object?>[id, groupOwnerId, memberId];
    final changed = await db.update(
      'tasks',
      {'status': status.label},
      where: where,
      whereArgs: args,
    );
    if (changed == 0) throw const TaskNotFoundException();
  }

  Future<void> deleteTask(int id, User actor) async {
    final db = await database;
    await _requireLeader(db, actor);
    await db.delete(
      'tasks',
      where: 'id = ? AND owner_id = ?',
      whereArgs: [id, actor.id],
    );
  }

  Future<int> countMembers(User actor) async {
    await _requireLeader(await database, actor);
    final rows = await (await database).rawQuery(
      'SELECT COUNT(*) AS count FROM members WHERE owner_id = ?',
      [actor.id],
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<Map<TaskStatus, int>> countTasksByStatus(User actor) async {
    final (groupOwnerId, assignedMemberId) = await _taskScope(
      await database,
      actor,
    );
    final where = assignedMemberId == null
        ? 'owner_id = ?'
        : 'owner_id = ? AND member_id = ?';
    final args = assignedMemberId == null
        ? <Object?>[groupOwnerId]
        : <Object?>[groupOwnerId, assignedMemberId];
    final rows = await (await database).rawQuery(
      'SELECT status, COUNT(*) AS count FROM tasks WHERE $where GROUP BY status',
      args,
    );
    final counts = {for (final status in TaskStatus.values) status: 0};
    for (final row in rows) {
      counts[TaskStatus.fromLabel(row['status'] as String)] =
          row['count'] as int;
    }
    return counts;
  }

  Future<(int, int?)> _taskScope(DatabaseExecutor db, User actor) async {
    final userRows = await db.query(
      'users',
      columns: ['role'],
      where: 'id = ?',
      whereArgs: [actor.id],
      limit: 1,
    );
    if (userRows.isEmpty) throw const PermissionDeniedException();

    final role = userRows.single['role'] as String;
    if (actor.role != role) throw const PermissionDeniedException();
    if (role == 'Leader') {
      if (!actor.isLeader || actor.groupOwnerId != actor.id) {
        throw const PermissionDeniedException();
      }
      return (actor.id, null);
    }
    if (role != 'Member' || actor.isLeader) {
      throw const PermissionDeniedException();
    }
    final memberRows = await db.query(
      'members',
      columns: ['id', 'owner_id'],
      where: 'user_id = ?',
      whereArgs: [actor.id],
      limit: 1,
    );
    if (memberRows.isEmpty) throw const PermissionDeniedException();
    final member = memberRows.single;
    final memberId = member['id'] as int;
    final groupOwnerId = member['owner_id'] as int;
    if (actor.memberId != memberId || actor.groupOwnerId != groupOwnerId) {
      throw const PermissionDeniedException();
    }
    return (groupOwnerId, memberId);
  }

  Future<void> _requireLeader(DatabaseExecutor db, User actor) async {
    if (!actor.isLeader || actor.groupOwnerId != actor.id) {
      throw const PermissionDeniedException();
    }
    final rows = await db.query(
      'users',
      columns: ['id'],
      where: "id = ? AND role = 'Leader'",
      whereArgs: [actor.id],
      limit: 1,
    );
    if (rows.isEmpty) throw const PermissionDeniedException();
  }
}

class AccountAlreadyExistsException implements Exception {
  const AccountAlreadyExistsException();
}

class LeaderAlreadyExistsException implements Exception {
  const LeaderAlreadyExistsException();
}

class PermissionDeniedException implements Exception {
  const PermissionDeniedException();
}

class MemberNotFoundException implements Exception {
  const MemberNotFoundException();
}

class InvalidTaskMemberException implements Exception {
  const InvalidTaskMemberException();
}

class TaskNotFoundException implements Exception {
  const TaskNotFoundException();
}
