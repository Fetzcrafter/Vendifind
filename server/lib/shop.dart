/// Kaufen am Automaten, unabhängig vom Anbieter. Ein Anbieter (z. B. Nayax) wird später als
/// weitere [MachineLink] angebunden; bis dahin gibt es nur den [SimulatedMachine].
library;

import 'dart:math';

import 'store.dart';

class Offer {
  const Offer(this.id, this.name, this.cents,
      {this.stock = 0, this.surprise = false, this.minAge = 0});

  final String id;
  final String name;
  final int cents;
  final int stock;
  final bool surprise;
  final int minAge;
}

/// Verbindung zu Automaten eines Anbieters. Bei echten Anbietern liegen die Schlüssel nur auf
/// dem Server, nie in der App.
abstract class MachineLink {
  bool serves(String machine);

  /// Angebote mit dem Bestand, den der Automat meldet.
  Future<List<Offer>> offers(String machine);

  /// false = nicht bezahlt.
  Future<bool> charge(int cents, String order);
  Future<void> refund(int cents, String order);

  /// false = nichts ausgegeben.
  Future<bool> dispense(String machine, String offer);
}

/// Gespielter Automat zum Testen: kein Geld, keine Hardware.
class SimulatedMachine implements MachineLink {
  static const id = 'testautomat';

  final _stock = {'cola': 5, 'riegel': 8, 'tuete': 2, 'klemmt': 9, 'bier': 4};

  @override
  bool serves(String machine) => machine == id;

  @override
  Future<List<Offer>> offers(String machine) async => [
        Offer('cola', 'Cola 0,33 l', 180, stock: _stock['cola']!),
        Offer('riegel', 'Schokoriegel', 130, stock: _stock['riegel']!),
        Offer('tuete', 'Überraschungstüte', 350, stock: _stock['tuete']!, surprise: true),
        Offer('klemmt', 'Testfach (klemmt immer)', 100, stock: _stock['klemmt']!),
        Offer('bier', 'Bier 0,5 l', 250, stock: _stock['bier']!, minAge: 16),
      ];

  @override
  Future<bool> charge(int cents, String order) async => true;

  @override
  Future<void> refund(int cents, String order) async {}

  @override
  Future<bool> dispense(String machine, String offer) async {
    final left = _stock[offer] ?? 0;
    if (offer == 'klemmt' || left <= 0) return false;
    _stock[offer] = left - 1;
    return true;
  }
}

enum OrderState { reserved, paying, paid, dispensing, done, cancelled, refunded }

class Order {
  Order(this.id, this.user, this.machine, this.offer, this.cents, this.usedPoints, this.code,
      this.expires);

  final int id;
  final String user;
  final String machine;
  final Offer offer;
  final int cents;
  final int usedPoints;
  final String code;
  DateTime expires;
  OrderState state = OrderState.reserved;

  /// Belegt noch Ware.
  bool get open => state.index <= OrderState.dispensing.index;

  Map<String, dynamic> toJson() => {
        'id': id,
        'machine': machine,
        'name': offer.name,
        'cents': cents,
        'state': state.name,
        // Abholcode erst nach dem Bezahlen.
        if (state == OrderState.paid) 'code': code,
      };
}

/// Reservieren, bezahlen, abholen, Punkte. Liegt nur im Arbeitsspeicher: Für echte Käufe
/// muss das vorher in die Datenbank.
class Shop {
  Shop(this.link, {DateTime Function()? now}) : _now = now ?? DateTime.now;

  static const reserveFor = Duration(minutes: 10);
  static const collectWithin = Duration(hours: 24);
  static const pointsPerEuro = 10;
  static const redeemPoints = 100;
  static const redeemCents = 100;
  static const _maxOpen = 3;
  static const _maxOrders = 1000;

  final MachineLink link;
  final DateTime Function() _now;
  final _orders = <int, Order>{};
  final _points = <String, int>{};
  final _random = Random.secure();
  int _next = 1;

  int points(String user) => _points[user] ?? 0;

  void _addPoints(String user, int value) => _points[user] = points(user) + value;

  Future<void> _expire() async {
    final due = _orders.values
        .where((o) =>
            (o.state == OrderState.reserved || o.state == OrderState.paid) &&
            !o.expires.isAfter(_now()))
        .toList();
    for (final o in due) {
      if (o.state == OrderState.reserved) {
        o.state = OrderState.cancelled;
        _addPoints(o.user, o.usedPoints);
      } else if (o.state == OrderState.paid) {
        await _refund(o);
      }
    }
  }

