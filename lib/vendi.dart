/// Vendi, das Maskottchen: führt ein, erklärt und hilft weiter. Die Antworten sind fest
/// hinterlegt; Vendi ist kein Chatbot und sendet nichts.
library;

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'art.dart';
import 'design.dart';
import 'models.dart';
import 'state.dart';

enum Mood { happy, wave, think, sleepy, sad }

/// Ein kleiner Automat mit Gesicht. Er wippt, blinzelt und winkt.
class Vendi extends StatelessWidget {
  const Vendi({super.key, this.size = 96, this.mood = Mood.happy});

  final double size;
  final Mood mood;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Vendi',
        image: true,
        child: Loop(
          seconds: 3,
          builder: (context, t) =>
              CustomPaint(size: Size.square(size), painter: _VendiPainter(t, mood)),
        ),
      );
}

class _VendiPainter extends CustomPainter {
  _VendiPainter(this.t, this.mood) : super(repaint: t);

  final Animation<double> t;
  final Mood mood;

  @override
  void paint(Canvas canvas, Size size) {
    const ink = Color(0xFF15231F);
    canvas.scale(size.width / 100);
    final wave = sin(t.value * 2 * pi);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(50, 95), width: 56 - 4 * wave, height: 7),
        Paint()..color = Colors.black.withValues(alpha: 0.25));
    final foot = Paint()..color = const Color(0xFF2FA681);
    for (final x in [33.0, 55.0]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(x, 82, 12, 11), const Radius.circular(5)), foot);
    }
    canvas.translate(0, mood == Mood.sleepy ? 1 : 2 * wave);

    final arm = Paint()
      ..color = const Color(0xFF2FA681)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(24, 54), const Offset(12, 66), arm);
    final hand = switch (mood) {
      Mood.wave => Offset(90 + 4 * sin(t.value * 6 * pi), 30),
      Mood.think => const Offset(66, 62),
      _ => const Offset(88, 66),
    };
    canvas.drawLine(const Offset(76, 54), hand, arm);

    canvas.drawLine(const Offset(50, 14), const Offset(50, 6), arm..strokeWidth = 3);
    canvas.drawCircle(const Offset(50, 6), 4,
        Paint()..color = mood == Mood.sad ? const Color(0xFFF29BC1) : const Color(0xFFF5B544));
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(22, 13, 56, 72), const Radius.circular(18)),
        Paint()..color = mint);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(28, 20, 44, 36), const Radius.circular(12)),
        Paint()..color = const Color(0xFFF4FFFB));

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = ink;
    final blink = mood == Mood.sleepy || (t.value > 0.92 && t.value < 0.96);
    final look = mood == Mood.think ? const Offset(2, -2) : Offset.zero;
    for (final x in [40.0, 60.0]) {
      if (blink) {
        canvas.drawLine(Offset(x - 4, 35), Offset(x + 4, 35), line);
      } else {
        canvas.drawCircle(Offset(x, 35) + look, 4.8, Paint()..color = ink);
        canvas.drawCircle(Offset(x + 1.6, 33.4) + look, 1.6, Paint()..color = Colors.white);
      }
    }
    for (final x in [33.0, 67.0]) {
      canvas.drawCircle(
          Offset(x, 43), 3.5, Paint()..color = const Color(0xFFF29BC1).withValues(alpha: 0.7));
    }
    final mouth = Path()..moveTo(44, 45);
    switch (mood) {
      case Mood.sad:
        mouth
          ..moveTo(44, 49)
          ..quadraticBezierTo(50, 43, 56, 49);
      case Mood.think || Mood.sleepy:
        mouth
          ..moveTo(46, 47)
          ..lineTo(54, 46);
      case Mood.happy || Mood.wave:
        mouth.quadraticBezierTo(50, 53, 56, 45);
    }
    canvas.drawPath(mouth, line);

    // Tasten und Ausgabefach
    var x = 36.0;
    for (final c in const [Color(0xFFF5B544), Color(0xFF6CC4F5), Color(0xFFF29BC1)]) {
      canvas.drawCircle(Offset(x, 64), 3.5, Paint()..color = c);
      x += 14;
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(34, 72, 32, 7), const Radius.circular(3.5)),
        Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_VendiPainter old) => old.mood != mood || old.t != t;
}

/// Leerer Zustand oder Fehler, erklärt von Vendi.
class VendiNote extends StatelessWidget {
  const VendiNote(this.text, {super.key, this.mood = Mood.think, this.action, this.size = 84});

  final String text;
  final Mood mood;
  final Widget? action;
  final double size;

  @override
  Widget build(BuildContext context) => DropIn(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Vendi(size: size, mood: mood),
              const SizedBox(height: 8),
              Text(text, textAlign: TextAlign.center),
              if (action != null) action!,
            ],
          ),
        ),
      );
}

typedef _Faq = (String, String);

