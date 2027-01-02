/// Einstellungen des Servers in einer JSON-Datei. Keine Geheimnisse: Die Dienst-Adressen
/// bekommt jede App, die den Server nutzt.
library;

import 'dart:convert';
import 'dart:io';

/// Dienste, die der Server den Apps vorgeben kann, mit Beschriftung.
const serviceKeys = {
  'tileUrl': 'Kartenbilder',
  'searchUrl': 'Adresssuche (wie Nominatim)',
  'overpassUrl': 'Automaten laden (Overpass)',
};

/// null, wenn [value] taugt, sonst was daran nicht stimmt.
String? checkService(String key, String value) {
  if (!serviceKeys.containsKey(key)) return 'Unbekannte Einstellung.';
  if (value.length > 300) return 'Adresse ist zu lang.';
  final uri = Uri.tryParse(value);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    return 'Nur vollständige https-Adressen.';
  }
  if (key == 'tileUrl' && !['{z}', '{x}', '{y}'].every(value.contains)) {
    return 'Kartenbilder brauchen {z}, {x} und {y}.';
  }
  return null;
}

class ServerConfig {
  int port = 8080;

  /// Nur vorgegebene Dienste; was fehlt, nimmt die App wie eingebaut.
  final Map<String, String> services = {};

  /// Zusätzliche Quellenangabe auf der Karte, falls der Kartendienst das verlangt.
  String attribution = '';

  Map<String, dynamic> toJson() => {'port': port, ...services, 'attribution': attribution};

  /// Was Apps unter /config bekommen.
  Map<String, dynamic> publicJson() => {...services, 'attribution': attribution};

  /// Ungültiges wird übergangen; eine fehlende Datei ergibt die Vorgaben.
  static ServerConfig load(File file) {
    final config = ServerConfig();
    if (!file.existsSync()) return config;
    final data = jsonDecode(file.readAsStringSync());
    if (data is! Map) return config;
    final port = data['port'];
    if (port is int && port > 0 && port < 65536) config.port = port;
    for (final key in serviceKeys.keys) {
      final value = data[key];
      if (value is String && checkService(key, value) == null) config.services[key] = value;
    }
    final attribution = data['attribution'];
    if (attribution is String && attribution.length <= 100) config.attribution = attribution;
    return config;
  }

  void save(File file) =>
      file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(toJson()), flush: true);
}
