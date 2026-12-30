/// Gezeichnete Symbolbilder, wo es keine echten Fotos gibt. Bewusst ohne Marken.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import 'design.dart';
import 'models.dart';

enum ArtKind {
  bottle, can, coffee, milk, chocolate, chips, sweets, iceCream, bread, egg, sausage, honey,
  fruit, money, box, vape, gift, other
}

/// Rät anhand des Namens, was gezeichnet werden soll. Die Reihenfolge zählt.
ArtKind artFor(String name) {
  const words = {
    ArtKind.coffee: r'kaffee|coffee|cappuccino|espresso|kakao',
    ArtKind.can: r'dose|cola|limo|energy|eistee',
    ArtKind.bottle: r'wasser|saft|schorle|getränk|flasche|bier|tee',
    ArtKind.milk: r'milch|joghurt|quark',
    ArtKind.chocolate: r'schoko|riegel',
    ArtKind.chips: r'chips|flips|nüsse|cracker',
    ArtKind.sweets: r'gummi|bonbon|kaugummi|süß|keks|waffel',
    ArtKind.iceCream: r'\beis\b|eiscreme',
    ArtKind.bread: r'brot|brötchen|sandwich|wrap|kuchen|pizza',
    ArtKind.egg: r'\beier\b|\bei\b',
    ArtKind.sausage: r'wurst|fleisch|grill|steak',
    ArtKind.honey: r'honig|marmelade',
    ArtKind.fruit: r'apfel|obst|erdbeer|gemüse|kartoffel',
    ArtKind.vape: r'vape|liquid',
    ArtKind.box: r'zigarett|tabak|filter|blättchen',
    ArtKind.money: r'geld|euro|bargeld',
  };
  final lower = name.toLowerCase();
  for (final entry in words.entries) {
    if (RegExp(entry.value).hasMatch(lower)) return entry.key;
  }
  return ArtKind.other;
}

ArtKind artForCategory(Category c) => switch (c) {
      Category.snack => ArtKind.chips,
      Category.drinks => ArtKind.bottle,
      Category.food => ArtKind.egg,
      Category.kiosk => ArtKind.sweets,
      Category.shop => ArtKind.bread,
      Category.tobacco => ArtKind.box,
      Category.vape => ArtKind.vape,
      Category.atm => ArtKind.money,
      Category.universal => ArtKind.other,
    };

/// Farbige Kachel mit Zeichnung. Ist als Symbolbild beschriftet, damit niemand
/// sie für das echte Produkt hält.
class ProductArt extends StatelessWidget {
  const ProductArt(this.kind, {super.key, this.size = 52});

