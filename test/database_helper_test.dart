import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import 'package:group_task_manager/database/database_helper.dart';
import 'package:group_task_manager/models/task.dart';
import 'package:group_task_manager/models/user.dart';

void main() {
  late String databasePath;
  final helper = DatabaseHelper.instance;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    databasePath = path.join(await getDatabasesPath(), 'group_task_manager.db');
    await databaseFactory.deleteDatabase(databasePath);
    final legacy = await openDatabase(
      databasePath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            username TEXT NOT NULL COLLATE NOCASE UNIQUE,
            password_hash TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE members (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            owner_id INTEGER NOT NULL,
            name TEXT NOT NULL,
            role TEXT NOT NULL,
            created_at TEXT NOT NULL,
            FOREIGN KEY (owner_id) REFERENCES users(id) ON DELETE CASCADE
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
        await db.insert('users', {
          'id': 1,
          'username': 'legacy_leader',
          'password_hash': 'legacy',
          'created_at': '2025-01-01T00:00:00.000',
        });
        await db.insert('users', {
          'id': 2,
          'username': 'legacy_member',
          'password_hash': 'legacy',
          'created_at': '2025-01-02T00:00:00.000',
        });
        await db.insert('members', {
          'id': 10,
          'owner_id': 2,
          'name': 'Existing teammate',
          'role': 'Design',
          'created_at': '2025-01-02T00:00:00.000',
        });
        await db.insert('tasks', {
          'id': 20,
          'owner_id': 2,
          'title': 'Existing assigned task',
          'description': '',
          'member_id': 10,
          'priority': 'High',
          'status': 'In Progress',
          'created_at': '2025-01-03T00:00:00.000',
        });
      },
    );
    await legacy.close();
  });

  tearDownAll(() async {
    await helper.close();
    await databaseFactory.deleteDatabase(databasePath);
  });

  test('version 1 data upgrades into one shared group', () async {
    final db = await helper.database;
    final legacyLeader = User(
      id: 1,
      username: 'legacy_leader',
      role: 'Leader',
      groupOwnerId: 1,
      createdAt: DateTime(2025, 1, 1),
    );
    final users = await db.query('users', orderBy: 'id');
    expect(users.map((row) => row['role']), ['Leader', 'Member']);
    final members = await helper.getMembers(legacyLeader);
    expect(members.map((member) => member.name), [
      'Existing teammate',
      'legacy_member',
    ]);
    final legacyMember = members.singleWhere(
      (member) => member.username == 'legacy_member',
    );
    expect(legacyMember.userId, 2);
    final tasks = await helper.getTasks(legacyLeader);
    expect(tasks.single.title, 'Existing assigned task');
    expect(tasks.single.memberId, 10);
    await db.delete('tasks');
    await db.delete('members');
    await db.delete('users');
  });

  test(
    'leader and member sessions share assignments with role permissions',
    () async {
      final leader = await helper.register('team_leader', 'a secure password');
      expect(leader.isLeader, isTrue);
      await expectLater(
        helper.register('another_leader', 'another password'),
        throwsA(isA<LeaderAlreadyExistsException>()),
      );

      final member = await helper.createMemberAccount(
        actor: leader,
        username: 'student_one',
        password: 'student password',
        name: 'Alex Student',
        memberRole: 'Research',
      );
      expect(member.isLeader, isFalse);
      expect(member.groupOwnerId, leader.id);
      expect(member.memberId, isNotNull);
      final firstLogin = await helper.login('STUDENT_ONE', 'student password');
      expect(firstLogin?.id, member.id);
      expect(firstLogin?.memberId, member.memberId);
      await expectLater(
        helper.getMembers(member),
        throwsA(isA<PermissionDeniedException>()),
      );
      await expectLater(
        helper.createMemberAccount(
          actor: leader,
          username: 'student_one',
          password: 'a different password',
          name: 'Duplicate Student',
          memberRole: 'Member',
        ),
        throwsA(isA<AccountAlreadyExistsException>()),
      );
      expect(await helper.getMembers(leader), hasLength(1));
      final secondMember = await helper.createMemberAccount(
        actor: leader,
        username: 'student_two',
        password: 'second password',
        name: 'Sam Student',
        memberRole: 'Design',
      );
      await expectLater(
        helper.createMemberAccount(
          actor: member,
          username: 'unauthorized',
          password: 'student password',
          name: 'Unauthorized',
          memberRole: 'Member',
        ),
        throwsA(isA<PermissionDeniedException>()),
      );

      final taskId = await helper.saveTask(
        actor: leader,
        title: 'Prepare presentation',
        description: 'Draft the final slides.',
        memberId: member.memberId,
        deadline: DateTime(2026, 12, 1),
        priority: TaskPriority.high,
        status: TaskStatus.pending,
      );
      final unassignedTaskId = await helper.saveTask(
        actor: leader,
        title: 'Leader-only planning',
        description: '',
        memberId: null,
        deadline: null,
        priority: TaskPriority.low,
        status: TaskStatus.pending,
      );
      final otherMembersTaskId = await helper.saveTask(
        actor: leader,
        title: 'Review design',
        description: '',
        memberId: secondMember.memberId,
        deadline: null,
        priority: TaskPriority.medium,
        status: TaskStatus.pending,
      );
      final signedInMember = (await helper.login(
        'student_one',
        'student password',
      ))!;
      expect((await helper.getTasks(signedInMember)).map((task) => task.id), [
        taskId,
      ]);
      expect(await helper.getTask(unassignedTaskId, signedInMember), isNull);
      expect(await helper.getTask(otherMembersTaskId, signedInMember), isNull);
      final forgedAssignment = User(
        id: signedInMember.id,
        username: signedInMember.username,
        role: signedInMember.role,
        groupOwnerId: signedInMember.groupOwnerId,
        memberId: secondMember.memberId,
        createdAt: signedInMember.createdAt,
      );
      await expectLater(
        helper.getTasks(forgedAssignment),
        throwsA(isA<PermissionDeniedException>()),
      );

      await helper.updateTaskStatus(
        signedInMember,
        taskId,
        TaskStatus.inProgress,
      );
      expect(
        (await helper.getTask(taskId, leader))?.status,
        TaskStatus.inProgress,
      );
      await expectLater(
        helper.updateTaskStatus(
          signedInMember,
          unassignedTaskId,
          TaskStatus.completed,
        ),
        throwsA(isA<TaskNotFoundException>()),
      );
      await expectLater(
        helper.updateTaskStatus(
          signedInMember,
          otherMembersTaskId,
          TaskStatus.completed,
        ),
        throwsA(isA<TaskNotFoundException>()),
      );
      final leaderSession = (await helper.login(
        'team_leader',
        'a secure password',
      ))!;
      expect(
        (await helper.getTask(taskId, leaderSession))?.status,
        TaskStatus.inProgress,
      );
      await expectLater(
        helper.deleteTask(taskId, signedInMember),
        throwsA(isA<PermissionDeniedException>()),
      );
      await expectLater(
        helper.saveTask(
          actor: signedInMember,
          title: 'Unauthorized task',
          description: '',
          memberId: signedInMember.memberId,
          deadline: null,
          priority: TaskPriority.low,
          status: TaskStatus.pending,
        ),
        throwsA(isA<PermissionDeniedException>()),
      );
      await expectLater(
        helper.deleteMember(signedInMember.memberId!, signedInMember),
        throwsA(isA<PermissionDeniedException>()),
      );

      await helper.deleteMember(member.memberId!, leader);
      expect(await helper.login('student_one', 'student password'), isNull);
      expect(await helper.getTask(taskId, leader), isNotNull);
      expect((await helper.getTask(taskId, leader))?.memberId, isNull);
      expect(
        (await helper.getTask(otherMembersTaskId, leader))?.memberId,
        secondMember.memberId,
      );
      await helper.deleteTask(taskId, leader);
      await helper.deleteTask(unassignedTaskId, leader);
      await helper.deleteTask(otherMembersTaskId, leader);
      await helper.deleteMember(secondMember.memberId!, leader);
      expect(await helper.getTasks(leader), isEmpty);
      expect(
        (await helper.countTasksByStatus(leader))[TaskStatus.inProgress],
        0,
      );
    },
  );

  test('login upgrades the legacy password hash format', () async {
    final leader = await helper.login('team_leader', 'a secure password');
    expect(leader, isNotNull);
    final rows = await (await helper.database).query(
      'users',
      columns: ['password_hash'],
      where: 'id = ?',
      whereArgs: [leader!.id],
    );
    final hashParts = (rows.single['password_hash'] as String).split(r'$');
    await (await helper.database).update(
      'users',
      {
        'password_hash': [
          hashParts[0],
          '_iterations',
          hashParts[2],
          hashParts[3],
        ].join(r'$'),
      },
      where: 'id = ?',
      whereArgs: [leader.id],
    );
    expect(await helper.login('TEAM_LEADER', 'a secure password'), isNotNull);
    final upgraded = await (await helper.database).query(
      'users',
      columns: ['password_hash'],
      where: 'id = ?',
      whereArgs: [leader.id],
    );
    expect(
      (upgraded.single['password_hash'] as String).split(r'$')[1],
      '600000',
    );
    expect(await helper.login('team_leader', 'wrong password'), isNull);
  });
}
