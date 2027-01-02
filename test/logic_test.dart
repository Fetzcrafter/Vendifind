import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vendifind/art.dart';
import 'package:vendifind/demo_data.dart';
import 'package:vendifind/freshness.dart';
import 'package:vendifind/main.dart';
import 'package:vendifind/models.dart';
import 'package:vendifind/screens/detail_screen.dart';
import 'package:vendifind/screens/map_screen.dart';
import 'package:vendifind/screens/vision_screen.dart';
import 'package:vendifind/services.dart';
import 'package:vendifind/state.dart';

void main() {
  test('Öffnungszeiten, auch über Mitternacht', () {
    final night = DateTime(2026, 1, 1, 23, 30);
    final noon = DateTime(2026, 1, 1, 12);
    expect(evaluateOpeningHours('24/7', noon), true);
    expect(evaluateOpeningHours('06:00-22:00', night), false);
    expect(evaluateOpeningHours('22:00-04:00', night), true);
    expect(evaluateOpeningHours('22:00-04:00', noon), false);
    expect(evaluateOpeningHours('Mo-Fr 08:00-18:00', noon), isNull);
    expect(evaluateOpeningHours(null, noon), isNull);
  });

  test('18+-Automaten sind ohne Bestätigung ausgeblendet', () {
    final machines = demoMachines(defaultCenter);
    final hidden = applyFilter(machines, Filter(),
        reference: defaultCenter, now: DateTime(2026), adult: false);
    final shown = applyFilter(machines, Filter(),
        reference: defaultCenter, now: DateTime(2026), adult: true);
    expect(hidden.any((m) => m.category.adult), false);
    expect(shown.length, machines.length);
  });

  test('Filter nach Kategorie und Umkreis', () {
    final filter = Filter()
      ..categories = {Category.food}
      ..radiusKm = 1;
    expect(
        applyFilter(demoMachines(defaultCenter), filter,
            reference: defaultCenter, now: DateTime(2026), adult: true),
        isEmpty);
  });

  test('OSM-Daten werden zugeordnet, Parkautomaten ignoriert', () {
    final list = parseOsm({
      'elements': [
        {'id': 1, 'lat': 50.0, 'lon': 8.0, 'tags': {'amenity': 'vending_machine', 'vending': 'cigarettes'}},
        {'id': 2, 'lat': 50.0, 'lon': 8.0, 'tags': {'amenity': 'atm'}},
        {'id': 3, 'lat': 50.0, 'lon': 8.0, 'tags': {'amenity': 'vending_machine', 'vending': 'parking_tickets'}},
      ]
    });
    expect(list.map((m) => m.category), [Category.tobacco, Category.atm]);
  });

  test('Preise: Komma erlaubt, Unsinn abgelehnt', () {
    expect(parsePrice('1,50'), 1.5);
    expect(parsePrice('0'), isNull);
    expect(parsePrice('abc'), isNull);
    expect(parsePrice('NaN'), isNull);
  });

  test('Cluster fassen bei kleinem Zoom zusammen', () {
    final machines = demoMachines(defaultCenter);
    expect(clusterMachines(machines, 16).length, machines.length);
    expect(clusterMachines(machines, 8).length, lessThan(machines.length));
  });

  test('Dev-Schalter wirken nur mit gültigem Recht', () async {
    SharedPreferences.setMockInitialValues({'showDemo': true, 'demoVision': true});
    final state = AppState();
    await state.load();
    expect([state.showDemo, state.demoVision, state.devUnlocked], [false, false, false]);
    state.dev = DevSession('', '', {'test'}, null);
    expect([state.showDemo, state.demoVision, state.devUnlocked], [true, false, true]);
    state.dev = DevSession('', '', {'test'}, DateTime(2000));
    expect([state.showDemo, state.devUnlocked], [false, false]);
  });

  test('24/7-Läden und Automatenkioske aus OpenStreetMap', () {
    final list = parseOsm({
      'elements': [
        {'type': 'way', 'id': 7, 'center': {'lat': 50.0, 'lon': 8.0}, 'tags': {'shop': 'convenience', 'opening_hours': '24/7', 'name': 'Nachtmarkt'}},
        {'type': 'node', 'id': 8, 'lat': 50.0, 'lon': 8.0, 'tags': {'shop': 'kiosk', 'opening_hours': '24/7'}},
        {'type': 'node', 'id': 9, 'lat': 50.0, 'lon': 8.0, 'tags': {'shop': 'vending_machine'}},
        {'type': 'node', 'id': 10, 'lat': 50.0, 'lon': 8.0, 'tags': {'shop': 'kiosk', 'opening_hours': '08:00-18:00'}},
      ]
    });
    expect(list.map((m) => m.category), [Category.shop, Category.kiosk, Category.kiosk]);
    expect(list.first.id, 'osm-way-7');
    expect(list.first.name, 'Nachtmarkt');
  });

  test('Geladene Gebiete werden gemerkt und veralten', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.load();
    final now = DateTime(2026, 1, 1);
    final cells = osmCells(50.01, 8.01, 50.09, 8.09);
    expect(state.staleCells(cells, now), cells);
    state.storeOsm([], cells: cells, near: defaultCenter, now: now);
    expect(state.staleCells(cells, now), isEmpty);
    expect(state.staleCells(cells, now.add(const Duration(days: 8))), cells);
    final (south, west, north, east) = osmBounds(cells);
    expect(south <= 50.01 && west <= 8.01 && north >= 50.09 && east >= 8.09, true);
  });

  test('Vision-Demo: Allergene schließen aus, Ernährungsweise wird beachtet', () {
    final snack = demoOffers.first;
    expect(matchOffer(snack, Diet.any, {'Milch'}), Match.blocked);
    expect(matchOffer(snack, Diet.vegetarian, {}), Match.fits);
    expect(matchOffer(snack, Diet.vegan, {}), Match.other);
  });

  testWidgets('Vision-Demo: Stempeln und gesperrtes Paket', (tester) async {
    tester.view.physicalSize = const Size(1200, 4000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: VisionScreen()));
    await tester.tap(find.widgetWithText(FilterChip, 'Milch'));
    await tester.pump();
    expect(find.textContaining('Nicht geeignet'), findsNWidgets(2));
    await tester.tap(find.text('Kauf simulieren'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('1 von 10'), findsOneWidget);
  });

  test('Lohnt sich der Weg: Meldung vor Bestätigung, Altes als veraltet', () {
    final now = DateTime(2026, 6, 30);
    int before(int days) => now.subtract(Duration(days: days)).millisecondsSinceEpoch;
    expect(judge({}, now).$1, Freshness.unknown);
    expect(judge({'confirmations': {'last': before(2)}}, now).$2, 'Zuletzt bestätigt vor 2 Tagen.');
    expect(judge({'confirmations': {'last': before(40)}}, now).$1, Freshness.old);
    final problem = judge({
      'status': {'count': 1, 'kind': 'broken', 'at': before(1)},
      'confirmations': {'last': before(2)},
    }, now);
    expect(problem, (Freshness.problem, '1 Person meldet: defekt (vor 1 Tag).'));
  });

  testWidgets('App startet und die vier Reiter sind erreichbar', (tester) async {
    SharedPreferences.setMockInitialValues({'autoLoad': false, 'introSeen': true});
    final state = AppState();
    await state.load();
    await tester.pumpWidget(AppScope(state: state, child: const VendifindApp()));
    await tester.pump();
    for (final label in ['Suche', 'Favoriten', 'Profil']) {
      await tester.tap(find.widgetWithText(NavigationDestination, label));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.text('Testversion'), findsOneWidget);
  });

  test('Symbolbild passt zum Produktnamen', () {
    expect(productKind('Wasser 0,5 l', Category.snack), ProductKind.bottle);
    expect(productKind('10 Eier', Category.food), ProductKind.egg);
    expect(productKind('Schokoriegel', Category.snack), ProductKind.bar);
    expect(productKind('Irgendwas', Category.atm), ProductKind.coin);
  });

  testWidgets('Vendi führt beim ersten Start ein und hilft danach', (tester) async {
    SharedPreferences.setMockInitialValues({'autoLoad': false});
    final state = AppState();
    await state.load();
    await tester.pumpWidget(AppScope(state: state, child: const VendifindApp()));
    await tester.pump();
    expect(find.text('Hallo, ich bin Vendi!'), findsOneWidget);
    await tester.tap(find.text('Überspringen'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(state.introSeen, true);
    await tester.tap(find.widgetWithText(NavigationDestination, 'Favoriten'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byTooltip('Vendi fragen').hitTestable());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Wie speichere ich einen Automaten?'), findsOneWidget);
  });
}
