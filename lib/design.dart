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

/// Ladeanimation: Ein Produkt fällt im Automaten ins Ausgabefach.
class VendLoader extends StatefulWidget {
  const VendLoader({super.key, this.size = 48, this.label});

  final double size;
  final String? label;

  @override
  State<VendLoader> createState() => _VendLoaderState();
}

class _VendLoaderState extends State<VendLoader> with SingleTickerProviderStateMixin {
  late final _fall =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      _fall
        ..stop()
        ..value = 0.6;
    } else if (!_fall.isAnimating) {
      _fall.repeat();
    }
    return Semantics(
      label: widget.label ?? 'Lädt',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
              size: Size(widget.size * 0.8, widget.size),
              painter: _LoaderPainter(_fall, Theme.of(context).colorScheme.primary)),
          if (widget.label != null)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text(widget.label!)),
        ],
      ),
    );
  }
}

class _LoaderPainter extends CustomPainter {
  _LoaderPainter(this.fall, this.color) : super(repaint: fall);

  final Animation<double> fall;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = color;
    canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(w * 0.22)), line);
    canvas.drawLine(Offset(w * 0.25, h * 0.78), Offset(w * 0.75, h * 0.78), line);
    final y = h * (0.2 + 0.46 * Curves.bounceOut.transform(fall.value));
    canvas.drawCircle(Offset(w / 2, y), w * 0.16, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LoaderPainter old) => old.color != color || old.fall != fall;
}

/// Schmaler Balken, der weich ein- und ausklappt, solange etwas läuft.
class LoadingBar extends StatelessWidget {
  const LoadingBar({super.key, required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: MediaQuery.of(context).disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 200),
        child: busy
            ? const LinearProgressIndicator(minHeight: 4, semanticsLabel: 'Lädt')
            : const SizedBox(width: double.infinity),
      );
}

/// Zeigt beim Laden eines Bildes den Fortschritt.
Widget imageProgress(BuildContext context, Widget child, ImageChunkEvent? progress) {
  if (progress == null) return child;
  final total = progress.expectedTotalBytes;
  return SizedBox(
    width: 140,
    height: 140,
    child: Center(
      child: CircularProgressIndicator(
          value: total == null ? null : progress.cumulativeBytesLoaded / total),
    ),
  );
}