  final ArtKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Symbolbild',
        child: CustomPaint(size: Size.square(size), painter: _ArtPainter(kind)),
      );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.kind);

  final ArtKind kind;

  static const _colors = {
    ArtKind.bottle: Color(0xFF6CC4F5),
    ArtKind.can: Color(0xFFFF7A7A),
    ArtKind.coffee: Color(0xFFD9A98B),
    ArtKind.milk: Color(0xFFBFD9FF),
    ArtKind.chocolate: Color(0xFFC4A7F2),
    ArtKind.chips: Color(0xFFF5B544),
    ArtKind.sweets: Color(0xFFF29BC1),
    ArtKind.iceCream: Color(0xFFFFB3C7),
    ArtKind.bread: Color(0xFFE9B872),
    ArtKind.egg: Color(0xFFF2E38B),
    ArtKind.sausage: Color(0xFFE88F7A),
    ArtKind.honey: Color(0xFFFFC94D),
    ArtKind.fruit: Color(0xFF7FD99A),
    ArtKind.money: Color(0xFF7FD99A),
    ArtKind.box: Color(0xFFB9BCC6),
    ArtKind.vape: Color(0xFFB7A6E8),
    ArtKind.gift: mint,
    ArtKind.other: Color(0xFF8FE3D9),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    final color = _colors[kind]!;
    const tile = Rect.fromLTWH(0, 0, 100, 100);
    canvas.drawRRect(
        RRect.fromRectAndRadius(tile, const Radius.circular(26)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0.18)],
          ).createShader(tile));
    canvas.drawOval(const Rect.fromLTWH(24, 82, 52, 8),
        Paint()..color = Colors.black.withValues(alpha: 0.18));

    Paint fill(Color c) => Paint()..color = c;
    void box(double x, double y, double w, double h, double r, Color c) => canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), fill(c));
    void dot(double x, double y, double r, Color c) => canvas.drawCircle(Offset(x, y), r, fill(c));
    void shape(List<Offset> points, Color c) =>
        canvas.drawPath(Path()..addPolygon(points, true), fill(c));
    const white = Color(0xFFFFFFFF);
    const ink = Color(0xFF232429);
    final deep = Color.lerp(color, ink, 0.3)!;

    switch (kind) {
      case ArtKind.bottle:
        box(43, 14, 14, 8, 2, ink);
        box(44, 20, 12, 14, 2, white);
        box(34, 30, 32, 56, 12, white);
        box(34, 48, 32, 22, 0, deep);
        dot(50, 59, 6, white);
      case ArtKind.can:
        box(32, 22, 36, 64, 8, deep);
        box(34, 19, 32, 7, 3, const Color(0xFFD7DAE0));
        box(32, 44, 36, 20, 0, white);
        dot(50, 54, 6, deep);
        box(38, 28, 4, 12, 2, white);
      case ArtKind.coffee:
        final steam = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = white;
        for (final x in [40.0, 56.0]) {
          canvas.drawPath(
              Path()
                ..moveTo(x, 34)
                ..cubicTo(x - 8, 26, x + 8, 22, x, 13),
              steam);
        }
        shape(const [Offset(30, 42), Offset(70, 42), Offset(64, 86), Offset(36, 86)], white);
        box(27, 40, 46, 8, 3, ink);
        box(34, 55, 32, 18, 3, deep);
      case ArtKind.milk:
        shape(const [Offset(32, 34), Offset(42, 18), Offset(58, 18), Offset(68, 34)], deep);
        box(32, 33, 36, 53, 4, white);
        box(32, 52, 36, 20, 0, const Color(0xFF6CA8F5));
        dot(50, 62, 6, white);
      case ArtKind.chocolate:
        box(28, 18, 44, 68, 6, const Color(0xFF7A4A2E));
        for (var y = 0; y < 2; y++) {
          for (var x = 0; x < 2; x++) {
            box(33 + x * 18, 23 + y * 16, 16, 13, 2, const Color(0xFF955C3A));
          }
        }
        box(28, 54, 44, 32, 6, deep);
        box(36, 64, 28, 8, 4, white);
      case ArtKind.chips:
        shape(const [
          Offset(28, 20), Offset(72, 20), Offset(68, 34), Offset(74, 70), Offset(70, 86),
          Offset(30, 86), Offset(26, 70), Offset(32, 34),
        ], deep);
        dot(50, 55, 15, const Color(0xFFFFE08A));
        dot(45, 50, 2.5, deep);
        dot(55, 58, 2.5, deep);
        box(30, 20, 40, 6, 0, white);
      case ArtKind.sweets:
        shape(const [Offset(14, 36), Offset(34, 52), Offset(14, 68)], deep);
        shape(const [Offset(86, 36), Offset(66, 52), Offset(86, 68)], deep);
        dot(50, 52, 23, white);
        for (final a in [0.0, 2.1, 4.2]) {
          canvas.drawArc(Rect.fromCircle(center: const Offset(50, 52), radius: 14), a, 1.1, false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 7
                ..color = deep);
        }
      case ArtKind.iceCream:
        shape(const [Offset(33, 50), Offset(67, 50), Offset(50, 90)], const Color(0xFFE2A458));
        dot(50, 42, 20, white);
        dot(50, 26, 15, deep);
        dot(55, 13, 5, const Color(0xFFE5484D));
      case ArtKind.bread:
        box(20, 36, 60, 46, 14, const Color(0xFFC98A45));
        box(24, 30, 52, 22, 11, const Color(0xFFE0A964));
        for (final x in [34.0, 50.0, 66.0]) {
          canvas.drawLine(Offset(x - 3, 37), Offset(x + 3, 46),
              Paint()
                ..strokeWidth = 4
                ..strokeCap = StrokeCap.round
                ..color = const Color(0xFFFFE0B0));
        }
      case ArtKind.egg:
        canvas.drawOval(const Rect.fromLTWH(20, 34, 36, 48), fill(white));
        canvas.drawOval(const Rect.fromLTWH(46, 26, 36, 48), fill(const Color(0xFFF2C9A0)));
        box(14, 68, 72, 20, 8, deep);
      case ArtKind.sausage:
        canvas.drawLine(const Offset(28, 70), const Offset(72, 32),
            Paint()
              ..strokeWidth = 24
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xFFB4533C));
        for (var i = 0; i < 3; i++) {
          canvas.drawLine(Offset(36.0 + i * 11, 55.0 - i * 9.5), Offset(42.0 + i * 11, 63.0 - i * 9.5),
              Paint()
                ..strokeWidth = 3
                ..color = const Color(0xFF7D3424));
        }
      case ArtKind.honey:
        box(32, 18, 36, 12, 4, ink);
        box(26, 28, 48, 58, 16, const Color(0xFFE79A12));
        box(32, 46, 36, 24, 6, white);
        dot(50, 58, 7, const Color(0xFFE79A12));
      case ArtKind.fruit:
        dot(40, 58, 22, const Color(0xFFE5484D));
        dot(60, 58, 22, const Color(0xFFE5484D));
        box(48, 22, 4, 18, 2, const Color(0xFF7A4A2E));
        canvas.drawOval(const Rect.fromLTWH(52, 22, 20, 11), fill(const Color(0xFF2F9E5B)));
        dot(36, 50, 5, white.withValues(alpha: 0.7));
      case ArtKind.money:
        box(16, 30, 68, 40, 6, const Color(0xFF2F9E5B));
        box(22, 36, 56, 28, 4, const Color(0xFF9FE6B8));
        dot(50, 50, 11, const Color(0xFF2F9E5B));
        dot(66, 70, 15, const Color(0xFFF5C542));
        dot(66, 70, 9, const Color(0xFFFFE08A));
      case ArtKind.box:
        box(32, 24, 36, 62, 5, white);
        box(32, 24, 36, 18, 5, deep);
        box(40, 56, 20, 6, 3, deep);
      case ArtKind.vape:
        box(40, 34, 20, 52, 9, ink);
        box(44, 20, 12, 16, 4, deep);
        dot(50, 62, 4, mint);
        dot(66, 22, 6, white.withValues(alpha: 0.6));
        dot(74, 14, 4, white.withValues(alpha: 0.4));
      case ArtKind.gift:
        box(22, 44, 56, 42, 5, const Color(0xFF2FBF93));
        box(18, 34, 64, 14, 4, const Color(0xFF4BE3B0));
        box(45, 34, 10, 52, 0, white);
        dot(41, 28, 8, white);
        dot(59, 28, 8, white);
        dot(50, 32, 5, const Color(0xFFFFD66B));
      case ArtKind.other:
        box(26, 30, 48, 56, 10, white);
        box(34, 20, 32, 14, 6, deep);
        for (var i = 0; i < 5; i++) {
          final a = -pi / 2 + i * 2 * pi / 5;
          dot(50 + cos(a) * 11, 59 + sin(a) * 11, 4, deep);
        }
        dot(50, 59, 5, deep);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.kind != kind;
}

