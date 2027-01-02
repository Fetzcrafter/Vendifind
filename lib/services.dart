import 'dart:convert';
import 'dart:math';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'package:vendifind_server/config.dart';

import 'models.dart';

// Nur für die Testversion: öffentliche OpenStreetMap-Dienste, sparsam genutzt.
// Vor einer Veröffentlichung braucht es einen eigenen Anbieter.
const _userAgent = 'Vendifind-Test/0.1 (de.fetzcrafter.vendifind)';

/// Höchstzahl an Treffern je Anfrage. Wird sie erreicht, ist der Bereich unvollständig.
const osmLimit = 2000;

/// Kantenlänge einer Kachel im Zwischenspeicher, in Grad.
const osmCell = 0.05;

/// Alle Kacheln, die den Ausschnitt berühren, als "y:x".
List<String> osmCells(double south, double west, double north, double east) => [
      for (var y = (south / osmCell).floor(); y <= (north / osmCell).floor(); y++)
        for (var x = (west / osmCell).floor(); x <= (east / osmCell).floor(); x++) '$y:$x',
    ];

String osmCellOf(LatLng p) =>
    '${(p.latitude / osmCell).floor()}:${(p.longitude / osmCell).floor()}';

/// Kleinstes Rechteck (Süd, West, Nord, Ost) um die angegebenen Kacheln.
(double, double, double, double) osmBounds(List<String> cells) {
  final ys = [for (final c in cells) int.parse(c.split(':')[0])];
  final xs = [for (final c in cells) int.parse(c.split(':')[1])];
  return (
    ys.reduce(min) * osmCell,
    xs.reduce(min) * osmCell,
    (ys.reduce(max) + 1) * osmCell,
    (xs.reduce(max) + 1) * osmCell,
  );
}

