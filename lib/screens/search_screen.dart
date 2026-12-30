import 'package:flutter/material.dart';

import '../design.dart';
import '../mascot.dart';
import '../services.dart';
import '../state.dart';
import '../widgets.dart';
import 'detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.onShowMap});

  final VoidCallback onShowMap;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _search(String value) async {
    if (value.trim().isEmpty || _busy) return;
    final state = AppScope.of(context);
    setState(() => _busy = true);
    try {
      final target = await searchPlace(value.trim());
      if (!mounted) return;
      if (target == null) {
        showMessage(context, 'Nichts gefunden.');
      } else {
        mapTarget.value = target;
        widget.onShowMap();
      }
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final f = state.filter;
    final results = state.visible;
    final distances = state.userPosition != null;
    if (distances) {
      results.sort((a, b) => state.distanceTo(a)!.compareTo(state.distanceTo(b)!));
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Suche und Filter', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Ort, PLZ oder Adresse',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: 'Suchen',
                onPressed: _busy ? null : () => _search(_text.text),
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          LoadingBar(busy: _busy),
          const SizedBox(height: 16),
          const CategoryChips(),
          SwitchListTile(
            title: const Text('Nur jetzt geöffnet'),
            value: f.openOnly,
            onChanged: (v) {
              f.openOnly = v;
              state.changed();
            },
          ),
          SwitchListTile(
            title: const Text('Nur Betreiber verifiziert'),
            value: f.verifiedOnly,
            onChanged: (v) {
              f.verifiedOnly = v;
              state.changed();
            },
          ),
          const Text('Zahlungsart'),
          Wrap(
            spacing: 8,
            children: [
              for (final p in const ['Bargeld', 'Karte', 'Handy'])
                ChoiceChip(
                  label: Text(p),
                  selected: f.payment == p,
                  onSelected: (v) {
                    f.payment = v ? p : null;
                    state.changed();
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Umkreis: ${f.radiusKm == null ? 'alle' : '${f.radiusKm!.round()} km'}'
              '${distances ? '' : ' (ab Kartenstartpunkt, ohne Standort)'}'),
          Slider(
            min: 0,
            max: 50,
            divisions: 50,
            value: f.radiusKm ?? 0,
            label: f.radiusKm == null ? 'alle' : '${f.radiusKm!.round()} km',
            onChanged: (v) {
              f.radiusKm = v < 1 ? null : v;
              state.changed();
            },
          ),
          if (f.active)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  f
                    ..categories = {}
                    ..openOnly = false
                    ..verifiedOnly = false
                    ..payment = null
                    ..radiusKm = null;
                  state.changed();
                },
                child: const Text('Filter zurücksetzen'),
              ),
            ),
          const Divider(),
          Text('${results.length} Automaten'),
          if (results.isEmpty)
            EmptyState(
              title: 'Hier ist nichts',
              text: f.active
                  ? 'Mit diesen Filtern finde ich nichts. Lockere sie ein wenig.'
                  : 'Zoome auf der Karte heran, dann lade ich die Automaten.',
            ),
          for (final m in results.take(50))
            MachineTile(machine: m, onTap: () => openMachine(context, m)),
          if (results.length > 50) const Text('Es werden die ersten 50 angezeigt.'),
        ],
      ),
    );
  }
}
