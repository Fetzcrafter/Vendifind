/// Server für Vendifind. Läuft auf PC und in der App.
///
/// Mit [SqliteStore] ohne Anmeldung (nur im eigenen Netz betreiben), mit einer
/// [AccountStore]-Ablage (SQLite oder PostgreSQL) mit Konten. Verschlüsselt selbst nicht.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'security.dart';
import 'store.dart';

export 'network.dart';
export 'store.dart';

const serverVersion = '0.3.0';

/// Muss zu den Kategorien der App passen (wird dort getestet).
const categories = {
  'snack', 'drinks', 'food', 'kiosk', 'shop', 'tobacco', 'vape', 'atm', 'universal',
};

const _maxBody = 16 * 1024;

// Außerhalb der Klasse, damit nichts Unnötiges ins Isolate wandert.
Future<String> _newDummyHash() => Isolate.run(() => hashPassword(newToken()));

class VendifindServer {
  VendifindServer(File dataFile) : store = SqliteStore(dataFile);
  VendifindServer.withStore(this.store);

  final Store store;
  HttpServer? _http;

  final _loginsByEmail = RateLimit(5, const Duration(minutes: 1));
  final _loginsByAddress = RateLimit(30, const Duration(minutes: 10));
  final _registrations = RateLimit(10, const Duration(hours: 1));
  final _writes = RateLimit(120, const Duration(hours: 1));
  // Gleiche Rechenzeit, auch wenn es die Adresse nicht gibt.
  late final Future<String> _dummyHash = _newDummyHash();

  int get port => _http!.port;