const _faq = <String, List<_Faq>>{
  'map': [
    ('Warum leuchten manche Automaten?', 'Leuchtende Automaten haben gerade geöffnet. Abgedunkelte sind zu. Ohne Leuchten und ohne Abdunkeln kenne ich die Öffnungszeit nicht.'),
    ('Ich sehe keine Automaten.', 'Zoome näher heran und tippe auf „Neu laden“. Prüfe unter „Suche“, ob ein Filter gesetzt ist.'),
    ('Wie füge ich einen Automaten hinzu?', 'Tippe auf der Karte auf den Knopf mit Stecknadel und Plus und schiebe die Karte an die richtige Stelle.'),
  ],
  'search': [
    ('Wie finde ich nur offene Automaten?', 'Schalte „Nur jetzt geöffnet“ ein. Automaten mit unbekannter Zeit fallen dann heraus.'),
    ('Wie setze ich Filter zurück?', 'Unter den Filtern erscheint „Filter zurücksetzen“, sobald einer gesetzt ist.'),
  ],
  'favorites': [
    ('Wie speichere ich einen Automaten?', 'Öffne ihn und tippe oben auf das Herz.'),
  ],
  'detail': [
    ('Ich betreibe diesen Automaten.', 'Mit Server und Anmeldung kannst du unten auf „Das ist mein Automat“ tippen. Der Server-Inhaber prüft das.'),
    ('Sind die Bilder echt?', 'Alles mit „Symbolbild“ und die kleinen Produktzeichnungen sind gezeichnet. Echte Fotos stehen unter „Fotos“ und kommen von Nutzern.'),
    ('Wie teile ich Preise oder Fotos?', 'Verbinde unter „Profil“ einen Server und melde dich an. Dann erscheinen die Knöpfe zum Teilen.'),
    ('Ein Foto passt nicht.', 'Tippe auf das Foto und dann auf „Melden“. Gute Fotos kannst du mit Daumen hoch nach vorn bringen.'),
  ],
  'suggest': [
    ('Wer sieht meinen Vorschlag?', 'Ohne Server nur du. Mit Server und Anmeldung alle, die denselben Server nutzen.'),
  ],
  'profile': [
    ('Wie verbinde ich den Server?', '1. Server-App starten. 2. Beide Geräte ins selbe WLAN. 3. Unter „Server-Adresse“ die angezeigte Adresse mit Port eintragen, z. B. 192.168.0.5:8080.'),
    ('Wie melde ich mich an?', 'Erst den Server verbinden, dann „Anmelden oder registrieren“. Das Passwort braucht mindestens 10 Zeichen.'),
    ('Wie ruhiger wird die App?', 'Schalte „Animationen reduzieren“ ein. Dann halte ich still.'),
  ],
};

const _hello = {
  'map': 'Das ist die Karte. Leuchtet ein Automat, hat er offen!',
  'search': 'Such nach einem Ort oder filtere, was du brauchst.',
  'favorites': 'Hier sammle ich deine Lieblingsautomaten.',
  'detail': 'Alles zu diesem Automaten. Stimmt etwas nicht, sag es mir mit den Knöpfen.',
  'suggest': 'Du kennst einen Automaten, den ich nicht kenne? Zeig ihn mir!',
  'profile': 'Hier stellst du mich ein und verbindest den Server.',
};

/// Knopf, der Vendis Hilfe zur Seite [page] öffnet.
class VendiButton extends StatelessWidget {
  const VendiButton(this.page, {super.key});

  final String page;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Vendi fragen',
        onPressed: () => showVendiHelp(context, page),
        icon: const Vendi(size: 40),
      );
}

/// Überschrift eines Reiters mit Vendi daneben.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, required this.page});

  final String title;
  final String page;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Text(title,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
          ),
          VendiButton(page),
        ],
      );
}

void showVendiHelp(BuildContext context, String page) {
  final state = AppScope.of(context);
  final questions = [
    ..._faq[page]!,
    for (final entry in _faq.entries)
      if (entry.key != page) ...entry.value,
  ];
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          VendiNote(_hello[page]!, mood: Mood.wave),
          for (final (question, answer) in questions)
            ExpansionTile(
              title: Text(question),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [Text(answer)],
            ),
          const SizedBox(height: 12),
          const Text('Kommst du immer noch nicht weiter? Kopiere das Fehlerprotokoll und '
              'schick es dem Entwickler. Schau vorher kurz drüber, was darin steht.'),
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(
                  text: state.errorLog.isEmpty ? 'Keine Fehler.' : state.errorLog.join('\n')));
              if (context.mounted) Navigator.pop(context);
            },
            icon: const Icon(Icons.copy),
            label: const Text('Fehlerprotokoll kopieren'),
          ),
          TextButton.icon(
            onPressed: () {
              // Auch offene Unterseiten schließen, sonst läge die Einführung darunter.
              Navigator.of(context).popUntil((route) => route.isFirst);
              state.setFlag('introSeen', false);
            },
            icon: const Icon(Icons.replay),
            label: const Text('Einführung nochmal zeigen'),
          ),
        ],
      ),
    ),
  );
}

/// Vier Seiten Einführung beim ersten Start.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _steps = [
    ('Hallo, ich bin Vendi!', 'Ich helfe dir, Automaten zu finden, auch wenn alle Läden zu sind.', null),
    ('Es leuchtet? Offen!', 'Auf der Karte leuchten die Automaten, die gerade geöffnet haben.', Category.snack),
    ('Gemeinsam gegen Öffnungszeiten', 'Trage Automaten ein, teile Preise und Fotos und bewerte, was stimmt.', Category.drinks),
    ('Frag mich einfach', 'Tippe auf mein Gesicht, wenn du nicht weiterkommst.', null),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final last = _page == _steps.length - 1;
    void done() => state.setFlag('introSeen', true);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(onPressed: done, child: const Text('Überspringen')),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  for (final (title, text, scene) in _steps)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          children: [
                            if (scene != null) ...[
                              MachineScene(category: scene, open: true, height: 190),
                              const SizedBox(height: 16),
                            ],
                            Vendi(size: scene == null ? 180 : 100, mood: Mood.wave),
                            const SizedBox(height: 24),
                            Text(title,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 12),
                            Text(text, textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _steps.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: i == _page ? mint : Colors.grey,
                        borderRadius: BorderRadius.circular(4)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: last
                    ? done
                    : () => _pages.nextPage(
                        duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic),
                child: Text(last ? 'Los geht’s' : 'Weiter'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
