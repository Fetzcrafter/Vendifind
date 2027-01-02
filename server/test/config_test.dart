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
}
