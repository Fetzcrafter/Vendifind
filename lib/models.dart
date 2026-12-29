import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

enum Category {
  snack('Snack', Icons.cookie_outlined, Color(0xFFF5B544)),
  drinks('Getränke', Icons.local_drink_outlined, Color(0xFF6CC4F5)),
  food('Lebensmittel', Icons.egg_outlined, Color(0xFFF2E38B)),
  kiosk('Kiosk', Icons.storefront_outlined, Color(0xFFC4A7F2)),
  shop('Laden 24/7', Icons.local_convenience_store_outlined, Color(0xFF8FE3D9)),
  tobacco('Tabak 18+', Icons.smoking_rooms_outlined, Color(0xFFD9A98B), adult: true),
  vape('Vape 18+', Icons.air, Color(0xFFF29BC1), adult: true),
  atm('Geld', Icons.euro, Color(0xFF7FD99A)),
  universal('Universal', Icons.apps, Color(0xFFD0D0D4));

  const Category(this.label, this.icon, this.color, {this.adult = false});

  final String label;
  final IconData icon;
  final Color color;
  final bool adult;
}

enum Source { demo, osm, user }

class Product {
  Product(this.name, this.price, {this.fromOperator = false, this.up = 0, this.down = 0});

  final String name;
  final double price;
  final bool fromOperator;
  int up;
  int down;

  Map<String, dynamic> toJson() =>
      {'name': name, 'price': price, 'op': fromOperator, 'up': up, 'down': down};

  static Product fromJson(Map<String, dynamic> j) => Product(
        j['name'] as String,
        (j['price'] as num).toDouble(),
        fromOperator: j['op'] as bool? ?? false,
        up: j['up'] as int? ?? 0,
        down: j['down'] as int? ?? 0,
      );
}

class Machine {
  Machine({
    required this.id,
    required this.name,
    required this.category,
    required this.position,
    required this.source,
    this.description = '',
    this.openingHours,
    this.verified = false,
    this.payments = const [],
    List<Product>? products,
  }) : products = products ?? [];

  final String id;
  final String name;
  final Category category;
  final LatLng position;
  final Source source;
  final String description;

  /// "24/7", "HH:MM-HH:MM" (täglich) oder ein nicht ausgewerteter OSM-Text.
  final String? openingHours;
  final bool verified;
  final List<String> payments;
  final List<Product> products;

  /// null = unbekannt.
  bool? isOpen(DateTime now) => evaluateOpeningHours(openingHours, now);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'lat': position.latitude,
        'lon': position.longitude,
        'source': source.name,
        'description': description,
        'hours': openingHours,
        'verified': verified,
        'payments': payments,
        'products': products.map((p) => p.toJson()).toList(),
      };

  static Machine fromJson(Map<String, dynamic> j) => Machine(
        id: j['id'] as String,
        name: j['name'] as String,
        category: Category.values.byName(j['category'] as String),
        position: LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        source: Source.values.byName(j['source'] as String),
        description: j['description'] as String? ?? '',
        openingHours: j['hours'] as String?,
        verified: j['verified'] as bool? ?? false,
        payments: (j['payments'] as List? ?? []).cast<String>(),
        products: (j['products'] as List? ?? [])
            .map((p) => Product.fromJson(p as Map<String, dynamic>))
            .toList(),
      );
}

bool? evaluateOpeningHours(String? hours, DateTime now) {
  if (hours == null) return null;
  if (hours.trim() == '24/7') return true;
  final m = RegExp(r'^(\d{1,2}):(\d{2})-(\d{1,2}):(\d{2})$').firstMatch(hours.trim());
  if (m == null) return null;
  final from = int.parse(m[1]!) * 60 + int.parse(m[2]!);
  final to = int.parse(m[3]!) * 60 + int.parse(m[4]!);
  final t = now.hour * 60 + now.minute;
  return from <= to ? t >= from && t < to : t >= from || t < to;
}

/// Ordnet OpenStreetMap-Tags einer Kategorie zu. null = kein Automat für uns.
Category? categoryFromOsm(Map<String, dynamic> tags) {
  if (tags['amenity'] == 'atm') return Category.atm;
  final shop = tags['shop'];
  if (shop != null) {
    // Automatenkioske immer, andere Läden nur, wenn sie rund um die Uhr offen sind.
    if (shop == 'vending_machine') return Category.kiosk;
    if ((tags['opening_hours'] as String?)?.trim() != '24/7') return null;
    return shop == 'kiosk' ? Category.kiosk : Category.shop;
  }
  if (tags['amenity'] != 'vending_machine') return null;
  final kinds = (tags['vending'] as String? ?? '').split(';').map((s) => s.trim()).toSet();
  bool any(List<String> values) => values.any(kinds.contains);
  if (any(['cigarettes', 'tobacco'])) return Category.tobacco;
  if (any(['e_cigarettes', 'e-cigarettes', 'vapes'])) return Category.vape;
  if (any(['drinks', 'coffee', 'water'])) return Category.drinks;
  if (any(['sweets', 'chocolate', 'ice_cream', 'chewing_gums'])) return Category.snack;
  if (any(['food', 'eggs', 'milk', 'meat', 'sausages', 'bread', 'potatoes', 'cheese', 'honey'])) {
    return Category.food;
  }
  // Parkscheine, Fahrkarten usw. sind keine Verkaufsautomaten im Sinne der App.
  if (any(['parking_tickets', 'public_transport_tickets', 'excrement_bags', 'parcel_pickup'])) {
    return null;
  }
  return Category.universal;
}
