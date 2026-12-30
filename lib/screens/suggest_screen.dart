import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../art.dart';
import '../mascot.dart';
import '../models.dart';
import '../state.dart';
import '../widgets.dart';

class SuggestScreen extends StatefulWidget {
  const SuggestScreen({super.key, required this.start});

  final LatLng start;

  @override
  State<SuggestScreen> createState() => _SuggestScreenState();
}

class _SuggestScreenState extends State<SuggestScreen> {
  late LatLng _position = widget.start;
  Category _category = Category.snack;
  final _name = TextEditingController();
  final _description = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final state = AppScope.of(context);
    if (_category.adult && !await ensureAdult(context)) return;
    if (!mounted) return;
    final name = _name.text.trim();
    state.addOwnMachine(Machine(
      id: 'own-${DateTime.now().microsecondsSinceEpoch}',
      name: name.isEmpty ? '${_category.label}-Automat' : name,
      category: _category,
      position: _position,
      source: Source.user,
      description: _description.text.trim(),
    ));
    showMessage(
        context,
        state.serverUrl.isEmpty
            ? 'Gespeichert, nur auf diesem Gerät.'
            : state.serverAccounts && state.token.isEmpty
                ? 'Gespeichert. Zum Teilen im Profil anmelden.'
                : 'Gespeichert, wird an den Server gesendet.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Automat vorschlagen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const VendiSays('Verschiebe die Karte, bis der Pin am richtigen Ort steht.', size: 52),
          const SizedBox(height: 8),
          SizedBox(
            height: 260,
            child: Stack(
              children: [
                FlutterMap(
                  options: MapOptions(
                    initialCenter: widget.start,
                    initialZoom: 17,
                    interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
                    onPositionChanged: (camera, _) => _position = camera.center,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'de.fetzcrafter.vendifind',
                    ),
                    const SimpleAttributionWidget(source: Text('OpenStreetMap-Mitwirkende')),
                  ],
                ),
                const IgnorePointer(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 36),
                      child: Icon(Icons.location_pin, size: 40, color: Colors.red),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final c in Category.values)
                ChoiceChip(
                  avatar: ProductArt(artForCategory(c), size: 24),
                  showCheckmark: false,
                  label: Text(c.label),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          TextField(
              controller: _name,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Name (optional)')),
          TextField(
              controller: _description,
              maxLength: 300,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Beschreibung (optional)')),
          FilledButton(onPressed: _save, child: const Text('Speichern')),
        ],
      ),
    );
  }
}
