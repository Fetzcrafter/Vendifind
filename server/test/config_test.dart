import 'dart:io';

import 'package:test/test.dart';
import 'package:vendifind_server/vendifind_server.dart';

void main() {
  test('Nur sichere Adressen, Speichern und Laden', () {
    expect(checkService('tileUrl', 'https://karten.example/{z}/{x}/{y}.png'), null);
    expect(checkService('tileUrl', 'https://karten.example/kacheln'), isNotNull);
    expect(checkService('searchUrl', 'http://suche.example'), isNotNull);
    expect(checkService('searchUrl', 'https://name:pw@suche.example'), isNotNull);
    expect(checkService('unsinn', 'https://a.example'), isNotNull);

    final dir = Directory.systemTemp.createTempSync('vendifind');
    final file = File('${dir.path}/server.json');
    expect(ServerConfig.load(file).port, 8080);
    ServerConfig()
      ..port = 9000
      ..services['searchUrl'] = 'https://suche.example/search'
      ..services['overpassUrl'] = 'http://unsicher.example'
      ..save(file);
    final config = ServerConfig.load(file);
    expect(config.port, 9000);
    expect(config.services, {'searchUrl': 'https://suche.example/search'});
    expect(config.publicJson().containsKey('port'), false);
    dir.deleteSync(recursive: true);
  });

  test('Sichern und Wiederherstellen', () async {
    final dir = Directory.systemTemp.createTempSync('vendifind');
    final file = File('${dir.path}/daten.db');
    final copy = File('${dir.path}/sicherung.db');
    Map<String, dynamic> machine(String id) => {
          'id': id,
          'name': 'Automat',
          'category': 'snack',
          'lat': 50.0,
          'lon': 8.0,
          'description': '',
          'hours': null,
        };
    var store = SqliteStore(file);
    await store.add(machine('a'), null);
    store.backup(copy);
    await store.add(machine('b'), null);
    await store.close();

    final junk = File('${dir.path}/quatsch.db')..writeAsStringSync('kein sqlite ' * 100);
    expect(() => SqliteStore.restore(junk, file), throwsFormatException);
    SqliteStore.restore(copy, file);
    store = SqliteStore(file);
    expect(store.count, 1);
    await store.close();
    expect(File('${file.path}.alt').existsSync(), true);
    dir.deleteSync(recursive: true);
  });
}
