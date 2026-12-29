import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:vendifind/models.dart';
import 'package:vendifind/services.dart';
import 'package:vendifind_server/vendifind_server.dart';

void main() {
  late Directory dir;
  late VendifindServer server;
  late String url;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('vendifind');
    server = VendifindServer(File('${dir.path}/daten.json'));
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    url = 'http://127.0.0.1:${server.port}';
  });

  tearDown(() async {
    await server.stop();
    dir.deleteSync(recursive: true);
  });

  final machine = Machine(
      id: 'own-1',
      name: 'Eierautomat am Hof',
      category: Category.food,
      position: const LatLng(50, 8),
      source: Source.user);

  test('Server kennt alle Kategorien der App', () {
    expect(categories, {for (final c in Category.values) c.name});
  });

  test('Eintragen, doppelt senden, melden und nach Neustart wiederfinden', () async {
    await uploadMachine(url, machine);
    await uploadMachine(url, machine);
    await uploadReport(url, machine.id, 'Defekt');
    expect((await loadServerMachines(url)).map((m) => m.name), ['Eierautomat am Hof']);

    await server.stop();
    server = VendifindServer(server.dataFile);
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    expect(server.machineCount, 1);
  });

  test('Unsinn wird abgelehnt', () async {
    Future<int> post(String body, [String type = 'application/json']) async =>
        (await http.post(Uri.parse('$url/machines'), headers: {'Content-Type': type}, body: body))
            .statusCode;
    expect(await post('kein json'), 400);
    expect(await post('{"id":"a","name":"x","category":"snack","lat":500,"lon":0}'), 400);
    expect(await post('{}', 'text/plain'), 415);
    expect(await post('x' * 20000), 413);
    expect(server.machineCount, 0);
  });

  test('Adresse wird vervollständigt', () {
    expect(normalizeServerUrl(' 192.168.0.5:8080/ '), 'http://192.168.0.5:8080');
    expect(normalizeServerUrl(''), '');
  });
}
