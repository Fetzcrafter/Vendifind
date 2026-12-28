import 'dart:convert';
import 'dart:math';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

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

Future<List<Machine>> loadOsmMachines(double south, double west, double north, double east) async {
  final box = '($south,$west,$north,$east)';
  final query = '[out:json][timeout:25];'
      '(node["amenity"="vending_machine"]$box;node["amenity"="atm"]$box;'
      'nwr["shop"="vending_machine"]$box;nwr["shop"]["opening_hours"="24/7"]$box;);'
      'out center $osmLimit;';
  final res = await http.post(
    Uri.parse('https://overpass-api.de/api/interpreter'),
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
      ],
    ));
  }
  return result;
}

Future<LatLng?> searchPlace(String text) async {
  final uri = Uri.https('nominatim.openstreetmap.org', '/search',
      {'q': text, 'format': 'json', 'limit': '1', 'accept-language': 'de'});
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

Future<void> _post(Uri uri, Object body) async {
  final response = await http
      .post(uri,
          headers: {'Content-Type': 'application/json', 'User-Agent': _userAgent},
          body: jsonEncode(body))
      .timeout(const Duration(seconds: 10));
  if (response.statusCode >= 300) {
    throw Exception('Server antwortet mit ${response.statusCode}.');
  }
}

Future<void> uploadMachine(String server, Machine m) =>
    _post(Uri.parse('$server/machines'), m.toJson());

Future<void> uploadReport(String server, String machineId, String text) =>
    _post(Uri.parse('$server/machines/${Uri.encodeComponent(machineId)}/reports'), {'text': text});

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
