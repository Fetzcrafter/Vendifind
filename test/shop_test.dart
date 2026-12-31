import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vendifind/services.dart';
import 'package:vendifind_server/vendifind_server.dart';

void main() {
  late Directory dir;
  late VendifindServer server;
  late DetailApi api;
  late DateTime now;
  const machine = SimulatedMachine.id;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('vendifind');
    now = DateTime(2027, 1, 1, 12);
    server = VendifindServer(File('${dir.path}/daten.db'));
    server.shop = Shop(SimulatedMachine(), now: () => now);
    await server.start(address: InternetAddress.loopbackIPv4, port: 0);
    api = DetailApi('http://127.0.0.1:${server.port}', device: 'geraet1');
  });

  tearDown(() async {
    await server.stop();
    dir.deleteSync(recursive: true);
  });

  Future<int> available(String id) async =>
      (await api.offers(machine)).firstWhere((o) => o['id'] == id)['available'] as int;

  Future<int> points() async => (await api.shopAccount())['points'] as int;

  Future<Map<String, dynamic>> buy(String offer, {bool redeem = false}) async {
    final order = await api.reserve(machine, offer, redeem: redeem);
    final paid = await api.orderAction(order['id'] as int, 'pay');
    return api.orderAction(order['id'] as int, 'collect', paid['code'] as String);
  }

  Matcher status(int code) =>
      throwsA(isA<ServerError>().having((e) => e.status, 'status', code));

  test('Reservieren, bezahlen, abholen gibt Punkte', () async {
    final order = await api.reserve(machine, 'cola');
    expect(order.containsKey('code'), false);
    expect(await available('cola'), 4);
    final id = order['id'] as int;
    await expectLater(api.orderAction(id, 'collect', '000000'), status(409));
    final paid = await api.orderAction(id, 'pay');
    await expectLater(api.orderAction(id, 'pay'), status(409));
    final wrong = paid['code'] == '000000' ? '111111' : '000000';
    await expectLater(api.orderAction(id, 'collect', wrong), status(403));
    final done = await api.orderAction(id, 'collect', paid['code'] as String);
    expect(done['state'], 'done');
    expect(await available('cola'), 4);
    expect(await points(), 18);
  });

  test('Klemmt das Fach, wird erstattet', () async {
    expect((await buy('klemmt'))['state'], 'refunded');
    expect(await points(), 0);
  });

  test('Ausverkauft, Altersgrenze und fremde Bestellung', () async {
    final first = await api.reserve(machine, 'tuete');
    await api.reserve(machine, 'tuete');
    await expectLater(api.reserve(machine, 'tuete'), status(409));
    await expectLater(api.reserve(machine, 'bier'), status(403));
    final other = DetailApi(api.server, device: 'geraet2');
    await expectLater(other.orderAction(first['id'] as int, 'cancel'), status(404));
  });

  test('Reservierung verfällt, bezahlte Ware wird nach einem Tag erstattet', () async {
    await api.reserve(machine, 'cola');
    final paid = await api.reserve(machine, 'riegel');
    await api.orderAction(paid['id'] as int, 'pay');
    now = now.add(const Duration(minutes: 11));
    expect(await available('cola'), 5);
    expect(await available('riegel'), 7);
    now = now.add(const Duration(hours: 24));
    expect(await available('riegel'), 8);
  });

  test('Punkte einlösen und beim Stornieren zurückbekommen', () async {
    await expectLater(api.reserve(machine, 'cola', redeem: true), status(409));
    // 35 + 35 + 18 + 13 Punkte.
    for (final offer in ['tuete', 'tuete', 'cola', 'riegel']) {
      await buy(offer);
    }
    expect(await points(), 101);
    final order = await api.reserve(machine, 'cola', redeem: true);
    expect(order['cents'], 80);
    expect(await points(), 1);
    await api.orderAction(order['id'] as int, 'cancel');
    expect(await points(), 101);
  });
}
