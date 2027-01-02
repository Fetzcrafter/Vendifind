/// Selbst gezeichnete Grafiken: Symbolbilder für Produkte und Automaten, Konfetti.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import 'models.dart';

const _ink = Color(0xFF121214);
const _white = Color(0xFFFFFFFF);

/// Dauerschleife, die bei reduzierten Animationen auf einem ruhigen Bild stehen bleibt.
class Loop extends StatefulWidget {
  const Loop({super.key, required this.builder, this.seconds = 4});

  final Widget Function(BuildContext context, Animation<double> t) builder;
  final int seconds;

  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _t
        ..stop()
        ..value = 0.25;
    } else if (!_t.isAnimating) {
      _t.repeat();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: widget.builder(context, _t));
}

enum ProductKind { bottle, cup, bar, bag, egg, milk, bread, coin, box }

ProductKind productKind(String name, Category category) {
  final n = name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);
  if (has(['kaffee', 'tee', 'kakao', 'cappuccino'])) return ProductKind.cup;
  if (has(['riegel', 'schoko'])) return ProductKind.bar;
  if (RegExp(r'\beier\b|\bei\b').hasMatch(n)) return ProductKind.egg;
  if (has(['milch', 'joghurt', 'quark'])) return ProductKind.milk;
  if (has(['brot', 'brötchen', 'sandwich', 'gebäck', 'kuchen'])) return ProductKind.bread;
  if (has(['wasser', 'cola', 'limo', 'saft', 'mate', 'getränk', 'drink'])) {
    return ProductKind.bottle;
  }
  if (has(['chips', 'gummi', 'nüsse', 'snack', 'tüte', 'popcorn'])) return ProductKind.bag;
  return switch (category) {
    Category.drinks => ProductKind.bottle,
    Category.snack => ProductKind.bag,
    Category.atm => ProductKind.coin,
    _ => ProductKind.box,
  };
}

Color _productColor(String name, Category category) => switch (productKind(name, category)) {
      ProductKind.bottle => const Color(0xFF6CC4F5),
      ProductKind.cup => const Color(0xFFD9A98B),
      ProductKind.bar => const Color(0xFFC4A7F2),
      ProductKind.bag => const Color(0xFFF5B544),
      ProductKind.egg => const Color(0xFFF2E38B),
      ProductKind.milk => const Color(0xFF9BB8FF),
      ProductKind.bread => const Color(0xFFE9B872),
      _ => category.color,
    };

/// Symbolbild für ein Produkt ohne echtes Foto.
class ProductArt extends StatelessWidget {
  const ProductArt({super.key, required this.name, required this.category, this.size = 48});

  final String name;
  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Symbolbild',
        child: CustomPaint(
            size: Size.square(size),
            painter: _ProductPainter(productKind(name, category), _productColor(name, category))),
      );
}

class _ProductPainter extends CustomPainter {
  _ProductPainter(this.kind, this.color);

  final ProductKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    canvas.drawCircle(const Offset(24, 24), 24, Paint()..color = color.withValues(alpha: 0.28));
    final fill = Paint()..color = color;
    final light = Paint()..color = _white.withValues(alpha: 0.85);
    final dark = Paint()..color = _ink.withValues(alpha: 0.75);
    void box(double l, double t, double w, double h, double r, Paint p) => canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r)), p);
    switch (kind) {
      case ProductKind.bottle:
        box(20, 7, 8, 6, 2, dark);
        box(17, 12, 14, 29, 6, fill);
        box(17, 22, 14, 9, 0, light);
      case ProductKind.cup:
        box(14, 18, 20, 21, 5, fill);
        box(12, 15, 24, 5, 2, dark);
        box(14, 25, 20, 7, 0, light);
        final steam = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = color;
        for (final x in [20.0, 28.0]) {
          canvas.drawPath(
              Path()
                ..moveTo(x, 13)
                ..quadraticBezierTo(x + 3, 10, x, 7),
              steam);
        }
      case ProductKind.bar:
        box(14, 9, 20, 30, 3, Paint()..color = const Color(0xFF7A4A2E));
        for (var y = 12.0; y < 24; y += 6) {
          box(17, y, 6, 4, 1, dark);
          box(25, y, 6, 4, 1, dark);
        }
        box(13, 25, 22, 15, 3, fill);
        box(17, 30, 14, 4, 2, light);
      case ProductKind.bag:
        canvas.drawPath(
            Path()
              ..moveTo(14, 9)
              ..lineTo(34, 9)
              ..quadraticBezierTo(30, 24, 36, 39)
              ..lineTo(12, 39)
              ..quadraticBezierTo(18, 24, 14, 9),
            fill);
        canvas.drawCircle(const Offset(24, 24), 6, light);
      case ProductKind.egg:
        for (final o in const [Offset(17, 27), Offset(30, 24)]) {
          canvas.drawOval(Rect.fromCenter(center: o, width: 15, height: 20), light);
        }
        box(9, 33, 30, 8, 4, fill);
      case ProductKind.milk:
        canvas.drawPath(
            Path()
              ..moveTo(15, 18)
              ..lineTo(20, 10)
              ..lineTo(28, 10)
              ..lineTo(33, 18)
              ..close(),
            fill);
        box(15, 17, 18, 23, 2, light);
        box(15, 25, 18, 8, 0, fill);
      case ProductKind.bread:
        box(10, 18, 28, 19, 10, Paint()..color = const Color(0xFFD9A35B));
        for (final x in [17.0, 24.0, 31.0]) {
          canvas.drawLine(
              Offset(x + 2, 21),
              Offset(x - 2, 29),
              Paint()
                ..strokeWidth = 2.5
                ..strokeCap = StrokeCap.round
                ..color = const Color(0xFF8A5A2B));
        }
      case ProductKind.coin:
        canvas.drawCircle(const Offset(24, 24), 14, fill);
        canvas.drawCircle(const Offset(24, 24), 10, light);
        canvas.drawCircle(const Offset(24, 24), 5, fill);
      case ProductKind.box:
        box(12, 14, 24, 24, 4, fill);
        box(21, 14, 6, 24, 0, light);
        box(12, 20, 24, 3, 0, dark);
    }
  }

  @override
  bool shouldRepaint(_ProductPainter old) => old.kind != kind || old.color != color;
}

