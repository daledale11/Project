import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../models/member.dart';
import '../models/user.dart';
import '../widgets/app_helpers.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key, required this.user, required this.database});

  final User user;
  final DatabaseHelper database;

  @override
  State<MembersScreen> createState() => MembersScreenState();
}

class MembersScreenState extends State<MembersScreen> {
  List<Member> _members = [];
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
      final members = await widget.database.getMembers(widget.user);
      if (!mounted) return;
      setState(() {
        _members = members;
        _isLoading = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load group members: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _editMember([Member? member]) async {
    final result =
        await showDialog<
          ({String name, String role, String? username, String? password})
        >(
          context: context,
          builder: (_) => _MemberEditor(
            member: member,
            createAccount: member == null && widget.user.isLeader,
          ),
        );
    if (result == null) return;
    try {
      if (member == null) {
        await widget.database.createMemberAccount(
          actor: widget.user,
          username: result.username!,
          password: result.password!,
          name: result.name,
          memberRole: result.role,
        );
      } else {
        await widget.database.saveMember(
          id: member.id,
          actor: widget.user,
          name: result.name,
          role: result.role,
        );
      }
      await reload();
      if (mounted) {
        showMessage(
          context,
          member == null ? 'Member account created.' : 'Member saved.',
        );
      }
    } on MemberNotFoundException {
      if (mounted) {
        showMessage(
          context,
          'This member was deleted by another action.',
          isError: true,
        );
        await reload();
      }
    } on AccountAlreadyExistsException {
      if (mounted) {
        showMessage(context, 'That username is already taken.', isError: true);
      }
    } on Exception catch (error) {
      if (mounted) {
        showMessage(context, 'Could not save member: $error', isError: true);
      }
    }
  }

  Future<void> _deleteMember(Member member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete member?'),
        content: Text(
          'Delete ${member.name}? Any tasks assigned to this member will become unassigned.',
        ),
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
      await widget.database.deleteMember(member.id, widget.user);
      await reload();
      if (mounted) showMessage(context, 'Member deleted.');
    } on Exception catch (error) {
      if (mounted) {
        showMessage(context, 'Could not delete member: $error', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Group members')),
      floatingActionButton: widget.user.isLeader
          ? FloatingActionButton.extended(
              heroTag: null,
              onPressed: _editMember,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Create member account'),
            )
          : null,
      body: _isLoading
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
          : _members.isEmpty
          ? emptyState(
              'No group members yet',
              'Add your teammates and the responsibilities they handle.',
              Icons.groups_outlined,
            )
          : RefreshIndicator(
              onRefresh: reload,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
                itemCount: _members.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final member = _members[index];
                  return Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 6, 8),
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE8F1FF),
                        foregroundColor: const Color(0xFF2878E5),
                        child: Text(
                          member.name.isEmpty
                              ? '?'
                              : member.name.characters.first.toUpperCase(),
                        ),
                      ),
                      title: Text(
                        member.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        member.username == null
                            ? member.role
                            : '${member.role} · @${member.username}',
                      ),
                      trailing: PopupMenuButton<String>(
                        onSelected: (action) {
                          if (action == 'edit') _editMember(member);
                          if (action == 'delete') _deleteMember(member);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'edit', child: Text('Edit')),
                          PopupMenuItem(value: 'delete', child: Text('Delete')),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }
}

class _MemberEditor extends StatefulWidget {
  const _MemberEditor({this.member, this.createAccount = false});

  final Member? member;
  final bool createAccount;

  @override
  State<_MemberEditor> createState() => _MemberEditorState();
}

class _MemberEditorState extends State<_MemberEditor> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(
    text: widget.member?.name ?? '',
  );
  late final _roleController = TextEditingController(
    text: widget.member?.role ?? '',
  );
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(context, (
      name: _nameController.text.trim(),
      role: _roleController.text.trim(),
      username: widget.createAccount ? _usernameController.text.trim() : null,
      password: widget.createAccount ? _passwordController.text : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.member == null ? 'Create member account' : 'Edit member',
      ),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a member name.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _roleController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Role or responsibility',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a role or responsibility.'
                  : null,
            ),
            if (widget.createAccount) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(labelText: 'Login username'),
                validator: (value) {
                  final username = value?.trim() ?? '';
                  return RegExp(r'^[A-Za-z0-9_]{3,24}$').hasMatch(username)
                      ? null
                      : 'Use 3–24 letters, numbers, or underscores.';
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Initial password',
                  helperText: 'At least 8 characters',
                ),
                validator: (value) => value == null || value.length < 8
                    ? 'Use at least 8 characters.'
                    : null,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(widget.createAccount ? 'Create account' : 'Save'),
        ),
      ],
    );
  }
}