/// Fremde Dienste für Karte, Suche und Automaten. Ein verbundener Server kann andere
/// vorgeben, damit dafür keine neue App nötig ist.
class MapServices {
  MapServices([Map<String, dynamic> data = const {}])
      : tileUrl = _service(data, 'tileUrl', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png'),
        searchUrl =
            _service(data, 'searchUrl', 'https://nominatim.openstreetmap.org/search'),
        overpassUrl =
            _service(data, 'overpassUrl', 'https://overpass-api.de/api/interpreter'),
        attribution = data['attribution'] is String ? data['attribution'] as String : '';

  final String tileUrl, searchUrl, overpassUrl, attribution;

  /// Auch hier geprüft: Dem Server wird nicht blind geglaubt.
  static String _service(Map<String, dynamic> data, String key, String fallback) {
    final value = data[key];
    return value is String && checkService(key, value) == null ? value : fallback;
  }

  String get credit => [
        'OpenStreetMap-Mitwirkende',
        if (attribution.isNotEmpty && attribution.length <= 100) attribution
      ].join(' · ');
}

/// Leer, wenn der Server nichts vorgibt oder das noch nicht kennt.
Future<Map<String, dynamic>> loadServerConfig(String server) async {
  try {
    return await DetailApi(server)._send('GET', 'config');
  } on ServerError catch (e) {
    if (e.status == 404) return {};
    rethrow;
  }
}

Future<List<Machine>> loadOsmMachines(double south, double west, double north, double east,
    {MapServices? services}) async {
  final box = '($south,$west,$north,$east)';
  final query = '[out:json][timeout:25];'
      '(node["amenity"="vending_machine"]$box;node["amenity"="atm"]$box;'
      'nwr["shop"="vending_machine"]$box;nwr["shop"]["opening_hours"="24/7"]$box;);'
      'out center $osmLimit;';
  final res = await http.post(
    Uri.parse((services ?? MapServices()).overpassUrl),
    headers: {'User-Agent': _userAgent},
    body: {'data': query},
  ).timeout(const Duration(seconds: 30));
  if (res.statusCode != 200) {
    throw Exception('OpenStreetMap antwortet mit Fehler ${res.statusCode}');
  }
  final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
  return parseOsm(data);
}

List<Machine> parseOsm(Map<String, dynamic> data) {
  final result = <Machine>[];
  for (final e in (data['elements'] as List? ?? [])) {
    final el = e as Map<String, dynamic>;
    final tags = (el['tags'] as Map<String, dynamic>?) ?? {};
    final category = categoryFromOsm(tags);
    // Flächen (Gebäude) haben ihre Koordinate unter "center".
    final at = (el['center'] as Map<String, dynamic>?) ?? el;
    if (category == null || at['lat'] == null || at['lon'] == null) continue;
    final type = el['type'] as String? ?? 'node';
    final isShop = tags['shop'] != null;
    final operatorName = tags['operator'] ?? tags['brand'];
    result.add(Machine(
      id: type == 'node' ? 'osm-${el['id']}' : 'osm-$type-${el['id']}',
      name: (tags['name'] as String?) ??
          (isShop
              ? (operatorName as String? ?? category.label)
              : operatorName != null
                  ? '${category.label}-Automat ($operatorName)'
                  : '${category.label}-Automat'),
      category: category,
      position: LatLng((at['lat'] as num).toDouble(), (at['lon'] as num).toDouble()),
      source: Source.osm,
      openingHours: tags['opening_hours'] as String?,
      payments: [
        if (tags['payment:cash'] == 'yes' || tags['payment:coins'] == 'yes') 'Bargeld',
        if (tags['payment:cards'] == 'yes' || tags['payment:debit_cards'] == 'yes') 'Karte',
        if (const ['mobile_phone', 'app', 'apple_pay', 'google_pay']
            .any((k) => tags['payment:$k'] == 'yes'))
          'Handy',
      ],
    ));
  }
  return result;
}

Future<LatLng?> searchPlace(String text, {MapServices? services}) async {
  final base = Uri.parse((services ?? MapServices()).searchUrl);
  final uri = base.replace(queryParameters: {
    ...base.queryParameters,
    'q': text,
    'format': 'json',
    'limit': '1',
    'accept-language': 'de',
  });
  final res = await http
      .get(uri, headers: {'User-Agent': _userAgent}).timeout(const Duration(seconds: 15));
  if (res.statusCode != 200) {
    throw Exception('Adresssuche antwortet mit Fehler ${res.statusCode}');
  }
  final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
  if (list.isEmpty) return null;
  final first = list.first as Map<String, dynamic>;
  return LatLng(double.parse(first['lat'] as String), double.parse(first['lon'] as String));
}

/// Wirft eine verständliche Meldung, wenn kein Standort verfügbar ist.
Future<LatLng> currentPosition() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw Exception('Der Standortdienst ist ausgeschaltet.');
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw Exception('Keine Berechtigung für den Standort.');
  }
  final p = await Geolocator.getCurrentPosition(
    locationSettings:
        const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
  );
  return LatLng(p.latitude, p.longitude);
}

/// Macht aus "192.168.0.5:8080" eine vollständige Adresse.
String normalizeServerUrl(String input) {
  var url = input.trim();
  if (url.isEmpty) return '';
  if (!url.contains('://')) url = 'http://$url';
  return url.replaceAll(RegExp(r'/+$'), '');
}

/// Antwort des Servers mit Fehlerstatus.
class ServerError implements Exception {
  ServerError(this.status, this.message);

  final int status;
  final String message;

  @override
  String toString() => message;
}

/// Passwörter gehen nur über HTTPS oder im eigenen Netz raus.
bool isSafeForPassword(String server) {
  final uri = Uri.tryParse(server);
  if (uri == null) return false;
  if (uri.scheme == 'https') return true;
  return RegExp(r'^(localhost|127\.\d+\.\d+\.\d+|10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|'
          r'172\.(1[6-9]|2\d|3[01])\.\d+\.\d+)$')
      .hasMatch(uri.host);
}

