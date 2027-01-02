/// Server für Vendifind. Läuft auf PC und in der App.
///
/// Mit [SqliteStore] ohne Anmeldung (nur im eigenen Netz betreiben), mit einer
/// [AccountStore]-Ablage (SQLite oder PostgreSQL) mit Konten. Verschlüsselt selbst nicht.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'admin.dart';
import 'config.dart';
import 'dev.dart';
import 'monitor.dart';
import 'photo.dart';
import 'security.dart';
import 'shop.dart';
import 'store.dart';

export 'admin.dart' show AdminStore;
export 'config.dart';
export 'dev.dart';
export 'monitor.dart';
export 'network.dart';
export 'photo.dart';
export 'shop.dart';
export 'store.dart';

const serverVersion = '0.7.0';

/// Muss zu den Kategorien der App passen (wird dort getestet).
const categories = {
  'snack', 'drinks', 'food', 'kiosk', 'shop', 'tobacco', 'vape', 'atm', 'universal',
};

const _maxBody = 16 * 1024;
const _maxPhoto = 2 * 1024 * 1024;
final _machineId = RegExp(r'^[A-Za-z0-9_-]{1,60}$');

// Außerhalb der Klasse, damit nichts Unnötiges ins Isolate wandert.
Future<String> _newDummyHash() => Isolate.run(() => hashPassword(newToken()));
Future<String> _hash(String password) => Isolate.run(() => hashPassword(password));
Future<bool> _verify(String password, String stored) =>
    Isolate.run(() => verifyPassword(password, stored));

/// So viele Passwörter werden höchstens gleichzeitig berechnet.
const _maxHashing = 3;

/// Adresse für die Grenzen je Anfragendem. X-Forwarded-For zählt nur, wenn die Anfrage vom
/// selben Rechner kommt (Reverse-Proxy), und davon nur der letzte, vom Proxy ergänzte Wert.
String clientAddress(InternetAddress? remote, String? forwarded) {
  if (remote == null) return '';
  final last = forwarded?.split(',').last.trim() ?? '';
  return remote.isLoopback && last.isNotEmpty ? last : remote.address;
}

class VendifindServer {
  VendifindServer(File dataFile) : store = SqliteStore(dataFile);
  VendifindServer.withStore(this.store);

  final Store store;
  HttpServer? _http;

  /// Kaufen am Automaten; null = abgeschaltet.
  Shop? shop;

  /// Testautomat ohne Dev-Recht, für den Server, den die App auf dem Handy selbst startet.
  bool openShop = false;

  final monitor = Monitor();

  /// Änderungen wirken sofort, nur der Port erst beim nächsten Start.
  ServerConfig config = ServerConfig();

  String? _adminKey;

  /// Schaltet die Verwaltung im Browser ein und liefert den Link. Er gilt bis zum Beenden.
  String enableAdmin() => 'http://127.0.0.1:$port/admin#${_adminKey ??= newToken()}';

  final _loginsByEmail = RateLimit(5, const Duration(minutes: 1));
  final _loginsByAddress = RateLimit(30, const Duration(minutes: 10));
  final _registrations = RateLimit(10, const Duration(hours: 1));
  final _writes = RateLimit(120, const Duration(hours: 1));
  final _actions = RateLimit(600, const Duration(hours: 1));
  // Gleiche Rechenzeit, auch wenn es die Adresse nicht gibt.
  late final Future<String> _dummyHash = _newDummyHash();
  int _hashing = 0;

  Future<T> _limited<T>(Future<T> Function() work) async {
    if (_hashing >= _maxHashing) {
      throw Rejected(503, 'Der Server ist gerade ausgelastet, bitte erneut versuchen.');
    }
    _hashing++;
    try {
      return await work();
    } finally {
      _hashing--;
    }
  }

  int get port => _http!.port;

