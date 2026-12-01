import 'package:flutter_test/flutter_test.dart';
import 'package:group_task_manager/database/password_hasher.dart';

void main() {
  test(
    'password hashes are salted and verify only the original password',
    () async {
      final firstHash = await hashPassword('a secure password');
      final secondHash = await hashPassword('a secure password');

      expect(firstHash, isNot(secondHash));
      expect(await verifyPassword('a secure password', firstHash), isTrue);
      expect(await verifyPassword('another password', firstHash), isFalse);
      expect(needsPasswordHashUpgrade(firstHash), isFalse);

      final parts = firstHash.split(r'$');
      final oldIterationField = [
        parts[0],
        '_iterations',
        parts[2],
        parts[3],
      ].join(r'$');
      final oldMissingSeparator = [
        '${parts[0]}${parts[1]}',
        parts[2],
        parts[3],
      ].join(r'$');
      expect(
        await verifyPassword('a secure password', oldIterationField),
        isTrue,
      );
      expect(
        await verifyPassword('a secure password', oldMissingSeparator),
        isTrue,
      );
      expect(needsPasswordHashUpgrade(oldIterationField), isTrue);
      expect(needsPasswordHashUpgrade(oldMissingSeparator), isTrue);
      expect(
        await verifyPassword('a secure password', 'not-a-valid-hash'),
        isFalse,
      );
    },
  );
}
