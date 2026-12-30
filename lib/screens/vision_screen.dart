/// Demos zur Produktvision (Trello-Karte 52). Alles ist erfunden und bleibt nur im
/// Arbeitsspeicher: nichts wird bestellt, bezahlt, gespeichert oder gesendet.
library;

import 'package:flutter/material.dart';

import '../art.dart';
import '../design.dart';
import '../mascot.dart';
import '../models.dart';

const allergens = ['Gluten', 'Milch', 'Erdnüsse', 'Schalenfrüchte', 'Soja', 'Ei'];

enum Diet {
  any('Alles'),
  vegetarian('Vegetarisch'),
  vegan('Vegan');

  const Diet(this.label);
  final String label;
}

class Offer {
  const Offer(this.name, this.category, this.price, this.value, this.diet, this.contains);

  final String name;
  final Category category;
  final String price;
  final String value;

  /// Strengste Ernährungsweise, zu der das Paket passt.
  final Diet diet;

  /// Alles, was in irgendeiner Zusammenstellung vorkommen kann.
  final Set<String> contains;
}

const demoOffers = [
  Offer('Snack-Tüte', Category.snack, '3,00 €', '6 €', Diet.vegetarian,
      {'Gluten', 'Milch', 'Erdnüsse', 'Soja'}),
  Offer('Getränke-Mix', Category.drinks, '2,50 €', '5 €', Diet.vegan, {}),
  Offer('Rette-mich-Box', Category.food, '4,00 €', '9 €', Diet.any,
      {'Gluten', 'Milch', 'Ei', 'Schalenfrüchte'}),
];

/// blocked: enthält ein eigenes Allergen. fits: passt zur Ernährungsweise.
/// Ohne Treffer wird nie "sicher" behauptet, weil echte Produktdaten fehlen.
enum Match { blocked, fits, other }

Match matchOffer(Offer offer, Diet diet, Set<String> avoid) {
  if (offer.contains.any(avoid.contains)) return Match.blocked;
  return offer.diet.index >= diet.index ? Match.fits : Match.other;
}

class VisionScreen extends StatefulWidget {
  const VisionScreen({super.key});

  @override
  State<VisionScreen> createState() => _VisionScreenState();
}

class _VisionScreenState extends State<VisionScreen> {
  Diet _diet = Diet.any;
  final Set<String> _avoid = {};
  int _stamps = 0;

  @override
  Widget build(BuildContext context) {
    final titles = Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    Widget title(String text) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(text, style: titles),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Vision (Demo)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const VendiSays('So könnte Vendifind später aussehen. Alle Angebote sind erfunden: '
              'Nichts wird bestellt, bezahlt, gespeichert oder gesendet.'),
          title('Mein Geschmack'),
          SegmentedButton<Diet>(
            segments: [for (final d in Diet.values) ButtonSegment(value: d, label: Text(d.label))],
            selected: {_diet},
            onSelectionChanged: (s) => setState(() => _diet = s.first),
          ),
          const SizedBox(height: 8),
          const Text('Das vertrage ich nicht (wird beim Verlassen vergessen):'),
          Wrap(
            spacing: 8,
            children: [
              for (final a in allergens)
                FilterChip(
                  label: Text(a),
                  selected: _avoid.contains(a),
                  onSelected: (on) => setState(() => on ? _avoid.add(a) : _avoid.remove(a)),
                ),
            ],
          ),
          title('Überraschungstüten'),
          for (final offer in demoOffers)
            _OfferCard(offer: offer, match: matchOffer(offer, _diet, _avoid)),
          title('Stempelkarte'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < 10; i++)
                i < _stamps
                    ? DropIn(
                        key: ValueKey('voll$i'),
                        child: const Icon(Icons.stars_rounded, size: 34, color: mint))
                    : const Icon(Icons.circle_outlined, size: 34),
            ],
          ),
          const SizedBox(height: 8),
          Text(_stamps == 10
              ? 'Voll! Welche Prämie es gibt, ist noch nicht entschieden.'
              : '$_stamps von 10. Punkte, Prämien und Verfall sind noch nicht entschieden.'),
          OutlinedButton(
            onPressed: () => setState(() => _stamps = _stamps == 10 ? 0 : _stamps + 1),
            child: Text(_stamps == 10 ? 'Neue Karte' : 'Kauf simulieren'),
          ),
        ],
      ),
    );
  }
}

class _OfferCard extends StatelessWidget {
  const _OfferCard({required this.offer, required this.match});

  final Offer offer;
  final Match match;

  void _showAllergens(BuildContext context) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Mögliche Allergene (Beispiel)'),
          content: Text('${offer.contains.isEmpty ? 'Keine Angaben.' : offer.contains.join(', ')}\n\n'
              'Erfundene Daten. Fehlende Angaben bedeuten nicht allergenfrei.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen'))
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final color = offer.category.color;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withValues(alpha: 0.34), color.withValues(alpha: 0.04)],
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ProductArt(ArtKind.gift, size: 48),
                const SizedBox(width: 10),
                Expanded(
                    child: Text('${offer.name} · ${offer.price}',
                        style: const TextStyle(fontWeight: FontWeight.w800))),
              ],
            ),
            const SizedBox(height: 4),
            Text('Warenwert mindestens ${offer.value}. Inhalt bleibt eine Überraschung.'),
            if (match == Match.blocked)
              Text('Nicht geeignet: enthält etwas, das du nicht verträgst.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error))
            else if (match == Match.fits)
              const Text('Passt zu deiner Ernährungsweise (keine Allergie-Garantie).'),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                    onPressed: () => _showAllergens(context),
                    child: const Text('Allergene anzeigen')),
                FilledButton.tonal(
                  onPressed: match == Match.blocked
                      ? null
                      : () => Navigator.push(context,
                          MaterialPageRoute<void>(builder: (_) => _PickupDemo(offer: offer))),
                  child: const Text('Reservieren (Demo)'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PickupDemo extends StatefulWidget {
  const _PickupDemo({required this.offer});
  final Offer offer;

  @override
  State<_PickupDemo> createState() => _PickupDemoState();
}

class _PickupDemoState extends State<_PickupDemo> {
  bool _collected = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.offer.name} (Demo)')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_collected) ...[
              const DropIn(child: Icon(Icons.redeem, size: 96, color: mint)),
              const SizedBox(height: 16),
              const Text('So würde sich die Abholung anfühlen.'),
            ] else ...[
              const VendLoader(size: 96),
              const SizedBox(height: 16),
              const Text('000 000',
                  style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, letterSpacing: 4)),
              const Text('Beispielcode. Er funktioniert an keinem Automaten.'),
              const SizedBox(height: 16),
              FilledButton(
                  onPressed: () => setState(() => _collected = true),
                  child: const Text('Ausgabe simulieren')),
            ],
          ],
        ),
      ),
    );
  }
}
