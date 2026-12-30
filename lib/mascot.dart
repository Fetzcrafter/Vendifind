/// Vendi, das Maskottchen: ein kleiner Automat mit Gesicht. Selbst gezeichnet,
/// damit nichts nachgeladen werden muss und keine fremden Bildrechte nötig sind.
library;

import 'dart:math';

import 'package:flutter/material.dart';

import 'design.dart';

enum Mood { happy, wave, think, sleep }

class Vendi extends StatefulWidget {
  const Vendi({super.key, this.size = 96, this.mood = Mood.happy});

  final double size;
  final Mood mood;

  @override
  State<Vendi> createState() => _VendiState();
}

class _VendiState extends State<Vendi> with SingleTickerProviderStateMixin {
  late final _time = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) {
      _time
        ..stop()
        ..value = 0;
    } else if (!_time.isAnimating) {
      _time.repeat();
    }
    return Semantics(
      label: 'Vendi, das Maskottchen',
      image: true,
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.size, widget.size * 1.15),
          painter: _VendiPainter(_time, widget.mood),
        ),
      ),
    );
  }
}

class _VendiPainter extends CustomPainter {
  _VendiPainter(this.time, this.mood) : super(repaint: time);

  final Animation<double> time;
  final Mood mood;

  static const _dark = Color(0xFF10231D);
  static const _deep = Color(0xFF1F9D78);

  @override
  void paint(Canvas canvas, Size size) {
    // Alles in einem 100 × 115 großen Raster zeichnen.
    canvas.scale(size.width / 100);
    final t = time.value;
    final bob = sin(t * 2 * pi * 2) * 1.8;

    canvas.drawOval(
        Rect.fromCenter(center: const Offset(50, 110), width: 56 - bob * 2, height: 7),
        Paint()..color = Colors.black.withValues(alpha: 0.22));
    canvas.translate(0, bob);

    final foot = Paint()..color = _deep;
    for (final x in [33.0, 57.0]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, 96, 10, 11), const Radius.circular(5)), foot);
    }

    final arm = Paint()
      ..color = _deep
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    canvas.drawPath(
        Path()
          ..moveTo(19, 62)
          ..quadraticBezierTo(7, 68, 9, 80),
        arm);
    final swing = mood == Mood.wave ? sin(t * 2 * pi * 4) * 6 : 0.0;
    canvas.drawPath(
        mood == Mood.wave
            ? (Path()
              ..moveTo(81, 60)
              ..quadraticBezierTo(95, 54, 91 + swing, 37))
            : (Path()
              ..moveTo(81, 62)
              ..quadraticBezierTo(93, 68, 91, 80)),
        arm);

    final body = RRect.fromRectAndRadius(const Rect.fromLTWH(17, 14, 66, 86), const Radius.circular(22));
    canvas.drawRRect(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF86F5D0), mint, Color(0xFF2FBF93)],
          ).createShader(body.outerRect));

    // Antenne mit leuchtendem Punkt.
    canvas.drawLine(const Offset(50, 14), const Offset(50, 6),
        Paint()
          ..color = _deep
          ..strokeWidth = 3);
    final pulse = (sin(t * 2 * pi * 2) + 1) / 2;
    canvas.drawCircle(
        const Offset(50, 5),
        5 + pulse * 3,
        Paint()
          ..color = const Color(0xFFFFD66B).withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawCircle(const Offset(50, 5), 4, Paint()..color = const Color(0xFFFFD66B));

    // Schaufenster mit Gesicht.
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(24, 23, 52, 46), const Radius.circular(15)),
        Paint()..color = const Color(0xFFF4FFFB));
    final ink = Paint()..color = _dark;
    final line = Paint()
      ..color = _dark
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3;
    final blink = mood == Mood.sleep || (t > 0.90 && t < 0.94);
    final look = mood == Mood.think ? const Offset(2, -3) : Offset.zero;
    for (final x in [39.0, 61.0]) {
      final eye = Offset(x, 42) + look;
      if (blink) {
        canvas.drawArc(Rect.fromCircle(center: eye, radius: 5), 0.2, pi - 0.4, false, line);
      } else {
        canvas.drawOval(Rect.fromCenter(center: eye, width: 10, height: 13), ink);
        canvas.drawCircle(eye + const Offset(2, -3), 2.2, Paint()..color = Colors.white);
      }
    }
    final cheek = Paint()..color = const Color(0xFFFF8FA8).withValues(alpha: 0.65);
    canvas.drawOval(const Rect.fromLTWH(27, 50, 9, 6), cheek);
    canvas.drawOval(const Rect.fromLTWH(64, 50, 9, 6), cheek);
    switch (mood) {
      case Mood.think:
        canvas.drawLine(const Offset(46, 60), const Offset(55, 58), line);
      case Mood.sleep:
        canvas.drawCircle(const Offset(50, 59), 3, line);
      case Mood.happy || Mood.wave:
        canvas.drawPath(
            Path()
              ..moveTo(42, 55)
              ..quadraticBezierTo(50, 66, 58, 55)
              ..close(),
            ink);
    }

    // Münzschlitz, Knöpfe, Ausgabefach.
    for (final (x, color) in [
      (28.0, const Color(0xFFFF8FA8)),
      (38.0, const Color(0xFFFFD66B)),
      (48.0, const Color(0xFF6CC4F5)),
    ]) {
      canvas.drawCircle(Offset(x, 77), 3.4, Paint()..color = color);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(66, 73, 6, 10), const Radius.circular(3)), ink);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(29, 85, 42, 9), const Radius.circular(4)), ink);
  }

  @override
  bool shouldRepaint(_VendiPainter old) => old.mood != mood;
}

/// Vendi mit Sprechblase daneben.
class VendiSays extends StatelessWidget {
  const VendiSays(this.text, {super.key, this.mood = Mood.happy, this.size = 64});

  final String text;
  final Mood mood;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Vendi(size: size, mood: mood),
        const SizedBox(width: 10),
        Expanded(
          child: DropIn(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.secondaryContainer,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                  bottomLeft: Radius.circular(4),
                ),
              ),
              child: Text(text, style: TextStyle(color: scheme.onSecondaryContainer)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Für leere Listen: großer Vendi, kurzer Hinweis, optional ein Knopf.
class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.title, required this.text, this.mood = Mood.think, this.action});

  final String title;
  final String text;
  final Mood mood;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
        child: Column(
          children: [
            Vendi(size: 120, mood: mood),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 14), action!],
          ],
        ),
      );
}
