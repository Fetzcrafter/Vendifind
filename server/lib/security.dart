import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

const _iterations = 600000;
final _random = Random.secure();

Uint8List _bytes(int n) => Uint8List.fromList([for (var i = 0; i < n; i++) _random.nextInt(256)]);

/// PBKDF2 mit HMAC-SHA256, ein Block (32 Byte).
List<int> pbkdf2(String password, List<int> salt, int iterations) {
  final hmac = Hmac(sha256, utf8.encode(password));
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final out = List<int>.of(u);
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return out;
}

/// Form: pbkdf2$Durchläufe$Salz$Hash
String hashPassword(String password) {
  final salt = _bytes(16);
  return 'pbkdf2\$$_iterations\$${base64Encode(salt)}\$'
      '${base64Encode(pbkdf2(password, salt, _iterations))}';
}

bool verifyPassword(String password, String stored) {
  final parts = stored.split('\$');
  if (parts.length != 4 || parts[0] != 'pbkdf2') return false;
  final expected = base64Decode(parts[3]);
  final actual = pbkdf2(password, base64Decode(parts[2]), int.parse(parts[1]));
  var difference = expected.length ^ actual.length;
  for (var i = 0; i < expected.length && i < actual.length; i++) {
    difference |= expected[i] ^ actual[i];
  }
  return difference == 0;
}

String newToken() => base64UrlEncode(_bytes(32));

/// Gespeichert wird nur der Hash des Tokens.
String tokenHash(String token) => sha256.convert(utf8.encode(token)).toString();

/// Höchstens [max] Versuche je Schlüssel in [window].
class RateLimit {
  RateLimit(this.max, this.window);

  final int max;
  final Duration window;
  final Map<String, List<DateTime>> _hits = {};

  bool allow(String key) {
    final now = DateTime.now();
    if (_hits.length > 10000) {
      _hits.removeWhere((_, list) => now.difference(list.last) > window);
    }
    final list = _hits[key] ??= [];
    list.removeWhere((t) => now.difference(t) > window);
    if (list.length >= max) return false;
    list.add(now);
    return true;
  }
}
