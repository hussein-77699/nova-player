import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

/// Password hashing for the hidden-items vault.
///
/// The password itself is never stored: only a random salt and an iterated
/// SHA-256 hash of (salt + password) are persisted.
class VaultAuth {
  static const int _iterations = 10000;

  static String newSalt() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    return base64Encode(bytes);
  }

  static String hashPassword(String password, String salt) {
    var digest = sha256.convert(utf8.encode('$salt:$password')).bytes;
    for (var i = 1; i < _iterations; i++) {
      digest = sha256.convert([...digest, ...utf8.encode(salt)]).bytes;
    }
    return base64Encode(digest);
  }

  static bool verify(String password, String salt, String expectedHash) {
    final actual = hashPassword(password, salt);
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}