Future<Map<String, dynamic>> _post(Uri uri, Object body, [String token = '']) async {
  final response = await http
      .post(uri,
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': _userAgent,
            if (token.isNotEmpty) 'Authorization': 'Bearer $token',
          },
          body: jsonEncode(body))
      .timeout(const Duration(seconds: 20));
  Map<String, dynamic> data = {};
  try {
    data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  } catch (_) {}
  if (response.statusCode >= 300) {
    throw ServerError(response.statusCode,
        data['error'] as String? ?? 'Server antwortet mit ${response.statusCode}.');
  }
  return data;
}

/// Was der Server kann.
class ServerInfo {
  const ServerInfo({this.accounts = false, this.details = false});

  final bool accounts;

  /// Preise, Stimmen, Favoriten und Fotos.
  final bool details;
}

Future<ServerInfo> serverInfo(String server) async {
  final response = await http
      .get(Uri.parse('$server/health'), headers: {'User-Agent': _userAgent})
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw ServerError(response.statusCode, 'Server antwortet mit ${response.statusCode}.');
  }
  final data = jsonDecode(response.body) as Map<String, dynamic>;
  return ServerInfo(accounts: data['accounts'] == true, details: data['details'] == true);
}

/// Meldet an oder registriert und liefert das Token.
Future<String> authenticate(String server, String email, String password,
    {required bool register}) async {
  final data = await _post(Uri.parse('$server/auth/${register ? 'register' : 'login'}'),
      {'email': email, 'password': password});
  return data['token'] as String;
}

Future<void> endServerSession(String server, String token) =>
    _post(Uri.parse('$server/auth/logout'), <String, dynamic>{}, token);

/// Liefert das neue Token; andere Geräte werden abgemeldet.
Future<String> changePassword(
    String server, String token, String password, String newPassword) async {
  final data = await _post(Uri.parse('$server/auth/password'),
      {'password': password, 'newPassword': newPassword}, token);
  return data['token'] as String;
}

Future<void> deleteServerAccount(String server, String token, String password) =>
    _post(Uri.parse('$server/auth/delete'), {'password': password}, token);

Future<void> uploadMachine(String server, Machine m, [String token = '']) =>
    _post(Uri.parse('$server/machines'), m.toJson(), token);

Future<void> uploadReport(String server, String machineId, String text, [String token = '']) =>
    _post(Uri.parse('$server/machines/${Uri.encodeComponent(machineId)}/reports'), {'text': text},
        token);

Future<List<Machine>> loadServerMachines(String server) async {
  final response = await http
      .get(Uri.parse('$server/machines'), headers: {'User-Agent': _userAgent})
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw Exception('Server antwortet mit ${response.statusCode}.');
  }
  final data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return [
    for (final m in data['machines'] as List) Machine.fromJson(m as Map<String, dynamic>),
  ];
}

/// Zugang zu Preisen, Stimmen, Favoriten und Fotos eines Servers.
/// Dev-Anmeldung bei einem Server. Nur im Arbeitsspeicher.
class DevSession {
  DevSession(this.server, this.token, this.rights, this.expires);

  final String server;
  final String token;
  final Set<String> rights;
  final DateTime? expires;

  bool allows(String right) =>
      rights.contains(right) && (expires == null || DateTime.now().isBefore(expires!));
}

DevSession _devSession(String server, String token, Map<String, dynamic> data) {
  final expires = data['expires'] as int?;
  return DevSession(server, token, (data['rights'] as List).cast<String>().toSet(),
      expires == null ? null : DateTime.fromMillisecondsSinceEpoch(expires));
}

Future<DevSession> devSignIn(
    String server, String email, String password, String device, String deviceName) async {
  final data = await DetailApi(server)._send('POST', 'dev/login',
      json: {'email': email, 'password': password, 'device': device, 'deviceName': deviceName});
  return _devSession(server, data['token'] as String, data);
}

/// Fragt die aktuellen Rechte ab; wirft 401, wenn die Anmeldung nicht mehr gilt.
Future<DevSession> refreshDev(DevSession session) async {
  final data = await DetailApi(session.server, token: session.token)._send('GET', 'dev/me');
  return _devSession(session.server, session.token, data);
}

