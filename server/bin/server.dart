import 'dart:io';

import 'package:vendifind_server/postgres_store.dart';
import 'package:vendifind_server/vendifind_server.dart';

/// Start: vendifind-server [--port 8080] [--host 0.0.0.0] [--data daten.db] [--accounts] [--simulator] [--admin]
///        --data daten.db --backup kopie.db | --restore kopie.db (Server beendet)
///        [--config vendifind-server.json]  (port, tileUrl, searchUrl, overpassUrl, attribution)
/// Betreiber-Anfragen (Konten nötig): --data daten.db --claims | --approve 3 | --reject 3
/// Dev-Rechte: --data daten.db --devices | --grant 1 --rights test,debug [--days 7] | --revoke 1
/// Mit Konten: VENDIFIND_DB=postgres://vendifind_server@localhost/vendifind und PGPASSWORD.
Future<void> main(List<String> args) async {
  String option(String name, String fallback) {
    final i = args.indexOf('--$name');
    return i >= 0 && i + 1 < args.length ? args[i + 1] : fallback;
  }

  final database = option('database', Platform.environment['VENDIFIND_DB'] ?? '');
  Future<Store> accountStore() async => database.isEmpty
      ? SqliteAccountStore(File(option('data', 'vendifind-daten.db')))
      : await PostgresStore.open(database, password: Platform.environment['PGPASSWORD']);

  if (args.any(const {'--claims', '--approve', '--reject'}.contains)) {
    final store = await accountStore();
    final claims = store as ClaimStore;
    final approve = args.contains('--approve');
    if (approve || args.contains('--reject')) {
      final id = int.tryParse(option(approve ? 'approve' : 'reject', ''));
      print(id != null && await claims.decideClaim(id, approve)
          ? 'Erledigt.'
          : 'Anfrage unbekannt.');
    }
    for (final c in await claims.claims()) {
      print('${c['id']}  ${c['status']}  ${c['email']}  ${c['name']}: ${c['note']}');
    }
    await store.close();
    return;
  }

  if (args.any(const {'--devices', '--grant', '--revoke'}.contains)) {
    final store = await accountStore();
    final dev = store as DevStore;
    if (args.contains('--grant')) {
      final rights = option('rights', '').split(',').where(devRights.containsKey).toSet();
      final days = int.tryParse(option('days', ''));
      final ok = rights.isNotEmpty &&
          await dev.grantDevice(int.tryParse(option('grant', '')) ?? -1, rights,
              days == null ? null : DateTime.now().add(Duration(days: days)));
      print(ok ? 'Freigegeben.' : 'Gerät oder Rechte unbekannt: ${devRights.keys.join(',')}');
    } else if (args.contains('--revoke')) {
      final ok = await dev.grantDevice(int.tryParse(option('revoke', '')) ?? -1, {});
      print(ok ? 'Entzogen.' : 'Gerät unbekannt.');
    }
    for (final d in await dev.devDevices()) {
      print('${d['id']}  ${d['email']}  ${d['name']}  [${d['rights']}]');
    }
    await store.close();
    return;
  }

  if (args.any(const {'--backup', '--restore'}.contains)) {
    if (database.isNotEmpty) {
      print('PostgreSQL mit pg_dump und pg_restore sichern.');
      return;
    }
    final file = File(option('data', 'vendifind-daten.db'));
    if (args.contains('--backup')) {
      final store = SqliteStore(file);
      store.backup(File(option('backup', 'vendifind-sicherung.db')));
      await store.close();
      print('Gesichert. Die Datei enthält E-Mail-Adressen und Passwort-Hashes.');
    } else {
      SqliteStore.restore(File(option('restore', 'vendifind-sicherung.db')), file);
      print('Wiederhergestellt; die bisherigen Daten liegen in ${file.path}.alt.');
    }
    return;
  }

  final VendifindServer server;
  if (database.isEmpty) {
    final file = File(option('data', 'vendifind-daten.db'));
    server = VendifindServer.withStore(
        args.contains('--accounts') ? SqliteAccountStore(file) : SqliteStore(file));
  } else {
    server = VendifindServer.withStore(await accountStore());
  }
  if (args.contains('--simulator')) server.shop = Shop(SimulatedMachine());
  server.config = ServerConfig.load(File(option('config', 'vendifind-server.json')));
  await server.start(
      address: option('host', '0.0.0.0'),
      port: int.parse(option('port', '${server.config.port}')));
  print('Vendifind-Server läuft auf Port ${server.port}.');
  print(database.isEmpty && !args.contains('--accounts')
      ? 'Ohne Anmeldung – nur im eigenen Netz betreiben. Beenden mit Strg+C.'
      : 'Mit Konten. Ins Internet nur hinter HTTPS. Beenden mit Strg+C.');
  for (final url in await lanAddresses(server.port)) {
    print('Adresse für die App: $url');
  }
  if (args.contains('--admin')) {
    print('Verwaltung (nur auf diesem Rechner, Link geheim halten): ${server.enableAdmin()}');
  }
}