  Future<void> start({Object? address, int port = 8080}) async {
    final http = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port);
    if (store is AccountStore) await _dummyHash; // vorab, damit später nichts hängt
    http.listen(_handle);
    _http = http;
  }

  Future<void> stop() async {
    await _http?.close(force: true);
    _http = null;
    await store.close();
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final path = request.uri.pathSegments;
      final method = request.method;
      if (method == 'GET' && path.length == 1 && path[0] == 'health') {
        await _send(request, 200,
            {'app': 'vendifind', 'version': serverVersion, 'accounts': store is AccountStore});
      } else if (method == 'GET' && path.length == 1 && path[0] == 'machines') {
        final list = await store.list(_box(request.uri.queryParameters));
        await _send(request, 200, {'machines': list});
      } else if (method == 'POST' && path.length == 1 && path[0] == 'machines') {
        final user = await _user(request);
        await _add(request, await _body(request), user);
      } else if (method == 'POST' &&
          path.length == 3 &&
          path[0] == 'machines' &&
          path[2] == 'reports') {
        final user = await _user(request);
        await _report(request, path[1], await _body(request), user);
      } else if (method == 'POST' && path.length == 2 && path[0] == 'auth') {
        await _auth(request, path[1]);
      } else {
        await _send(request, 404, {'error': 'Unbekannte Adresse.'});
      }
    } on Rejected catch (e) {
      await _send(request, e.status, {'error': e.message});
    } catch (e) {
      stderr.writeln('Fehler: $e');
      await _send(request, 500, {'error': 'Fehler im Server.'});
    }
  }

  List<double>? _box(Map<String, String> query) {
    final box = [for (final k in ['south', 'west', 'north', 'east']) query[k]];
    if (box.every((v) => v == null)) return null;
    final n = [for (final v in box) double.tryParse(v ?? '')];
    if (n.any((v) => v == null || !v.isFinite)) throw Rejected(400, 'Ausschnitt unvollständig.');
    return n.cast<double>();
  }

  String? _token(HttpRequest request) {
    final header = request.headers.value('authorization') ?? '';
    return header.startsWith('Bearer ') ? header.substring(7) : null;
  }

  /// Angemeldeter Benutzer; ohne Konten immer null, mit Konten Pflicht.
  Future<String?> _user(HttpRequest request) async {
    final accounts = store;
    if (accounts is! AccountStore) return null;
    final token = _token(request);
    final user = token == null ? null : await accounts.sessionUser(tokenHash(token));
    if (user == null) throw Rejected(401, 'Bitte anmelden.');
    if (!_writes.allow(user)) throw Rejected(429, 'Zu viele Einträge, bitte später.');
    return user;
  }

  Future<void> _auth(HttpRequest request, String action) async {
    final accounts = store;
    if (accounts is! AccountStore) throw Rejected(404, 'Dieser Server hat keine Konten.');
    final body = await _body(request);
    if (action == 'logout') {
      final token = _token(request);
      if (token != null) await accounts.endSession(tokenHash(token));
      return _send(request, 200, {'ok': true});
    }
    if (action != 'login' && action != 'register') throw Rejected(404, 'Unbekannte Adresse.');

    final email = _text(body, 'email', 254).toLowerCase();
    final password = body['password'];
    if (!RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(email)) {
      throw Rejected(400, 'Bitte eine E-Mail-Adresse angeben.');
    }
    if (password is! String || password.length < 10 || password.length > 128) {
      throw Rejected(400, 'Passwort: 10 bis 128 Zeichen.');
    }
    final address = request.connectionInfo?.remoteAddress.address ?? '';

    String user;
    if (action == 'register') {
      if (!_registrations.allow(address)) throw Rejected(429, 'Zu viele Registrierungen.');
      final hash = await Isolate.run(() => hashPassword(password));
      final id = await accounts.register(email, hash);
      if (id == null) throw Rejected(409, 'Diese Adresse ist schon registriert.');
      user = id;
    } else {
      // Erst die Adresse: Wer schon gesperrt ist, darf fremde Konten nicht weiter blockieren.
      if (!_loginsByAddress.allow(address) || !_loginsByEmail.allow(email)) {
        throw Rejected(429, 'Zu viele Versuche, bitte kurz warten.');
      }
      final found = await accounts.credentials(email);
      final stored = found?.$2 ?? await _dummyHash;
      final ok = await Isolate.run(() => verifyPassword(password, stored));
      if (found == null || !ok) throw Rejected(401, 'E-Mail oder Passwort falsch.');
      user = found.$1;
    }
    final token = newToken();
    await accounts.startSession(user, tokenHash(token));
    await _send(request, action == 'register' ? 201 : 200, {'token': token});
  }

  Future<void> _add(HttpRequest request, Map<String, dynamic> body, String? user) async {
    final id = body['id'];
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,60}$').hasMatch(id)) {
      throw Rejected(400, 'id fehlt oder ist ungültig.');
    }
    final name = _text(body, 'name', 60);
    if (name.isEmpty) throw Rejected(400, 'name fehlt.');
    final category = body['category'];
    if (!categories.contains(category)) throw Rejected(400, 'Unbekannte Kategorie.');
    final hours = _text(body, 'hours', 100);
    final (machine, created) = await store.add({
      'id': id,
      'name': name,
      'category': category,
      'lat': _coordinate(body, 'lat', 90),
      'lon': _coordinate(body, 'lon', 180),
      'source': 'user',
      'description': _text(body, 'description', 300),
      'hours': hours.isEmpty ? null : hours,
      'verified': false,
    }, user);
    await _send(request, created ? 201 : 200, machine);
  }

  Future<void> _report(
      HttpRequest request, String id, Map<String, dynamic> body, String? user) async {
    final text = _text(body, 'text', 300);
    if (text.isEmpty) throw Rejected(400, 'text fehlt.');
    if (!await store.report(id, text, user)) throw Rejected(404, 'Automat unbekannt.');
    await _send(request, 201, {'ok': true});
  }

  String _text(Map<String, dynamic> body, String key, int max) {
    final value = body[key] ?? '';
    if (value is! String || value.length > max) throw Rejected(400, '$key ist ungültig.');
    return value.trim();
  }

  double _coordinate(Map<String, dynamic> body, String key, num limit) {
    final value = body[key];
    if (value is! num || !value.isFinite || value.abs() > limit) {
      throw Rejected(400, '$key ist ungültig.');
    }
    return value.toDouble();
  }

  Future<Map<String, dynamic>> _body(HttpRequest request) async {
    // Nur JSON, damit fremde Webseiten nichts per Formular einschleusen können.
    if (request.headers.contentType?.mimeType != 'application/json') {
      throw Rejected(415, 'Bitte JSON senden.');
    }
    final bytes = <int>[];
    var size = 0;
    // Zu Großes zu Ende lesen, aber nicht behalten, damit die Antwort ankommt.
    await for (final chunk in request) {
      size += chunk.length;
      if (size <= _maxBody) bytes.addAll(chunk);
    }
    if (size > _maxBody) throw Rejected(413, 'Anfrage zu groß.');
    try {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw Rejected(400, 'Kein gültiges JSON.');
    }
  }

  Future<void> _send(HttpRequest request, int status, Object body) async {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(body));
    await request.response.close();
  }
}
