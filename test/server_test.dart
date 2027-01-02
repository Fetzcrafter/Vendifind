import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:vendifind/models.dart';
import 'package:vendifind/services.dart';
import 'package:vendifind_server/vendifind_server.dart';

/// Winziges gültiges Gerüst: Kopf, Bilddaten, Ende.
const _jpeg = [0xFF, 0xD8, 0xFF, 0xDA, 0, 2, 0x11, 0x22, 0xFF, 0x00, 0x33, 0xFF, 0xD9];

void main() {
  late Directory dir;
  late VendifindServer server;
  late String url;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('vendifind');
    server = VendifindServer(File('${dir.path}/daten.db'));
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
    server = VendifindServer(File('${dir.path}/daten.db'));
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    expect((server.store as SqliteStore).count, 1);
  });

  test('Unsinn wird abgelehnt', () async {
    Future<int> post(String body, [String type = 'application/json']) async =>
        (await http.post(Uri.parse('$url/machines'), headers: {'Content-Type': type}, body: body))
            .statusCode;
    expect(await post('kein json'), 400);
    expect(await post('{"id":"a","name":"x","category":"snack","lat":500,"lon":0}'), 400);
    expect(await post('{}', 'text/plain'), 415);
    expect(await post('x' * 20000), 413);
    expect((server.store as SqliteStore).count, 0);
  });

  test('Konten mit eingebauter Datenbank: anmelden, eintragen, abmelden', () async {
    await server.stop();
    server = VendifindServer.withStore(SqliteAccountStore(File('${dir.path}/konten.db')));
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    url = 'http://127.0.0.1:${server.port}';

    expect((await serverInfo(url)).accounts, true);
    await expectLater(uploadMachine(url, machine), throwsA(isA<ServerError>()));
    await authenticate(url, 'a@example.org', 'ein-langes-passwort', register: true);
    final token =
        await authenticate(url, 'a@example.org', 'ein-langes-passwort', register: false);
    await uploadMachine(url, machine, token);
    expect(await loadServerMachines(url), hasLength(1));
    await endServerSession(url, token);
    await expectLater(uploadMachine(url, machine, token), throwsA(isA<ServerError>()));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('Preise, Stimmen, Bestätigen, Favoriten und Fotos teilen', () async {
    final a = DetailApi(url, device: 'geraeta');
    final b = DetailApi(url, device: 'geraetb');
    expect((await serverInfo(url)).details, true);

    await a.addProduct('osm-1', 'Wasser', 1.5);
    var products = (await b.details('osm-1'))['products'] as List;
    final id = products.single['id'] as int;
    await b.vote(id, 1);
    await b.vote(id, 1);
    products = (await a.details('osm-1'))['products'] as List;
    expect([products.single['price'], products.single['up'], products.single['mine']], [1.5, 1, 0]);
    await b.vote(id, 0);
    expect(((await a.details('osm-1'))['products'] as List).single['up'], 0);

    await a.confirm('osm-1');
    await a.confirm('osm-1');
    expect((await b.details('osm-1'))['confirmations']['count'], 1);

    // Leer/defekt sehen auch andere; eine spätere Bestätigung hebt es auf.
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await a.setStatus('osm-9', 'empty');
    final seen = (await b.details('osm-9'))['status'] as Map<String, dynamic>;
    expect((seen['count'], seen['kind'], seen['mine']), (1, 'empty', ''));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await b.confirm('osm-9');
    expect((await b.details('osm-9'))['status']['count'], 0);
    await a.setStatus('osm-9', '');
    expect((await a.details('osm-9'))['status']['mine'], '');
    await expectLater(a.setStatus('osm-9', 'kaputt'), throwsA(isA<ServerError>()));

    await a.setFavorite('osm-1', true);
    expect(await a.favorites(), ['osm-1']);
    expect(await b.favorites(), isEmpty);
    await a.setFavorite('osm-1', false);
    expect(await a.favorites(), isEmpty);

    await a.addPhoto('osm-1', _jpeg);
    final photo = ((await b.details('osm-1'))['photos'] as List).single['id'] as int;
    final loaded = await http.get(Uri.parse(b.photoUrl(photo)));
    expect(loaded.bodyBytes, cleanJpeg(Uint8List.fromList(_jpeg)));
    await b.votePhoto(photo, 1);
    await b.votePhoto(photo, 1);
    var shown = ((await a.details('osm-1'))['photos'] as List).single;
    expect([shown['up'], shown['down'], shown['vote']], [1, 0, 0]);
    await a.addPhoto('osm-1', _jpeg);
    // Besser bewertet steht vorn, auch wenn das andere neuer ist.
    expect((((await a.details('osm-1'))['photos'] as List).first as Map)['id'], photo);
    await b.votePhoto(photo, -1);
    shown = ((await b.details('osm-1'))['photos'] as List).last;
    expect([shown['id'], shown['down'], shown['vote']], [photo, 1, -1]);
    await a.deletePhoto(
        ((await a.details('osm-1'))['photos'] as List).first['id'] as int);
    await expectLater(b.votePhoto(9999, 1), throwsA(isA<ServerError>()));
    await expectLater(b.deletePhoto(photo), throwsA(isA<ServerError>()));
    await b.reportPhoto(photo);
    expect((await b.details('osm-1'))['photos'], isEmpty);
    await a.deletePhoto(photo);
    expect((await a.details('osm-1'))['photos'], isEmpty);
    await expectLater(a.addPhoto('osm-1', [1, 2, 3]), throwsA(isA<ServerError>()));
  });

  test('Betreiber: anfragen, bestätigen, Preise pflegen, Konto löschen', () async {
    await server.stop();
    final store = SqliteAccountStore(File('${dir.path}/b.db'));
    server = VendifindServer.withStore(store);
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    url = 'http://127.0.0.1:${server.port}';
    const password = 'ein-langes-passwort';
    final wirt = await authenticate(url, 'wirt@example.org', password, register: true);
    final a = DetailApi(url, token: wirt);
    final b = DetailApi(url,
        token: await authenticate(url, 'gast@example.org', password, register: true));

    await b.addProduct('osm-5', 'Cola', 3);
    await a.claim('osm-5', 'Hofautomat', 'Steht auf meinem Hof');
    var details = await a.details('osm-5');
    expect([details['operator']['mine'], details['operator']['verified']], ['pending', false]);
    final foreign = (details['products'] as List).single['id'] as int;
    await expectLater(a.deleteProduct(foreign), throwsA(isA<ServerError>()));

    expect(store.claims().single['email'], 'wirt@example.org');
    expect(store.decideClaim(store.claims().single['id'] as int, true), true);
    await a.addProduct('osm-5', 'Eier', 3.5);
    details = await b.details('osm-5');
    expect((details['products'] as List).map((p) => p['operator']), [true, false]);
    expect(details['operator']['verified'], true);
    await a.deleteProduct(foreign);
    expect((await b.details('osm-5'))['products'], hasLength(1));

    await deleteServerAccount(url, wirt, password);
    expect(store.claims(), isEmpty);
    expect((await b.details('osm-5'))['operator']['verified'], false);
  });

  test('Dev-Rechte: Anfrage, Freigabe, Testautomat, Entzug, Ablauf', () async {
    await server.stop();
    final store = SqliteAccountStore(File('${dir.path}/dev.db'));
    server = VendifindServer.withStore(store)..shop = Shop(SimulatedMachine());
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    url = 'http://127.0.0.1:${server.port}';
    const password = 'ein-langes-passwort';
    await authenticate(url, 'dev@example.org', password, register: true);
    Future<DevSession> login([String secret = password]) =>
        devSignIn(url, 'dev@example.org', secret, 'geraet1', 'Testhandy');
    Matcher status(int code) =>
        throwsA(isA<ServerError>().having((e) => e.status, 'status', code));

    await expectLater(login('falsches-passwort'), status(401));
    await expectLater(login(), status(403));
    final id = store.devDevices().single['id'] as int;
    expect(store.grantDevice(id, {'debug', 'unsinn'}), true);
    var session = await login();
    expect(session.rights, {'debug'});
    final shop = '$url/shop/${SimulatedMachine.id}/offers';
    Future<int> offers() async =>
        (await http.get(Uri.parse(shop), headers: {'x-dev': session.token})).statusCode;
    expect(await offers(), 403);

    store.grantDevice(id, {'test'});
    expect((await refreshDev(session)).rights, {'test'});
    expect(await offers(), 200);

    store.grantDevice(id, {'test'}, DateTime.now().subtract(const Duration(minutes: 1)));
    expect((await refreshDev(session)).rights, isEmpty);
    expect(await offers(), 403);

    store.grantDevice(id, {'test'});
    store.blockUser(store.users().single['id'] as int, true);
    await expectLater(refreshDev(session), status(401));
    await expectLater(login(), status(403));
    expect(store.auditLog().map((e) => e['text']).join(' '), isNot(contains(password)));
    expect(server.monitor.events.join(' '), isNot(contains(password)));
    expect(server.monitor.requests.map((r) => r.path), contains('/dev/login'));
  });

  test('Verwaltung: nur mit Link, nur direkt vom eigenen Rechner', () async {
    await uploadMachine(url, machine);
    await uploadReport(url, machine.id, '<script>alert(1)</script>');
    Future<http.Response> get(String path, [Map<String, String> headers = const {}]) =>
        http.get(Uri.parse('$url/$path'), headers: headers);
    expect((await get('admin')).statusCode, 404);

    final key = Uri.parse(server.enableAdmin()).fragment;
    final auth = {'Authorization': 'Bearer $key'};
    expect((await get('admin')).body, isNot(contains(key)));
    expect((await get('admin/data')).statusCode, 401);
    expect((await get('admin/data', {...auth, 'X-Forwarded-For': '1.2.3.4'})).statusCode, 404);

    Future<int> act(String action, int id) async => (await http.post(
            Uri.parse('$url/admin/action'),
            headers: {...auth, 'Content-Type': 'application/json'},
            body: '{"action":"$action","id":$id}'))
        .statusCode;
    final data = jsonDecode((await get('admin/data', auth)).body) as Map<String, dynamic>;
    expect((data['reports'] as List).length, 1);
    expect(await act('report-done', data['reports'][0]['id'] as int), 200);
    expect(await act('machine-delete', data['machines'][0]['row'] as int), 200);
    expect(await act('machine-delete', 999), 404);
    expect(await loadServerMachines(url), isEmpty);
  });

  test('Passwort ändern und Konto löschen', () async {
    await server.stop();
    server = VendifindServer.withStore(SqliteAccountStore(File('${dir.path}/v.db')));
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    url = 'http://127.0.0.1:${server.port}';
    const mail = 'b@example.org', old = 'ein-langes-passwort', next = 'noch-ein-passwort';

    final token = await authenticate(url, mail, old, register: true);
    await expectLater(changePassword(url, token, 'falsch-falsch', next),
        throwsA(isA<ServerError>().having((e) => e.status, 'status', 403)));
    final fresh = await changePassword(url, token, old, next);
    await expectLater(uploadMachine(url, machine, token), throwsA(isA<ServerError>()));
    await expectLater(
        authenticate(url, mail, old, register: false), throwsA(isA<ServerError>()));
    await uploadMachine(url, machine, fresh);
    await DetailApi(url, token: fresh).setFavorite(machine.id, true);

    await deleteServerAccount(url, fresh, next);
    await expectLater(
        authenticate(url, mail, next, register: false), throwsA(isA<ServerError>()));
    expect(await loadServerMachines(url), hasLength(1));
    final again = await authenticate(url, mail, old, register: true);
    expect(await DetailApi(url, token: again).favorites(), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('X-Forwarded-For zählt nur vom eigenen Rechner', () {
    final local = InternetAddress.loopbackIPv4, lan = InternetAddress('192.168.0.9');
    expect(clientAddress(local, '1.2.3.4, 5.6.7.8'), '5.6.7.8');
    expect(clientAddress(local, null), '127.0.0.1');
    expect(clientAddress(lan, '1.2.3.4'), '192.168.0.9');
  });

  test('Mit Konten darf ohne Anmeldung nur gelesen werden', () async {
    await server.stop();
    server = VendifindServer.withStore(SqliteAccountStore(File('${dir.path}/k.db')));
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    url = 'http://127.0.0.1:${server.port}';
    final guest = DetailApi(url, device: 'gast');
    expect((await guest.details('osm-1'))['products'], isEmpty);
    await expectLater(guest.addProduct('osm-1', 'x', 1), throwsA(isA<ServerError>()));
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('Fotos verlieren Ort und Kameradaten, behalten die Drehung', () {
    // Exif mit Drehung 6, dahinter ein erfundener Ortstext.
    final exif = [
      0x45, 0x78, 0x69, 0x66, 0, 0, 0x4D, 0x4D, 0, 0x2A, 0, 0, 0, 8, 0, 1, //
      0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0, ...'GEHEIM'.codeUnits,
    ];
    final input = Uint8List.fromList([
      0xFF, 0xD8, 0xFF, 0xE1, 0, exif.length + 2, ...exif, //
      ..._jpeg.sublist(2), ...'ANHANG'.codeUnits,
    ]);
    final clean = cleanJpeg(input)!;
    final text = String.fromCharCodes(clean);
    expect(text, isNot(contains('GEHEIM')));
    expect(text, isNot(contains('ANHANG')));
    expect(text, contains('Exif'));
    expect(cleanJpeg(clean), clean);
  });

  test('Passwort nur über HTTPS oder im eigenen Netz', () {
    expect(isSafeForPassword('http://192.168.0.5:8080'), true);
    expect(isSafeForPassword('https://beispiel.de'), true);
    expect(isSafeForPassword('http://beispiel.de'), false);
    expect(isSafeForPassword('http://192.168.0.5.beispiel.de'), false);
  });

  test('Nur WLAN-Adressen werden zum Eintragen angeboten', () {
    expect(isLanAddress('wlan0', '192.168.178.20'), true);
    expect(isLanAddress('swlan0', '10.42.0.1'), true);
    expect(isLanAddress('rmnet_data2', '10.120.4.7'), false);
    expect(isLanAddress('tun0', '10.8.0.2'), false);
    expect(isLanAddress('wlan0', '100.70.1.2'), false);
  });

  test('Adresse wird vervollständigt', () {
    expect(normalizeServerUrl(' 192.168.0.5:8080/ '), 'http://192.168.0.5:8080');
    expect(normalizeServerUrl(''), '');
  });
}