  Future<void> _refund(Order o) async {
    // Zustand vor dem ersten await ändern, damit nichts doppelt erstattet wird.
    o.state = OrderState.refunded;
    _addPoints(o.user, o.usedPoints);
    await link.refund(o.cents, '${o.id}');
  }

  int _reserved(String machine, String offer) => _orders.values
      .where((o) => o.open && o.machine == machine && o.offer.id == offer)
      .length;

  Future<List<Map<String, dynamic>>> offers(String machine) async {
    if (!link.serves(machine)) throw Rejected(404, 'Dieser Automat kann noch nicht verkaufen.');
    await _expire();
    return [
      for (final o in await link.offers(machine))
        {
          'id': o.id,
          'name': o.name,
          'cents': o.cents,
          'available': max(0, o.stock - _reserved(machine, o.id)),
          'surprise': o.surprise,
          'minAge': o.minAge,
        }
    ];
  }

  Future<List<Map<String, dynamic>>> orders(String user) async {
    await _expire();
    return [
      for (final o in _orders.values.toList().reversed)
        if (o.user == user) o.toJson()
    ].take(20).toList();
  }

  Future<Order> reserve(String user, String machine, String offerId,
      {bool redeem = false}) async {
    if (!link.serves(machine)) throw Rejected(404, 'Dieser Automat kann noch nicht verkaufen.');
    await _expire();
    final found = (await link.offers(machine)).where((o) => o.id == offerId);
    if (found.isEmpty) throw Rejected(404, 'Angebot unbekannt.');
    final offer = found.first;
    // Bis es einen echten Altersnachweis gibt, wird Ware mit Altersgrenze nicht verkauft.
    if (offer.minAge > 0) throw Rejected(403, 'Altersnachweis ist noch nicht verfügbar.');
    // Ab hier ohne await, damit nicht zwei dasselbe letzte Stück bekommen.
    if (_orders.values.where((o) => o.open && o.user == user).length >= _maxOpen) {
      throw Rejected(409, 'Höchstens $_maxOpen offene Bestellungen.');
    }
    if (offer.stock - _reserved(machine, offerId) <= 0) throw Rejected(409, 'Ausverkauft.');
    if (redeem && points(user) < redeemPoints) throw Rejected(409, 'Zu wenig Punkte.');
    if (_orders.length >= _maxOrders) _orders.removeWhere((_, o) => !o.open);
    if (_orders.length >= _maxOrders) throw Rejected(507, 'Server ist voll.');
    final used = redeem ? redeemPoints : 0;
    final cents = max(0, offer.cents - (redeem ? redeemCents : 0));
    final code = _random.nextInt(1000000).toString().padLeft(6, '0');
    final order = Order(
        _next++, user, machine, offer, cents, used, code, _now().add(reserveFor));
    _addPoints(user, -used);
    return _orders[order.id] = order;
  }

  Future<Order> _own(String user, int id) async {
    await _expire();
    final order = _orders[id];
    if (order == null || order.user != user) throw Rejected(404, 'Bestellung unbekannt.');
    return order;
  }

  Future<Order> pay(String user, int id) async {
    final o = await _own(user, id);
    if (o.state != OrderState.reserved) throw Rejected(409, 'Nicht mehr zu bezahlen.');
    o.state = OrderState.paying;
    var ok = false;
    try {
      ok = await link.charge(o.cents, '${o.id}');
    } finally {
      o.state = ok ? OrderState.paid : OrderState.reserved;
    }
    if (!ok) throw Rejected(402, 'Zahlung abgelehnt.');
    o.expires = _now().add(collectWithin);
    return o;
  }

  Future<Order> collect(String user, int id, String code) async {
    final o = await _own(user, id);
    if (o.state != OrderState.paid) throw Rejected(409, 'Nicht zur Abholung bereit.');
    if (code != o.code) throw Rejected(403, 'Abholcode ist falsch.');
    o.state = OrderState.dispensing;
    var ok = false;
    try {
      ok = await link.dispense(o.machine, o.offer.id);
    } catch (_) {
      // Unklar, ob etwas herauskam: erstatten ist für den Käufer die sichere Seite.
    }
    if (ok) {
      o.state = OrderState.done;
      _addPoints(o.user, o.cents * pointsPerEuro ~/ 100);
    } else {
      await _refund(o);
    }
    return o;
  }

  Future<Order> cancel(String user, int id) async {
    final o = await _own(user, id);
    if (o.state == OrderState.paid) {
      await _refund(o);
    } else if (o.state == OrderState.reserved) {
      o.state = OrderState.cancelled;
      _addPoints(o.user, o.usedPoints);
    } else {
      throw Rejected(409, 'Kann nicht mehr storniert werden.');
    }
    return o;
  }
}