/// Nachtszene für den Kopf eines Automatenprofils: Sterne, Lichtkegel, Automat
/// mit passenden Waren im Fenster. [lit] false = geschlossen oder gemeldet.
class MachineScene extends StatelessWidget {
  const MachineScene({super.key, required this.category, required this.lit, this.height = 170});

  final Category category;
  final bool lit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final color = category.color;
    final ware = artForCategory(category);
    return Semantics(
      label: 'Symbolbild ${category.label}',
      image: true,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: height,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Positioned.fill(child: CustomPaint(painter: _NightPainter(color, lit))),
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: DropIn(
                  child: Container(
                    width: height * 0.62,
                    height: height * 0.78,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: lit ? color : Color.lerp(color, const Color(0xFF55565C), 0.65),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        if (lit) BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 30),
                      ],
                    ),
                    child: Column(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B1C20),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: FittedBox(
                              child: Column(
                                children: [
                                  Row(children: [ProductArt(ware), const SizedBox(width: 6), ProductArt(ware)]),
                                  const SizedBox(height: 6),
                                  Row(children: [ProductArt(ware), const SizedBox(width: 6), ProductArt(ware)]),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          height: 10,
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF121214),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NightPainter extends CustomPainter {
  _NightPainter(this.color, this.lit);

  final Color color;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;
    canvas.drawRect(
        all,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFF141A33), Color.lerp(const Color(0xFF1C1D2B), color, 0.28)!],
          ).createShader(all));
    // Fester Startwert: die Sterne stehen bei jedem Zeichnen gleich.
    final random = Random(7);
    for (var i = 0; i < 28; i++) {
      canvas.drawCircle(
          Offset(random.nextDouble() * size.width, random.nextDouble() * size.height * 0.6),
          random.nextDouble() * 1.4 + 0.4,
          Paint()..color = Colors.white.withValues(alpha: 0.35 + random.nextDouble() * 0.5));
    }
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.2), 13,
        Paint()..color = const Color(0xFFFFEFB8));
    canvas.drawCircle(Offset(size.width * 0.86 - 6, size.height * 0.2 - 4), 11,
        Paint()..color = const Color(0xFF171E38));
    canvas.drawRect(Rect.fromLTWH(0, size.height - 18, size.width, 18),
        Paint()..color = const Color(0xFF101115));
    if (lit) {
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(size.width / 2, size.height - 12), width: size.width * 0.6, height: 18),
          Paint()
            ..color = color.withValues(alpha: 0.4)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    }
  }

  @override
  bool shouldRepaint(_NightPainter old) => old.color != color || old.lit != lit;
}
