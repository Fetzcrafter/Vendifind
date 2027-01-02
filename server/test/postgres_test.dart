// Läuft nur mit einer eingerichteten Datenbank (siehe .github/workflows/db-test.yml).
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:vendifind_server/postgres_store.dart';
import 'package:vendifind_server/security.dart';
import 'package:vendifind_server/vendifind_server.dart';

void main() {
  final url = Platform.environment['VENDIFIND_TEST_DB'];

  test('PBKDF2 stimmt mit dem bekannten Testwert überein', () {
    final hex = pbkdf2('password', utf8.encode('salt'), 2)
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    expect(hex, 'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
  });

  test('Konto anlegen, eintragen, melden, abmelden', () async {
    final server = VendifindServer.withStore(
        await PostgresStore.open(url!, password: Platform.environment['PGPASSWORD']));
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    final client = HttpClient();
    Future<(int, Map<String, dynamic>)> call(String path, [Object? body, String? token]) async {
      final uri = Uri.parse('http://127.0.0.1:${server.port}$path');
      final request = await client.openUrl(body == null ? 'GET' : 'POST', uri);
      if (token != null) request.headers.set('authorization', 'Bearer $token');
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close();
      final text = await response.transform(utf8.decoder).join();
      return (response.statusCode, jsonDecode(text) as Map<String, dynamic>);
    }

    final machine = {
      'id': 'own-1', 'name': 'Eierautomat', 'category': 'food', 'lat': 50.0, 'lon': 8.0,
      'description': 'Am Hof', 'hours': '24/7',
    };
    final login = {'email': 'Test@example.org', 'password': 'ein-langes-passwort'};

    expect((await call('/health')).$2['accounts'], true);
    expect((await call('/machines', machine)).$1, 401);
    final (status, _) = await call('/auth/register', login);
    expect(status, 201);
    expect((await call('/auth/register', login)).$1, 409);
    final wrong = {...login, 'password': 'falsches-passwort'};
    expect((await call('/auth/login', wrong)).$1, 401);
    var token = (await call('/auth/login', login)).$2['token'] as String;

    // Passwort ändern und Konto löschen auch über PostgreSQL.
    final changed = await call('/auth/password',
        {'password': login['password'], 'newPassword': 'noch-ein-passwort'}, token);
    expect(changed.$1, 200);
    final fresh = changed.$2['token'] as String;
    expect((await call('/machines', machine, token)).$1, 401);
    expect((await call('/auth/delete', {'password': 'noch-ein-passwort'}, fresh)).$1, 200);
    expect((await call('/auth/login', {...login, 'password': 'noch-ein-passwort'})).$1, 401);
    expect((await call('/auth/register', login)).$1, 201);
    token = (await call('/auth/login', login)).$2['token'] as String;

    expect((await call('/machines', machine, token)).$1, 201);
    expect((await call('/machines', machine, token)).$1, 200);
    final list = (await call('/machines?south=49&west=7&north=51&east=9')).$2['machines'] as List;
    expect(list, hasLength(1));
    expect(list.first['id'], 'own-1');
    expect(list.first['description'], 'Am Hof');
    expect(list.first['hours'], '24/7');
    expect(list.first['lat'], closeTo(50, 0.0001));
    final report = {'text': 'Defekt'};
    expect((await call('/machines/own-1/reports', report, token)).$1, 201);
    expect((await call('/machines/own-1/reports', report, token)).$1, 201);
    expect((await call('/machines/gibtsnicht/reports', report, token)).$1, 404);

    expect((await call('/auth/logout', {}, token)).$1, 200);
    expect((await call('/machines', machine, token)).$1, 401);

    client.close(force: true);
    await server.stop();
  }, skip: url == null ? 'keine Testdatenbank' : null);

  test('Preise, Fotos, Betreiber, Verwaltung und Dev-Rechte wie mit SQLite', () async {
    final store = await PostgresStore.open(url!, password: Platform.environment['PGPASSWORD']);
    final hash = hashPassword('ein-langes-passwort');
    final wirt = (await store.register('wirt@example.org', hash))!;
    final gast = (await store.register('gast@example.org', hash))!;

    await store.addProduct('osm-5', 'Cola', 300, gast);
    await store.requestClaim('osm-5', wirt, 'Hof', 'Mein Hof');
    final claim = (await store.claims()).single;
    expect(claim['email'], 'wirt@example.org');
    expect(await store.adminAction('claim-approve', claim['id'] as int), true);
    expect(await store.verifiedMachines(), ['osm-5']);
    await store.addProduct('osm-5', 'Eier', 350, wirt);
    var details = await store.details('osm-5', wirt);
    final products = details['products'] as List;
    expect(products.map((p) => p['operator']), [true, false]);
    final cola = products.last['id'] as int;
    expect(await store.vote(cola, wirt, 1), true);
    expect(await store.vote(cola, wirt, -1), true);
    await store.setStatus('osm-5', gast, 'empty');
    await store.setFavorite(gast, 'osm-5', true);
    expect(await store.favorites(gast), ['osm-5']);
    final photo = await store.addPhoto('osm-5', gast, Uint8List.fromList([1, 2, 3]));
    expect(await store.photo(photo), [1, 2, 3]);
    expect(await store.votePhoto(photo, wirt, 1), true);
    details = await store.details('osm-5', null);
    expect((details['products'] as List).last['down'], 1);
    expect(details['status']['count'], 1);
    expect((details['photos'] as List).single['up'], 1);
    await store.confirm('osm-5', gast);
    expect((await store.details('osm-5', gast))['status']['count'], 0);
    expect(await store.deleteProduct(cola, wirt), true);

    await store.reportPhoto(photo, wirt);
    final admin = await store.adminData();
    expect((admin['photos'] as List).single['id'], photo);
    expect(await store.adminAction('photo-keep', photo), true);
    // Meldung und Automat stammen aus dem Test davor.
    final report = (admin['reports'] as List).first['id'] as int;
    expect(await store.adminAction('report-done', report), true);
    final row = (admin['machines'] as List).first['row'] as int;
    expect(await store.adminAction('machine-delete', row), true);

    expect((await store.devLogin(gast, 'geraet1', 'Handy', 'h1')).rights, isEmpty);
    final device = (await store.devDevices()).single['id'] as int;
    expect(await store.grantDevice(device, {'test'}), true);
    expect((await store.devAccess('h1'))!.rights, {'test'});
    await store.grantDevice(device, {'test'}, DateTime.now().subtract(const Duration(minutes: 1)));
    expect((await store.devAccess('h1'))!.rights, isEmpty);
    await store.startSession(gast, 's1');
    final nr = (await store.users()).firstWhere((u) => u['email'] == 'gast@example.org')['id'];
    expect(await store.blockUser(nr as int, true), true);
    expect(await store.isBlocked(gast), true);
    expect(await store.devAccess('h1'), null);
    expect(await store.sessionUser('s1'), null);
    expect(await store.auditLog(), isNotEmpty);

    await store.deleteAccount(gast);
    await store.deleteAccount(wirt);
    expect(await store.claims(), isEmpty);
    await store.close();
  }, skip: url == null ? 'keine Testdatenbank' : null);
}
