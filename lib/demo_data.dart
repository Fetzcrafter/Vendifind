import 'package:latlong2/latlong.dart';

import 'models.dart';

const defaultCenter = LatLng(52.5200, 13.4050);

/// Frei erfundene Beispielautomaten rund um [c]. Sie existieren nicht.
List<Machine> demoMachines(LatLng c) {
  LatLng at(double dLat, double dLon) => LatLng(c.latitude + dLat, c.longitude + dLon);
  return [
    Machine(
      id: 'demo-1',
      name: 'Beispiel: Snackautomat Marktplatz',
      category: Category.snack,
      position: at(0.0022, 0.0015),
      source: Source.demo,
      openingHours: '24/7',
      verified: true,
      payments: const ['Bargeld', 'Karte', 'Handy'],
      products: [
        Product('Schokoriegel', 1.50, fromOperator: true),
        Product('Chips', 2.00, up: 8, down: 1),
        Product('Wasser 0,5 l', 1.80, up: 2, down: 3),
      ],
    ),
    Machine(
      id: 'demo-2',
      name: 'Beispiel: Getränkeautomat Stadtpark',
      category: Category.drinks,
      position: at(-0.0041, 0.0062),
      source: Source.demo,
      openingHours: '06:00-22:00',
      payments: const ['Bargeld'],
      products: [Product('Cola 0,33 l', 1.70, up: 4)],
    ),
    Machine(
      id: 'demo-3',
      name: 'Beispiel: Eierautomat Hofladen',
      category: Category.food,
      position: at(0.0150, -0.0230),
      source: Source.demo,
      openingHours: '24/7',
      payments: const ['Bargeld'],
      products: [Product('10 Eier', 3.50, up: 5)],
    ),
    Machine(
      id: 'demo-4',
      name: 'Beispiel: Automatenkiosk Bahnhof',
      category: Category.kiosk,
      position: at(-0.0018, -0.0047),
      source: Source.demo,
      openingHours: '24/7',
      verified: true,
      payments: const ['Karte', 'Handy'],
    ),
    Machine(
      id: 'demo-5',
      name: 'Beispiel: Zigarettenautomat Ecke',
      category: Category.tobacco,
      position: at(0.0009, -0.0031),
      source: Source.demo,
      openingHours: '24/7',
      payments: const ['Karte'],
    ),
    Machine(
      id: 'demo-6',
      name: 'Beispiel: Vape-Automat Passage',
      category: Category.vape,
      position: at(-0.0032, 0.0008),
      source: Source.demo,
      openingHours: '10:00-20:00',
      payments: const ['Karte'],
    ),
    Machine(
      id: 'demo-7',
      name: 'Beispiel: Geldautomat Filiale',
      category: Category.atm,
      position: at(0.0035, -0.0012),
      source: Source.demo,
      openingHours: '24/7',
    ),
    Machine(
      id: 'demo-8',
      name: 'Beispiel: Universalautomat Campus',
      category: Category.universal,
      position: at(0.0061, 0.0044),
      source: Source.demo,
      payments: const ['Bargeld', 'Karte'],
    ),
  ];
}
