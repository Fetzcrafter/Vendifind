import 'package:flutter/material.dart';

import '../art.dart';
import '../design.dart';
import '../mascot.dart';
import '../models.dart';
import '../state.dart';

/// Begrüßung beim ersten Start: Vendi erklärt die App in drei Schritten.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, this.onDone});

  /// null = beim ersten Start; sonst erneut angesehen.
  final VoidCallback? onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final _pages = PageController();
  int _page = 0;

  static const _steps = [
    (Mood.wave, 'Hallo, ich bin Vendi!', 'Ich zeige dir Automaten und 24/7-Läden in deiner Nähe. Ganz ohne Konto.',
        [ArtKind.can, ArtKind.chocolate, ArtKind.chips]),
    (Mood.happy, 'Leuchtet? Dann ist offen.', 'Auf der Karte leuchten geöffnete Automaten. Tippe einen an für Preise, Zeiten und Route.',
        [ArtKind.coffee, ArtKind.egg, ArtKind.money]),
    (Mood.happy, 'Mach mit!', 'Fehlt ein Automat, schlag ihn vor. Wenn du nicht weiterkommst, tippe auf mich.',
        [ArtKind.iceCream, ArtKind.honey, ArtKind.gift]),
  ];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _finish() {
    final done = widget.onDone;
    done == null ? AppScope.of(context).setFlag('introSeen', true) : done();
  }

  void _next() {
    if (_page == _steps.length - 1) return _finish();
    if (MediaQuery.of(context).disableAnimations) {
      _pages.jumpToPage(_page + 1);
    } else {
      _pages.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [mint.withValues(alpha: 0.28), Theme.of(context).colorScheme.surface],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(onPressed: _finish, child: const Text('Überspringen')),
              ),
              Expanded(
                child: PageView(
                  controller: _pages,
                  onPageChanged: (i) => setState(() => _page = i),
                  children: [
                    for (final (mood, title, text, art) in _steps)
                      Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(horizontal: 28),
                          child: Column(
                            children: [
                              Vendi(size: 170, mood: mood),
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (final kind in art)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 6),
                                      child: DropIn(child: ProductArt(kind, size: 64)),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 24),
                              Text(title,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(fontWeight: FontWeight.w800)),
                              const SizedBox(height: 10),
                              Text(text,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context).textTheme.bodyLarge),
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
                      width: i == _page ? 26 : 8,
                      height: 8,
                      margin: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: i == _page
                            ? Theme.of(context).colorScheme.primary
                            : Category.universal.color.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: _next,
                      child: Text(_page == _steps.length - 1 ? 'Los geht’s' : 'Weiter')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
