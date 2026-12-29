import 'dart:io';

import 'package:vendifind_server/postgres_store.dart';
import 'package:vendifind_server/vendifind_server.dart';

/// Start: vendifind-server [--port 8080] [--host 0.0.0.0] [--data daten.json] [--accounts]
/// Mit Konten: VENDIFIND_DB=postgres://vendifind_server@localhost/vendifind und PGPASSWORD.
Future<void> main(List<String> args) async {
  String option(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final database = option('database', Platform.environment['VENDIFIND_DB'] ?? '');
  final VendifindServer server;
  if (database.isEmpty) {
    final file = File(option('data', 'vendifind-daten.json'));
    server = VendifindServer.withStore(
        args.contains('--accounts') ? JsonAccountStore(file) : JsonStore(file));
  } else {
    server = VendifindServer.withStore(
        await PostgresStore.open(database, password: Platform.environment['PGPASSWORD']));
  }
  await server.start(address: option('host', '0.0.0.0'), port: int.parse(option('port', '8080')));
  print('Vendifind-Server läuft auf Port ${server.port}.');
  print(database.isEmpty && !args.contains('--accounts')
      ? 'Ohne Anmeldung – nur im eigenen Netz betreiben. Beenden mit Strg+C.'
      : 'Mit Konten. Ins Internet nur hinter HTTPS. Beenden mit Strg+C.');
  for (final interface in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
    for (final a in interface.addresses) {
      print('Adresse für die App: http://${a.address}:${server.port}');
    }
  }
}