/// Automaten mit bestätigtem Betreiber; ältere Server kennen das nicht.
Future<Set<String>> verifiedMachines(String server) async {
  try {
    final data = await DetailApi(server)._send('GET', 'verified');
    return (data['ids'] as List).cast<String>().toSet();
  } on ServerError catch (e) {
    if (e.status == 404) return {};
    rethrow;
  }
}

class DetailApi {
  DetailApi(this.server, {this.token = '', this.device = '', this.devToken = ''});

  /// Nachweis der Dev-Rechte, nur für den Testautomaten nötig.
  final String devToken;

  final String server;
  final String token;
  final String device;

  Map<String, String> get headers => {
        'User-Agent': _userAgent,
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
        if (device.isNotEmpty) 'X-Device': device,
        if (devToken.isNotEmpty) 'X-Dev': devToken,
      };

  String photoUrl(int id) => '$server/photos/$id';

  Future<Map<String, dynamic>> _send(String method, String path,
      {Object? json, List<int>? jpeg}) async {
    final request = http.Request(method, Uri.parse('$server/$path'))..headers.addAll(headers);
    if (json != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(json);
    }
    if (jpeg != null) {
      request.headers['Content-Type'] = 'image/jpeg';
      request.bodyBytes = jpeg;
    }
    final response = await http.Response.fromStream(
        await request.send().timeout(const Duration(seconds: 30)));
    Map<String, dynamic> data = {};
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}
    if (response.statusCode >= 300) {
      throw ServerError(response.statusCode,
          data['error'] as String? ?? 'Server antwortet mit ${response.statusCode}.');
    }
    return data;
  }

  Future<List<Map<String, dynamic>>> offers(String machine) async =>
      ((await _send('GET', 'shop/$machine/offers'))['offers'] as List)
          .cast<Map<String, dynamic>>();
  Future<Map<String, dynamic>> shopAccount() => _send('GET', 'shop/me');
  Future<Map<String, dynamic>> reserve(String machine, String offer, {bool redeem = false}) =>
      _send('POST', 'shop/$machine/orders', json: {'offer': offer, 'redeem': redeem});
  Future<Map<String, dynamic>> orderAction(int order, String action, [String code = '']) =>
      _send('POST', 'shop/orders/$order/$action', json: {'code': code});

  Future<Map<String, dynamic>> details(String machine) =>
      _send('GET', 'machines/$machine/details');
  Future<void> addProduct(String machine, String name, double price) =>
      _send('POST', 'machines/$machine/products', json: {'name': name, 'price': price});
  Future<void> vote(int product, int value) =>
      _send('POST', 'products/$product/vote', json: {'value': value});
  Future<void> confirm(String machine) =>
      _send('POST', 'machines/$machine/confirm', json: <String, dynamic>{});
  Future<void> setStatus(String machine, String kind) =>
      _send('POST', 'machines/$machine/status', json: {'kind': kind});
  Future<void> claim(String machine, String name, String note) =>
      _send('POST', 'machines/$machine/claim', json: {'name': name, 'note': note});
  Future<void> deleteProduct(int id) => _send('DELETE', 'products/$id');
  Future<List<String>> favorites() async =>
      ((await _send('GET', 'favorites'))['favorites'] as List).cast<String>();
  Future<void> setFavorite(String machine, bool on) =>
      _send('POST', 'favorites', json: {'id': machine, 'on': on});
  Future<void> addPhoto(String machine, List<int> jpeg) =>
      _send('POST', 'machines/$machine/photos', jpeg: jpeg);
  Future<void> votePhoto(int id, int value) =>
      _send('POST', 'photos/$id/vote', json: {'value': value});
  Future<void> reportPhoto(int id) =>
      _send('POST', 'photos/$id/reports', json: <String, dynamic>{});
  Future<void> deletePhoto(int id) => _send('DELETE', 'photos/$id');
}
