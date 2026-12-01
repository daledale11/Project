import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as cryptography;
import 'package:flutter/foundation.dart';

const _iterations = 600000;
const _keyLength = 32;

Future<String> hashPassword(String password) async {
  final random = Random.secure();
  final salt = List<int>.generate(16, (_) => random.nextInt(256));
  final derivedKey = kIsWeb
      ? await _deriveWebKey(password, salt, _iterations)
      : await Isolate.run(
          () =>
              _deriveKey(utf8.encode(password), salt, _iterations, _keyLength),
        );
  return 'pbkdf2-sha256\$$_iterations\$'
      '${base64UrlEncode(salt)}\$${base64UrlEncode(derivedKey)}';
}

Future<bool> verifyPassword(String password, String encodedHash) async {
  final parts = encodedHash.split(r'$');

  final String saltText;
  final String expectedText;
  final int? rounds;
  if (parts.length == 4 && parts[0] == 'pbkdf2-sha256') {
    rounds = parts[1] == '_iterations' ? _iterations : int.tryParse(parts[1]);
    saltText = parts[2];
    expectedText = parts[3];
  } else if (parts.length == 3) {
    final oldPrefix = RegExp(r'^pbkdf2-sha256(\d+)$').firstMatch(parts[0]);
    rounds = int.tryParse(oldPrefix?.group(1) ?? '');
    saltText = parts[1];
    expectedText = parts[2];
  } else {
    return false;
  }
  final validRounds = rounds;
  if (validRounds == null || validRounds < 10000 || validRounds > 1000000) {
    return false;
  }

  try {
    final salt = _decodeBase64Url(saltText);
    final expected = _decodeBase64Url(expectedText);
    if (salt.length < 16 || expected.length != _keyLength) return false;

    final actual = kIsWeb
        ? await _deriveWebKey(password, salt, validRounds)
        : await Isolate.run(
            () => _deriveKey(
              utf8.encode(password),
              salt,
              validRounds,
              expected.length,
            ),
          );
    var difference = 0;
    for (var index = 0; index < expected.length; index++) {
      difference |= expected[index] ^ actual[index];
    }
    return difference == 0;
  } on FormatException {
    return false;
  }
}

bool needsPasswordHashUpgrade(String encodedHash) {
  final parts = encodedHash.split(r'$');
  return (parts.length == 4 &&
          parts[0] == 'pbkdf2-sha256' &&
          parts[1] == '_iterations') ||
      (parts.length == 3 && RegExp(r'^pbkdf2-sha256\d+$').hasMatch(parts[0]));
}

List<int> _decodeBase64Url(String value) {
  final padding = '=' * ((4 - value.length % 4) % 4);
  return base64Url.decode('$value$padding');
}

List<int> _deriveKey(
  List<int> password,
  List<int> salt,
  int rounds,
  int length,
) {
  final hmac = Hmac(sha256, password);
  final block = <int>[...salt, 0, 0, 0, 1];
  var current = hmac.convert(block).bytes;
  final result = List<int>.from(current);

  for (var round = 1; round < rounds; round++) {
    current = hmac.convert(current).bytes;
    for (var index = 0; index < result.length; index++) {
      result[index] ^= current[index];
    }
  }
  return result.sublist(0, length);
}

Future<List<int>> _deriveWebKey(
  String password,
  List<int> salt,
  int rounds,
) async {
  final pbkdf2 = cryptography.Pbkdf2(
    macAlgorithm: cryptography.Hmac.sha256(),
    iterations: rounds,
    bits: _keyLength * 8,
  );
  final secretKey = await pbkdf2.deriveKeyFromPassword(
    password: password,
    nonce: salt,
  );
  return secretKey.extractBytes();
}
