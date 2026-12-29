import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'design.dart';
import 'models.dart';
import 'state.dart';

/// Kamerawunsch aus der Suche; die Karte hört darauf.
final mapTarget = ValueNotifier<LatLng?>(null);

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

String errorText(Object e) {
  final text = e.toString();
  if (e is TimeoutException) {
    return 'Keine Antwort (Zeitüberschreitung). Server an, gleiches WLAN, Adresse richtig?';
  }
  if (text.contains('SocketException') || text.contains('Connection refused')) {
    return 'Nicht erreichbar. Internet oder WLAN und die Server-Adresse prüfen.';
  }
  return text.replaceFirst('Exception: ', '');
}

String formatDistance(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

String formatPrice(double price) => '${price.toStringAsFixed(2).replaceAll('.', ',')} €';

String sourceLabel(Machine m) => switch (m.source) {
      Source.demo => 'Beispieldaten',
      Source.osm => 'OpenStreetMap',
      Source.user => 'Vorschlag von Nutzern (ungeprüft)',
    };

String statusLine(AppState state, Machine m) {
  final distance = state.distanceTo(m);
  final open = m.isOpen(DateTime.now());
  return [
    if (distance != null) formatDistance(distance),
    if (state.reports.containsKey(m.id))
      state.reports[m.id]!
    else if (open == true)
      'Jetzt geöffnet'
    else if (open == false)
      'Geschlossen'
    else
      'Öffnungszeit unbekannt',
  ].join(' · ');
}

/// Selbstauskunft, kein Altersnachweis.
Future<bool> ensureAdult(BuildContext context) async {
  final state = AppScope.of(context);
  if (state.adult) return true;
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Text('18+', style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
      title: const Text('Nur für Erwachsene'),
      content: const Text(
          'Tabak- und Vape-Automaten sind erst ab 18 Jahren. Das ist eine Selbstauskunft. '
          'Am Automaten gilt weiterhin der dort vorgeschriebene Altersnachweis.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Zurück')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ich bin 18 oder älter')),
      ],
    ),
  );
  if (yes == true) state.confirmAdult();
  return yes == true;
}

class CategoryChips extends StatelessWidget {
  const CategoryChips({super.key, this.scroll = false});

  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final selected = state.filter.categories;
    final chips = [
      for (final c in Category.values)
        FilterChip(
          avatar: Icon(c.icon, size: 18, color: c.color),
          showCheckmark: false,
          label: Text(c.label),
          selected: selected.contains(c),
          onSelected: (value) async {
            if (value && c.adult && !await ensureAdult(context)) return;
            value ? selected.add(c) : selected.remove(c);
            state.changed();
          },
        ),
    ];
    if (!scroll) return Wrap(spacing: 8, runSpacing: 4, children: chips);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final chip in chips) Padding(padding: const EdgeInsets.only(right: 8), child: chip),
        ],
      ),
    );
  }
}

class MachineTile extends StatelessWidget {
  const MachineTile({super.key, required this.machine, required this.onTap, this.trailing});

  final Machine machine;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final open = state.reports.containsKey(machine.id) ? null : machine.isOpen(DateTime.now());
    return DropIn(
      key: ValueKey('drop-${machine.id}'),
      child: Card(
        child: ListTile(
          onTap: onTap,
          leading: MachinePin(category: machine.category, open: open),
          title: Text(machine.name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${statusLine(state, machine)}\n${sourceLabel(machine)}'),
          isThreeLine: true,
          trailing: trailing,
        ),
      ),
    );
  }
}