/// Nächtliche Straßenszene mit Automat als Symbolbild.
class MachineScene extends StatelessWidget {
  const MachineScene({super.key, required this.category, this.open, this.height = 170});

  final Category category;
  final bool? open;
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Symbolbild: ${category.label}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            height: height,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Loop(
                  builder: (context, t) =>
                      CustomPaint(painter: _ScenePainter(t, category.color, open != false)),
                ),
                const Positioned(
                  right: 12,
                  bottom: 6,
                  child: Text('Symbolbild', style: TextStyle(color: Colors.white54, fontSize: 11)),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.t, this.color, this.lit) : super(repaint: t);

  final Animation<double> t;
  final Color color;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, wave = sin(t.value * 2 * pi);
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF151A33), Color(0xFF2B2448)])
              .createShader(Offset.zero & size));
    // Sterne funkeln versetzt, immer an denselben Stellen.
    final random = Random(7);
    for (var i = 0; i < 28; i++) {
      final alpha = 0.35 + 0.35 * sin(t.value * 2 * pi + i);
      canvas.drawCircle(Offset(random.nextDouble() * w, random.nextDouble() * h * 0.55), 1.4,
          Paint()..color = _white.withValues(alpha: alpha.clamp(0, 1)));
    }
    canvas.drawCircle(Offset(w * 0.85, h * 0.22), 14, Paint()..color = const Color(0xFFF4EBC1));
    canvas.drawCircle(Offset(w * 0.85 - 7, h * 0.22 - 5), 12, Paint()..color = const Color(0xFF1B1D39));
    canvas.drawRect(
        Rect.fromLTWH(0, h * 0.84, w, h * 0.16), Paint()..color = const Color(0xFF2A2B36));

    final mw = h * 0.46, mh = h * 0.68;
    final body = Rect.fromLTWH(w / 2 - mw / 2, h * 0.84 - mh, mw, mh);
    if (lit) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(w / 2, h * 0.86), width: mw * (2.4 + 0.2 * wave), height: 18),
          Paint()
            ..color = color.withValues(alpha: 0.45)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      canvas.drawRRect(
          RRect.fromRectAndRadius(body.inflate(5 + 2 * wave), const Radius.circular(16)),
          Paint()
            ..color = color.withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    }
    canvas.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(12)),
        Paint()..color = lit ? color : Color.lerp(color, Colors.grey.shade800, 0.65)!);
    final window = Rect.fromLTWH(body.left + 8, body.top + 8, mw * 0.62, mh * 0.66);
    canvas.drawRRect(RRect.fromRectAndRadius(window, const Radius.circular(6)),
        Paint()..color = _white.withValues(alpha: lit ? 0.88 : 0.3));
    const goods = [Color(0xFFF5B544), Color(0xFF6CC4F5), Color(0xFFF29BC1), Color(0xFF7FD99A)];
    for (var row = 0; row < 3; row++) {
      final y = window.top + window.height * (row + 1) / 3 - 4;
      for (var col = 0; col < 3; col++) {
        final x = window.left + window.width * (col + 0.5) / 3;
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset(x, y - 6), width: 9, height: 13),
                const Radius.circular(3)),
            Paint()..color = goods[(row + col) % goods.length]);
      }
      canvas.drawLine(Offset(window.left, y + 2), Offset(window.right, y + 2),
          Paint()..color = _ink.withValues(alpha: 0.35));
    }
    // Tasten und Ausgabefach
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(body.right - 9, body.top + 16 + i * 11), 3.5, Paint()..color = _ink);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(body.left + 8, body.bottom - 18, mw * 0.62, 10),
            const Radius.circular(4)),
        Paint()..color = _ink);
  }

  @override
  bool shouldRepaint(_ScenePainter old) => old.color != color || old.lit != lit || old.t != t;
}

/// Kurzer Konfettiregen über der ganzen App, als Dankeschön.
void celebrate(BuildContext context) {
  if (MediaQuery.of(context).disableAnimations) return;
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1400),
        onEnd: () => entry.remove(),
        builder: (_, t, __) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(t)),
      ),
    ),
  );
  overlay.insert(entry);
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(3);
    for (var i = 0; i < 90; i++) {
      final x = random.nextDouble() * size.width + sin(t * 8 + i) * 14;
      final y = -20 + t * size.height * (0.5 + random.nextDouble() * 0.7);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(t * 9 + i);
      canvas.drawRect(
          const Rect.fromLTWH(-4, -2, 8, 5),
          Paint()
            ..color = Category.values[i % Category.values.length].color
                .withValues(alpha: (1 - t * t).clamp(0, 1)));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
