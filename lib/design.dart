/// Das Erkennungsmerkmal von Vendifind: Geöffnete Automaten leuchten wie nachts an der
/// Straße, und Angaben fallen wie ein Produkt ins Ausgabefach.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import 'models.dart';

const mint = Color(0xFF4BE3B0);
const _ink = Color(0xFF121214);

/// Kleiner Automat: Gehäuse in Kategoriefarbe, Schaufenster, Ausgabefach.
/// [open] true leuchtet, false ist abgedunkelt, null ist unbekannt.
class MachinePin extends StatelessWidget {
  const MachinePin(
      {super.key, required this.category, this.open, this.selected = false, this.glow});

  final Category category;
  final bool? open;
  final bool selected;

  /// Gemeinsamer Takt für das Atmen des Leuchtens; ohne ihn leuchtet es ruhig.
  final Animation<double>? glow;

  @override
  Widget build(BuildContext context) {
    final color = open == false
        ? Color.lerp(category.color, const Color(0xFF5A5B60), 0.65)!
        : category.color;
    return CustomPaint(
      painter: _PinPainter(color, open == true, selected, glow),
      child: SizedBox(
        width: 36,
        height: 44,
        child: Align(
          alignment: const Alignment(0, -0.4),
          child: Icon(category.icon, size: 18, color: open == false ? Colors.white70 : _ink),
        ),
      ),
    );
  }
}

class _PinPainter extends CustomPainter {
  _PinPainter(this.color, this.lit, this.selected, this.glow) : super(repaint: glow);

  final Color color;
  final bool lit;
  final bool selected;
  final Animation<double>? glow;

  @override
  void paint(Canvas canvas, Size size) {
    final body = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9));
    if (lit) {
      final t = glow?.value ?? 0.5;
      canvas.drawRRect(
          body.inflate(2 + 3 * t),
          Paint()
            ..color = color.withValues(alpha: 0.35 + 0.35 * t)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    }
    canvas.drawRRect(body, Paint()..color = color);
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(5, 4, size.width - 10, size.height * 0.6),
            const Radius.circular(5)),
        Paint()..color = Colors.white.withValues(alpha: lit ? 0.75 : 0.35));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(8, size.height - 10, size.width - 16, 5),
            const Radius.circular(3)),
        Paint()..color = _ink);
    canvas.drawRRect(
        body,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 3 : 1
          ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_PinPainter old) =>
      old.color != color || old.lit != lit || old.selected != selected || old.glow != glow;
}

/// Gruppe von Automaten: der Ring zeigt in Farben, was darin steckt.
class ClusterRing extends StatelessWidget {
  const ClusterRing({super.key, required this.machines});

  final List<Machine> machines;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _RingPainter([
          for (final c in Category.values)
            (c.color, machines.where((m) => m.category == c).length)
        ]),
        child: Center(
          child: Text('${machines.length}',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.parts);

  final List<(Color, int)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 3;
    canvas.drawCircle(center, radius, Paint()..color = _ink);
    final total = parts.fold(0, (sum, p) => sum + p.$2);
    var start = -pi / 2;
    for (final (color, count) in parts) {
      if (count == 0) continue;
      final sweep = 2 * pi * count / total;
      canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          start,
          sweep,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}

/// Fällt von oben ins Fach und federt kurz nach. Ohne Animationen sofort da.
class DropIn extends StatelessWidget {
  const DropIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: min(1, t * 2),
        child: Transform.translate(
          offset: Offset(0, -28 * (1 - Curves.bounceOut.transform(t))),
          child: child,
        ),
      ),
    );
  }
}
