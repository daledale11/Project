import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:group_task_manager/database/database_helper.dart';

void main() {
  test('web account registration is saved in browser SQLite', () async {
    final database = DatabaseHelper.instance;
    final username = 'web_${DateTime.now().microsecondsSinceEpoch}';
    final user = await database.register(username, 'web test password');

    expect(user.username, username);
    await database.close();

    final signedIn = await database.login(username, 'web test password');
    expect(signedIn?.id, user.id);
    await database.close();
  }, skip: !kIsWeb);
}
