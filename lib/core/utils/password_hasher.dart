import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Utilitas hashing kata sandi menggunakan PBKDF2-HMAC-SHA256 dengan salt acak.
/// Format tersimpan: `pbkdf2_sha256$<iterations>$<base64Salt>$<base64Hash>`
class PasswordHasher {
  PasswordHasher._();

  static const String _algorithm = 'pbkdf2_sha256';
  static const int _defaultIterations = 12000;
  static const int _saltLength = 16;
  static const int _derivedKeyLength = 32;

  /// Menghasilkan hash aman dari kata sandi plaintext.
  static String hash(String password, {int iterations = _defaultIterations}) {
    final random = Random.secure();
    final salt = Uint8List.fromList(
      List<int>.generate(_saltLength, (_) => random.nextInt(256)),
    );
    final dk = _pbkdf2(
      password: utf8.encode(password),
      salt: salt,
      iterations: iterations,
      dkLen: _derivedKeyLength,
    );
    return '$_algorithm\$$iterations\$${base64Encode(salt)}\$${base64Encode(dk)}';
  }

  /// Memverifikasi kata sandi terhadap hash tersimpan dengan perbandingan constant-time.
  static bool verify(String password, String storedHash) {
    final parts = storedHash.split('\$');
    if (parts.length != 4 || parts[0] != _algorithm) {
      return false;
    }

    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations < 1) {
      return false;
    }

    try {
      final salt = base64Decode(parts[2]);
      final expected = base64Decode(parts[3]);
      final actual = _pbkdf2(
        password: utf8.encode(password),
        salt: salt,
        iterations: iterations,
        dkLen: expected.length,
      );
      return _constantTimeEquals(actual, expected);
    } catch (_) {
      return false;
    }
  }

  static bool isHashed(String value) {
    final parts = value.split('\$');
    return parts.length == 4 && parts[0] == _algorithm;
  }

  static Uint8List _pbkdf2({
    required List<int> password,
    required List<int> salt,
    required int iterations,
    required int dkLen,
  }) {
    final hmac = Hmac(sha256, password);
    const hashLen = 32;
    final numBlocks = (dkLen + hashLen - 1) ~/ hashLen;
    final output = BytesBuilder();

    for (var blockIndex = 1; blockIndex <= numBlocks; blockIndex++) {
      final blockBytes = Uint8List(4)
        ..buffer.asByteData().setUint32(0, blockIndex, Endian.big);
      final initialInput = Uint8List(salt.length + 4)
        ..setAll(0, salt)
        ..setAll(salt.length, blockBytes);

      var u = hmac.convert(initialInput).bytes;
      final t = Uint8List.fromList(u);

      for (var i = 1; i < iterations; i++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }
      output.add(t);
    }

    return Uint8List.sublistView(output.toBytes(), 0, dkLen);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
