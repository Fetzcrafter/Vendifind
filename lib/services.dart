import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'models.dart';

// Nur für die Testversion: öffentliche OpenStreetMap-Dienste, sparsam genutzt.
// Vor einer Veröffentlichung braucht es einen eigenen Anbieter.
const _userAgent = 'Vendifind-Test/0.1 (de.fetzcrafter.vendifind)';

Future<List<Machine>> loadOsmMachines(double south, double west, double north, double east) async {
  final box = '($south,$west,$north,$east)';
  final query = '[out:json][timeout:20];'
      '(node["amenity"="vending_machine"]$box;node["amenity"="atm"]$box;);'
      'out body 400;';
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
    if (category == null || el['lat'] == null || el['lon'] == null) continue;
    final operatorName = tags['operator'] ?? tags['brand'];
    result.add(Machine(
      id: 'osm-${el['id']}',
      name: (tags['name'] as String?) ??
          (operatorName != null
              ? '${category.label}-Automat ($operatorName)'
              : '${category.label}-Automat'),
      category: category,
      position: LatLng((el['lat'] as num).toDouble(), (el['lon'] as num).toDouble()),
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