  Future<void> start({Object? address, int port = 8080}) async {
    final http = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port);
    if (store is AccountStore) await _dummyHash; // vorab, damit später nichts hängt
    http.listen(_handle);
    _http = http;
    monitor
      ..started = DateTime.now()
      ..log('info', 'server', 'Gestartet auf Port ${http.port}');
  }

  Future<void> stop() async {
    await _http?.close(force: true);
    _http = null;
    monitor.log('info', 'server', 'Beendet');
    await store.close();
  }

  Future<void> _handle(HttpRequest request) async {
    final clock = Stopwatch()..start();
    // Vorab, nach dem Antworten ist die Verbindung nicht mehr abfragbar.
    final client = _address(request);
    final length = request.contentLength;
    await _route(request);
    // Ohne Abfrage-Teil: Darin steht der gesuchte Kartenausschnitt.
    monitor.request(RequestEntry(
        DateTime.now(),
        request.method,
        request.uri.path,
        request.response.statusCode,
        clock.elapsedMilliseconds,
        length < 0 ? 0 : length,
        request.response.contentLength < 0 ? 0 : request.response.contentLength,
        client));
  }

  Future<void> _route(HttpRequest request) async {
    try {
      final path = request.uri.pathSegments;
      final method = request.method;
      if (method == 'GET' && path.length == 1 && path[0] == 'health') {
        await _send(request, 200,
            {
          'app': 'vendifind',
          'version': serverVersion,
          'accounts': store is AccountStore,
          'details': store is DetailStore,
          'shop': shop != null,
        });
      } else if (method == 'GET' && path.length == 1 && path[0] == 'config') {
        await _send(request, 200, config.publicJson());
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
      } else if (method == 'POST' && path.join('/') == 'dev/login') {
        await _devLogin(request);
      } else if (method == 'GET' && path.join('/') == 'dev/me') {
        await _devMe(request);
      } else if (method == 'GET' && path.join('/') == 'verified' && store is AdminStore) {
        await _send(request, 200, {
          'ids': store is ClaimStore ? await (store as ClaimStore).verifiedMachines() : const []
        });
      } else if (shop != null && path.isNotEmpty && path[0] == 'shop') {
        await _requireTester(request);
        await _shop(request, shop!, method, path);
      } else if (path.isNotEmpty && path[0] == 'admin' && _isLocalAdmin(request)) {
        await _admin(request, method, path);
      } else if (!await _details(request, method, path)) {
        await _send(request, 404, {'error': 'Unbekannte Adresse.'});
      }
    } on Rejected catch (e) {
      await _send(request, e.status, {'error': e.message});
    } catch (e) {
      stderr.writeln('Fehler: $e');
      // Nur die Art des Fehlers: Die Meldung selbst kann Eingaben enthalten.
      monitor.log('fehler', 'server', '${request.method} ${request.uri.path}: ${e.runtimeType}');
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

  /// Wer fragt? Mit Konten das Konto, sonst die Geräte-Kennung aus der App.
  Future<String?> _voter(HttpRequest request) async {
    final accounts = store;
    if (accounts is AccountStore) {
      final token = _token(request);
      return token == null ? null : await accounts.sessionUser(tokenHash(token));
    }
    final device = request.headers.value('x-device') ?? '';
    return _machineId.hasMatch(device) ? 'geraet-$device' : null;
  }

  Future<String> _requireVoter(HttpRequest request) async {
    final voter = await _voter(request);
    if (voter == null) throw Rejected(401, 'Bitte anmelden.');
    if (!_actions.allow(voter)) throw Rejected(429, 'Zu viele Aktionen, bitte später.');
    return voter;
  }

  /// Preise, Stimmen, Bestätigungen, Favoriten, Fotos. false = Adresse gehört nicht hierher.
  Future<bool> _details(HttpRequest request, String method, List<String> path) async {
    final details = store;
    if (details is! DetailStore || path.isEmpty) return false;
    final d = details as DetailStore;
    final get = method == 'GET', post = method == 'POST';

    if (path.length == 3 && path[0] == 'machines') {
      final machine = path[1];
      if (!_machineId.hasMatch(machine)) throw Rejected(400, 'id ist ungültig.');
      if (get && path[2] == 'details') {
        await _send(request, 200, await d.details(machine, await _voter(request)));
      } else if (post && path[2] == 'products') {
        final voter = await _requireVoter(request);
        final body = await _body(request);
        final name = _text(body, 'name', 40);
        final price = body['price'];
        if (name.isEmpty || price is! num || !price.isFinite || price <= 0 || price > 1000) {
          throw Rejected(400, 'Produkt oder Preis ist ungültig.');
        }
        await d.addProduct(machine, name, (price * 100).round(), voter);
        await _send(request, 201, {'ok': true});
      } else if (post && path[2] == 'confirm') {
        final voter = await _requireVoter(request);
        await _body(request);
        await d.confirm(machine, voter);
        await _send(request, 200, {'ok': true});
      } else if (post && path[2] == 'status') {
        final voter = await _requireVoter(request);
        final kind = (await _body(request))['kind'];
        if (kind != '' && kind != 'empty' && kind != 'broken') {
          throw Rejected(400, 'kind ist ungültig.');
        }
        await d.setStatus(machine, voter, kind as String);
        await _send(request, 200, {'ok': true});
      } else if (post && path[2] == 'claim' && store is ClaimStore) {
        final voter = await _requireVoter(request);
        final body = await _body(request);
        final name = _text(body, 'name', 60);
        final note = _text(body, 'note', 200);
        if (note.isEmpty) throw Rejected(400, 'Bitte kurz begründen.');
        await (store as ClaimStore).requestClaim(machine, voter, name, note);
        await _send(request, 201, {'ok': true});
      } else if (post && path[2] == 'photos') {
        final voter = await _requireVoter(request);
        if (request.headers.contentType?.mimeType != 'image/jpeg') {
          throw Rejected(415, 'Nur JPEG-Fotos.');
        }
        final clean = cleanJpeg(await _bytes(request, _maxPhoto));
        if (clean == null) throw Rejected(400, 'Das ist kein gültiges JPEG.');
        await _send(request, 201, {'id': await d.addPhoto(machine, voter, clean)});
      } else {
        return false;
      }
      return true;
    }

    if (path.length == 1 && path[0] == 'favorites') {
      if (get) {
        final voter = await _requireVoter(request);
        await _send(request, 200, {'favorites': await d.favorites(voter)});
      } else if (post) {
        final voter = await _requireVoter(request);
        final body = await _body(request);
        final id = body['id'];
        if (id is! String || !_machineId.hasMatch(id)) throw Rejected(400, 'id ist ungültig.');
        await d.setFavorite(voter, id, body['on'] == true);
        await _send(request, 200, {'ok': true});
      } else {
        return false;
      }
      return true;
    }

    final number = path.length >= 2 ? int.tryParse(path[1]) : null;
    if (number == null) return false;
    if (method == 'DELETE' && path.length == 2 && path[0] == 'products') {
      final voter = await _requireVoter(request);
      if (!await d.deleteProduct(number, voter)) throw Rejected(404, 'Preis nicht entfernbar.');
    } else if (post && path.length == 3 && path[0] == 'products' && path[2] == 'vote') {
      final voter = await _requireVoter(request);
      final value = (await _body(request))['value'];
      if (value != 1 && value != 0 && value != -1) throw Rejected(400, 'value ist ungültig.');
      if (!await d.vote(number, voter, value as int)) throw Rejected(404, 'Produkt unbekannt.');
    } else if (post && path.length == 3 && path[0] == 'photos' && path[2] == 'vote') {
      final voter = await _requireVoter(request);
      final value = (await _body(request))['value'];
      if (value != 1 && value != 0 && value != -1) throw Rejected(400, 'value ist ungültig.');
      if (!await d.votePhoto(number, voter, value as int)) throw Rejected(404, 'Foto unbekannt.');
    } else if (get && path.length == 2 && path[0] == 'photos') {
      final data = await d.photo(number);
      if (data == null) throw Rejected(404, 'Foto unbekannt.');
      request.response
        ..headers.contentType = ContentType('image', 'jpeg')
        ..headers.set('x-content-type-options', 'nosniff')
        ..contentLength = data.length
        ..add(data);
      await request.response.close();
      return true;
    } else if (post && path.length == 3 && path[0] == 'photos' && path[2] == 'reports') {
      final voter = await _requireVoter(request);
      await _body(request);
      if (!await d.reportPhoto(number, voter)) throw Rejected(404, 'Foto unbekannt.');
    } else if (method == 'DELETE' && path.length == 2 && path[0] == 'photos') {
      final voter = await _requireVoter(request);
      if (!await d.deletePhoto(number, voter)) throw Rejected(404, 'Kein eigenes Foto.');
    } else {
      return false;
    }
    await _send(request, 200, {'ok': true});
    return true;
  }

  Future<void> _shop(HttpRequest request, Shop shop, String method, List<String> path) async {
    final get = method == 'GET', post = method == 'POST';
    if (get && path.length == 2 && path[1] == 'me') {
      final voter = await _requireVoter(request);
      return _send(request, 200,
          {'points': shop.points(voter), 'orders': await shop.orders(voter)});
    }
    if (get && path.length == 3 && path[2] == 'offers') {
      return _send(request, 200, {'offers': await shop.offers(path[1])});
    }
    if (post && path.length == 3 && path[2] == 'orders') {
      final voter = await _requireVoter(request);
      final body = await _body(request);
      final order = await shop.reserve(voter, path[1], _text(body, 'offer', 40),
          redeem: body['redeem'] == true);
      return _send(request, 201, order.toJson());
    }
    final id = path.length == 4 && path[1] == 'orders' ? int.tryParse(path[2]) : null;
    if (post && id != null) {
      final voter = await _requireVoter(request);
      final body = await _body(request);
      final order = switch (path[3]) {
        'pay' => await shop.pay(voter, id),
        'collect' => await shop.collect(voter, id, _text(body, 'code', 10)),
        'cancel' => await shop.cancel(voter, id),
        _ => throw Rejected(404, 'Unbekannte Adresse.'),
      };
      return _send(request, 200, order.toJson());
    }
    await _send(request, 404, {'error': 'Unbekannte Adresse.'});
  }

  /// Nur eingeschaltet und direkt vom selben Rechner. Über einen Reverse-Proxy kommt die
  /// Anfrage zwar auch von dort, trägt aber X-Forwarded-For oder den fremden Host-Namen.
  bool _isLocalAdmin(HttpRequest request) =>
      _adminKey != null &&
      store is AdminStore &&
      (request.connectionInfo?.remoteAddress.isLoopback ?? false) &&
      request.headers.value('x-forwarded-for') == null &&
      request.headers.value('forwarded') == null &&
      // Gegen fremde Webseiten, die ihren Namen auf 127.0.0.1 zeigen lassen.
      const {'127.0.0.1', 'localhost', '::1'}.contains(request.headers.host);

  Future<void> _admin(HttpRequest request, String method, List<String> path) async {
    final get = method == 'GET', post = method == 'POST';
    final response = request.response;
    response.headers
      ..set('cache-control', 'no-store')
      ..set('x-content-type-options', 'nosniff')
      ..set('referrer-policy', 'no-referrer');
    if (get && path.length == 1) {
      final nonce = newToken();
      response.headers
        ..contentType = ContentType.html
        ..set(
            'content-security-policy',
            "default-src 'none'; script-src 'nonce-$nonce'; style-src 'nonce-$nonce'; "
                "connect-src 'self'; img-src blob:; base-uri 'none'; form-action 'none'; "
                "frame-ancestors 'none'");
      response.write(adminPage(nonce));
      await response.close();
      return;
    }
    final token = _token(request);
    if (token == null || tokenHash(token) != tokenHash(_adminKey!)) {
      throw Rejected(401, 'Kein Zugang.');
    }
    final admin = store as AdminStore;
    if (get && path.length == 2 && path[1] == 'data') {
      return _send(request, 200, await admin.adminData());
    }
    if (get && path.length == 3 && path[1] == 'photo' && store is DetailStore) {
      final data = await (store as DetailStore).photo(int.tryParse(path[2]) ?? -1);
      if (data == null) throw Rejected(404, 'Foto unbekannt.');
      response
        ..headers.contentType = ContentType('image', 'jpeg')
        ..add(data);
      await response.close();
      return;
    }
    if (post && path.length == 2 && path[1] == 'action') {
      final body = await _body(request);
      final id = body['id'];
      if (id is! int || !await admin.adminAction(_text(body, 'action', 20), id)) {
        throw Rejected(404, 'Eintrag unbekannt.');
      }
      return _send(request, 200, {'ok': true});
    }
    throw Rejected(404, 'Unbekannte Adresse.');
  }

  Future<void> _requireTester(HttpRequest request) async {
    final dev = store;
    if (openShop || dev is! DevStore) return;
    final token = request.headers.value('x-dev');
    final access = token == null ? null : await (dev as DevStore).devAccess(tokenHash(token));
    if (access == null || !access.rights.contains('test')) {
      throw Rejected(403, 'Dafür fehlt die Freigabe für den Testautomaten.');
    }
  }

  DevStore get _devStore {
    final dev = store;
    if (dev is DevStore) return dev as DevStore;
    throw Rejected(404, 'Dieser Server vergibt keine Dev-Rechte.');
  }

  Future<void> _devLogin(HttpRequest request) async {
    final dev = _devStore;
    final body = await _body(request);
    final user = await _checkLogin(request, store as AccountStore, body);
    final device = _text(body, 'device', 60);
    if (!_machineId.hasMatch(device)) throw Rejected(400, 'Geräte-Kennung ist ungültig.');
    final name = _text(body, 'deviceName', 40);
    final token = newToken();
    final access = await dev.devLogin(user, device, name.isEmpty ? 'Unbenannt' : name, tokenHash(token));
    if (access.rights.isEmpty) {
      monitor.log('warnung', 'dev', 'Gerät wartet auf Freigabe: $name');
      throw Rejected(403, 'Anfrage gespeichert. Bitte in der Server-App freigeben.');
    }
    monitor.log('info', 'dev', 'Dev-Anmeldung: $name');
    await _send(request, 200,
        {'token': token, 'rights': access.rights.toList(), 'expires': access.expires});
  }

  Future<void> _devMe(HttpRequest request) async {
    final token = _token(request);
    final access = token == null ? null : await _devStore.devAccess(tokenHash(token));
    if (access == null) throw Rejected(401, 'Dev-Anmeldung ist nicht mehr gültig.');
    await _send(
        request, 200, {'rights': access.rights.toList(), 'expires': access.expires});
  }

  /// Prüft E-Mail und Passwort mit den Grenzen gegen Raten und liefert das Konto.
  Future<String> _checkLogin(
      HttpRequest request, AccountStore accounts, Map<String, dynamic> body) async {
    final email = _text(body, 'email', 254).toLowerCase();
    final password = body['password'];
    if (password is! String || password.length > 128) throw Rejected(400, 'Passwort fehlt.');
    // Erst die Adresse: Wer schon gesperrt ist, darf fremde Konten nicht weiter blockieren.
    if (!_loginsByAddress.allow(_address(request)) || !_loginsByEmail.allow(email)) {
      monitor.log('warnung', 'anmeldung', 'Zu viele Versuche von ${_address(request)}');
      throw Rejected(429, 'Zu viele Versuche, bitte kurz warten.');
    }
    final found = await accounts.credentials(email);
    final stored = found?.$2 ?? await _dummyHash;
    final ok = await _limited(() => _verify(password, stored));
    if (found == null || !ok) {
      monitor.log('warnung', 'anmeldung', 'Fehlversuch von ${_address(request)}');
      throw Rejected(401, 'E-Mail oder Passwort falsch.');
    }
    if (accounts is DevStore && await (accounts as DevStore).isBlocked(found.$1)) {
      throw Rejected(403, 'Dieses Konto ist gesperrt.');
    }
    return found.$1;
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
    if (action == 'password' || action == 'delete') {
      return _account(request, accounts, action, body);
    }
    if (action != 'login' && action != 'register') throw Rejected(404, 'Unbekannte Adresse.');

    final email = _text(body, 'email', 254).toLowerCase();
    final password = body['password'];
    if (!RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(email)) {
      throw Rejected(400, 'Bitte eine E-Mail-Adresse angeben.');
    }
    if (password is! String || !_validPassword(password)) {
      throw Rejected(400, 'Passwort: 10 bis 128 Zeichen.');
    }
    final address = _address(request);

    String user;
    if (action == 'register') {
      if (!_registrations.allow(address)) throw Rejected(429, 'Zu viele Registrierungen.');
      final hash = await _limited(() => _hash(password));
      final id = await accounts.register(email, hash);
      if (id == null) throw Rejected(409, 'Diese Adresse ist schon registriert.');
      user = id;
    } else {
      user = await _checkLogin(request, accounts, body);
    }
    final token = newToken();
    await accounts.startSession(user, tokenHash(token));
    await _send(request, action == 'register' ? 201 : 200, {'token': token});
  }

  bool _validPassword(String password) => password.length >= 10 && password.length <= 128;

  String _address(HttpRequest request) => clientAddress(
      request.connectionInfo?.remoteAddress, request.headers.value('x-forwarded-for'));

  /// Passwort ändern und Konto löschen: nur angemeldet und mit dem aktuellen Passwort.
  Future<void> _account(HttpRequest request, AccountStore accounts, String action,
      Map<String, dynamic> body) async {
    final token = _token(request);
    final user = token == null ? null : await accounts.sessionUser(tokenHash(token));
    if (user == null) throw Rejected(401, 'Bitte anmelden.');
    if (!_loginsByAddress.allow(_address(request)) || !_loginsByEmail.allow('konto-$user')) {
      throw Rejected(429, 'Zu viele Versuche, bitte kurz warten.');
    }
    final password = body['password'];
    final next = body['newPassword'];
    if (password is! String || password.length > 128) {
      throw Rejected(400, 'Bitte das aktuelle Passwort angeben.');
    }
    if (action == 'password' && (next is! String || !_validPassword(next))) {
      throw Rejected(400, 'Neues Passwort: 10 bis 128 Zeichen.');
    }
    final stored = await accounts.passwordHash(user);
    if (stored == null || !await _limited(() => _verify(password, stored))) {
      // Nicht 401: Die Anmeldung selbst bleibt gültig.
      throw Rejected(403, 'Das aktuelle Passwort ist falsch.');
    }
    if (action == 'delete') {
      await accounts.deleteAccount(user);
      return _send(request, 200, {'ok': true});
    }
    final hash = await _limited(() => _hash(next as String));
    await accounts.setPassword(user, hash);
    final fresh = newToken();
    await accounts.startSession(user, tokenHash(fresh));
    await _send(request, 200, {'token': fresh});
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
    final bytes = await _bytes(request, _maxBody);
    try {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw Rejected(400, 'Kein gültiges JSON.');
    }
  }

  Future<Uint8List> _bytes(HttpRequest request, int max) async {
    final bytes = BytesBuilder();
    var size = 0;
    // Zu Großes zu Ende lesen, aber nicht behalten, damit die Antwort ankommt.
    await for (final chunk in request) {
      size += chunk.length;
      if (size <= max) bytes.add(chunk);
    }
    if (size > max) throw Rejected(413, 'Anfrage zu groß.');
    return bytes.takeBytes();
  }

  Future<void> _send(HttpRequest request, int status, Object body) async {
    final data = utf8.encode(jsonEncode(body));
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..contentLength = data.length
      ..add(data);
    await request.response.close();
  }
}
