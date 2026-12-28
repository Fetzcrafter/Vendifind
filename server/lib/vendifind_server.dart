/// Test-Server für Vendifind. Nur dart:io, läuft deshalb auf PC und in der App.
///
/// Es gibt noch keine Anmeldung: nur im eigenen Netz betreiben.
library;

import 'dart:convert';
import 'dart:io';

const serverVersion = '0.1.0';

/// Muss zu den Kategorien der App passen (wird dort getestet).
const categories = {
  'snack', 'drinks', 'food', 'kiosk', 'shop', 'tobacco', 'vape', 'atm', 'universal',
};

const _maxBody = 16 * 1024;
const _maxMachines = 10000;
const _maxReports = 10000;

class VendifindServer {
  VendifindServer(this.dataFile);

  final File dataFile;
  HttpServer? _http;
  final Map<String, Map<String, dynamic>> _machines = {};
  final List<Map<String, dynamic>> _reports = [];

  int get port => _http!.port;
  int get machineCount => _machines.length;

  Future<void> start({Object? address, int port = 8080}) async {
    _load();
    final http = await HttpServer.bind(address ?? InternetAddress.anyIPv4, port);
    http.listen(_handle);
    _http = http;
  }

  Future<void> stop() async {
    await _http?.close(force: true);
    _http = null;
  }

  void _load() {
    if (!dataFile.existsSync()) return;
    // Eine kaputte Datei nicht überschreiben, sondern beim Start scheitern.
    final data = jsonDecode(dataFile.readAsStringSync()) as Map<String, dynamic>;
    _machines.clear();
    for (final m in data['machines'] as List) {
      _machines[(m as Map<String, dynamic>)['id'] as String] = m;
    }
    _reports
      ..clear()
      ..addAll((data['reports'] as List).cast<Map<String, dynamic>>());
  }

  void _save() {
    dataFile.parent.createSync(recursive: true);
    final tmp = File('${dataFile.path}.tmp');
    tmp.writeAsStringSync(
        jsonEncode({'machines': _machines.values.toList(), 'reports': _reports}),
        flush: true);
    tmp.renameSync(dataFile.path);
  }

  Future<void> _handle(HttpRequest request) async {
    try {
      final path = request.uri.pathSegments;
      final method = request.method;
      if (method == 'GET' && path.length == 1 && path[0] == 'health') {
        await _send(request, 200, {'app': 'vendifind', 'version': serverVersion});
      } else if (method == 'GET' && path.length == 1 && path[0] == 'machines') {
        await _send(request, 200, {'machines': _list(request.uri.queryParameters)});
      } else if (method == 'POST' && path.length == 1 && path[0] == 'machines') {
        await _add(request, await _body(request));
      } else if (method == 'POST' &&
          path.length == 3 &&
          path[0] == 'machines' &&
          path[2] == 'reports') {
        await _report(request, path[1], await _body(request));
      } else {
        await _send(request, 404, {'error': 'Unbekannte Adresse.'});
      }
    } on _Rejected catch (e) {
      await _send(request, e.status, {'error': e.message});
    } catch (e) {
      stderr.writeln('Fehler: $e');
      await _send(request, 500, {'error': 'Fehler im Server.'});
    }
  }

  List<Map<String, dynamic>> _list(Map<String, String> query) {
    final box = [for (final k in ['south', 'west', 'north', 'east']) query[k]];
    if (box.every((v) => v == null)) return _machines.values.toList();
    final n = [for (final v in box) double.tryParse(v ?? '')];
    if (n.contains(null)) throw _Rejected(400, 'Ausschnitt unvollständig.');
    return _machines.values.where((m) {
      final lat = m['lat'] as num, lon = m['lon'] as num;
      return lat >= n[0]! && lon >= n[1]! && lat <= n[2]! && lon <= n[3]!;
    }).toList();
  }

  /// Gleiche id zweimal senden legt nichts doppelt an.
  Future<void> _add(HttpRequest request, Map<String, dynamic> body) async {
    final id = body['id'];
    if (id is! String || !RegExp(r'^[A-Za-z0-9_-]{1,60}$').hasMatch(id)) {
      throw _Rejected(400, 'id fehlt oder ist ungültig.');
    }
    final existing = _machines[id];
    if (existing != null) return _send(request, 200, existing);
    if (_machines.length >= _maxMachines) throw _Rejected(507, 'Server ist voll.');

    final name = _text(body, 'name', 60);
    if (name.isEmpty) throw _Rejected(400, 'name fehlt.');
    final category = body['category'];
    if (!categories.contains(category)) throw _Rejected(400, 'Unbekannte Kategorie.');
    final hours = _text(body, 'hours', 100);
    final machine = <String, dynamic>{
      'id': id,
      'name': name,
      'category': category,
      'lat': _coordinate(body, 'lat', 90),
      'lon': _coordinate(body, 'lon', 180),
      'source': 'user',
      'description': _text(body, 'description', 300),
      'hours': hours.isEmpty ? null : hours,
      'verified': false,
    };
    _machines[id] = machine;
    _save();
    await _send(request, 201, machine);
  }

  Future<void> _report(HttpRequest request, String id, Map<String, dynamic> body) async {
    if (!_machines.containsKey(id)) throw _Rejected(404, 'Automat unbekannt.');
    final text = _text(body, 'text', 300);
    if (text.isEmpty) throw _Rejected(400, 'text fehlt.');
    if (_reports.length >= _maxReports) throw _Rejected(507, 'Server ist voll.');
    _reports.add({'machine': id, 'text': text, 'at': DateTime.now().toUtc().toIso8601String()});
    _save();
    await _send(request, 201, {'ok': true});
  }

  String _text(Map<String, dynamic> body, String key, int max) {
    final value = body[key] ?? '';
    if (value is! String || value.length > max) throw _Rejected(400, '$key ist ungültig.');
    return value.trim();
  }

  double _coordinate(Map<String, dynamic> body, String key, num limit) {
    final value = body[key];
    if (value is! num || !value.isFinite || value.abs() > limit) {
      throw _Rejected(400, '$key ist ungültig.');
    }
    return value.toDouble();
  }

  Future<Map<String, dynamic>> _body(HttpRequest request) async {
    // Nur JSON, damit fremde Webseiten nichts per Formular einschleusen können.
    if (request.headers.contentType?.mimeType != 'application/json') {
      throw _Rejected(415, 'Bitte JSON senden.');
    }
    final bytes = <int>[];
    var size = 0;
    // Zu Großes zu Ende lesen, aber nicht behalten, damit die Antwort ankommt.
    await for (final chunk in request) {
      size += chunk.length;
      if (size <= _maxBody) bytes.addAll(chunk);
    }
    if (size > _maxBody) throw _Rejected(413, 'Anfrage zu groß.');
    try {
      return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    } catch (_) {
      throw _Rejected(400, 'Kein gültiges JSON.');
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

class _Rejected implements Exception {
  _Rejected(this.status, this.message);

  final int status;
  final String message;
}
