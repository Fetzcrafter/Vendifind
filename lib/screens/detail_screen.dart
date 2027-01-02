import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../design.dart';
import '../freshness.dart';
import '../models.dart';
import '../state.dart';
import '../widgets.dart';
import 'demo_screens.dart';
import 'server_details.dart';
import 'vision_screen.dart';
import '../art.dart';
import '../vendi.dart';

Future<void> openMachine(BuildContext context, Machine m) async {
  if (m.category.adult && !await ensureAdult(context)) return;
  if (!context.mounted) return;
  await Navigator.push(
      context, MaterialPageRoute<void>(builder: (_) => DetailScreen(machine: m)));
}

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.machine});

  final Machine machine;

  Future<void> _route(BuildContext context) async {
    final p = machine.position;
    final uri = Uri.https('www.google.com', '/maps/dir/',
        {'api': '1', 'destination': '${p.latitude},${p.longitude}'});
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showMessage(context, 'Keine passende App gefunden.');
  }

  /// Meldung lokal merken und, wenn möglich, für andere sichtbar machen.
  Future<void> _status(BuildContext context, String kind, String? text) async {
    final state = AppScope.of(context);
    state.report(machine.id, text);
    final api = state.detailApi;
    var shared = false;
    if (api != null && state.canShare) {
      try {
        await api.setStatus(machine.id, kind);
        shared = true;
        freshnessChanged.value++;
      } catch (e) {
        state.logError(errorText(e));
      }
    }
    if (!context.mounted) return;
    final done = kind.isEmpty ? 'Zurückgenommen' : 'Gemeldet';
    showMessage(context,
        shared ? '$done, auch auf dem Server.' : '$done (nur auf diesem Gerät gespeichert).');
  }

  Future<void> _addPrice(BuildContext context) async {
    final state = AppScope.of(context);
    final product = await askPrice(context);
    if (product != null) state.addProduct(machine.id, product);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final products = state.productsOf(machine);
    final favorite = state.favorites.contains(machine.id);
    final confirmed = state.confirmations[machine.id];
    final report = state.reports[machine.id];

    Widget title(String text) => Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(machine.category.label),
        actions: [
          const VendiButton('detail'),
          IconButton(
            tooltip: favorite ? 'Aus Favoriten entfernen' : 'Zu Favoriten hinzufügen',
            icon: AnimatedSwitcher(
              duration: MediaQuery.of(context).disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 500),
              transitionBuilder: (child, a) => ScaleTransition(
                  scale: CurvedAnimation(parent: a, curve: Curves.elasticOut), child: child),
              child: Icon(favorite ? Icons.favorite : Icons.favorite_border,
                  key: ValueKey(favorite)),
            ),
            onPressed: () => state.toggleFavorite(machine.id),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MachineScene(
              category: machine.category,
              open: report == null ? machine.isOpen(DateTime.now()) : null),
          const SizedBox(height: 12),
          DropIn(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    machine.category.color.withValues(alpha: 0.38),
                    machine.category.color.withValues(alpha: 0.06),
                  ],
                ),
              ),
              child: Row(
                children: [
                  MachinePin(
                      category: machine.category,
                      open: report == null ? machine.isOpen(DateTime.now()) : null),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(machine.name,
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(statusLine(state, machine)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (state.detailApi != null)
            FreshnessCard(
              key: ValueKey('frisch|${state.serverUrl}|${state.token}|${machine.id}'),
              api: state.detailApi!,
              machine: machine.id,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              Chip(label: Text(sourceLabel(machine))),
              if (machine.verified) const Chip(label: Text('Betreiber verifiziert (Beispiel)')),
              if (confirmed != null)
                Chip(
                    label: Text(
                        'Von dir bestätigt am ${confirmed.day}.${confirmed.month}.${confirmed.year}')),
            ],
          ),
          if (machine.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(machine.description),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _route(context),
            icon: const Icon(Icons.navigation_outlined),
            label: const Text('Route'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                  onPressed: () async {
                    state.confirm(machine.id);
                    celebrate(context);
                    final api = state.detailApi;
                    var shared = false;
                    if (api != null && state.canShare) {
                      try {
                        await api.confirm(machine.id);
                        shared = true;
                        freshnessChanged.value++;
                      } catch (e) {
                        state.logError(errorText(e));
                      }
                    }
                    if (!context.mounted) return;
                    showMessage(
                        context,
                        shared
                            ? 'Bestätigt und an den Server gesendet.'
                            : 'Bestätigt (nur auf diesem Gerät gespeichert).');
                  },
                  child: const Text('Alles stimmt')),
              if (report == null) ...[
                OutlinedButton(
                    onPressed: () => _status(context, 'empty', 'Als leer gemeldet'),
                    child: const Text('Leer')),
                OutlinedButton(
                    onPressed: () => _status(context, 'broken', 'Als defekt gemeldet'),
                    child: const Text('Defekt')),
              ] else
                OutlinedButton(
                    onPressed: () => _status(context, '', null),
                    child: const Text('Meldung zurücknehmen')),
            ],
          ),
          title('Öffnungszeiten'),
          Text(machine.openingHours ?? 'Unbekannt'),
          title('Produkte und Preise'),
          if (products.isEmpty && state.detailApi == null)
            const VendiNote('Noch keine Preise. Kennst du einen?'),
          for (var i = 0; i < products.length; i++) _productCard(context, state, products[i], i),
          if (state.detailApi == null)
            OutlinedButton.icon(
              onPressed: () => _addPrice(context),
              icon: const Icon(Icons.add),
              label: const Text('Produkt oder Preis ergänzen'),
            )
          else
            ServerDetails(
              key: ValueKey('${state.serverUrl}|${state.token}|${machine.id}'),
              machine: machine,
              api: state.detailApi!,
              canShare: state.canShare,
            ),
          title('Zahlungsarten'),
          if (machine.payments.isEmpty)
            const Text('Unbekannt')
          else
            Wrap(spacing: 8, children: [for (final p in machine.payments) Chip(label: Text(p))]),
          if (state.demoPreorder || state.demoVision) title('Demo'),
          if (state.demoVision)
            FilledButton.tonalIcon(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute<void>(builder: (_) => const VisionScreen())),
              icon: const Icon(Icons.redeem),
              label: const Text('Überraschungstüten (Demo)'),
            ),
          if (state.demoPreorder) ...[
            FilledButton.tonalIcon(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute<void>(builder: (_) => PreorderDemo(machine: machine))),
              icon: const Icon(Icons.shopping_bag_outlined),
              label: const Text('Vorbestellen (Demo)'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _productCard(BuildContext context, AppState state, Product p, int index) {
    final key = '${machine.id}#$index';
    final mine = state.votes[key] ?? 0;
    return Card(
      child: ListTile(
        leading: ProductArt(name: p.name, category: machine.category),
        title: Text('${p.name} · ${formatPrice(p.price)}'),
        subtitle: Text(p.fromOperator ? 'Vom Betreiber (Beispiel)' : 'Aus der Community'),
        trailing: p.fromOperator
            ? null
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    style: _voteStyle,
                    onPressed: () => state.vote(key, 1),
                    icon: Icon(mine == 1 ? Icons.thumb_up : Icons.thumb_up_outlined, size: 18),
                    label: Text('${p.up + (mine == 1 ? 1 : 0)}'),
                  ),
                  TextButton.icon(
                    style: _voteStyle,
                    onPressed: () => state.vote(key, -1),
                    icon: Icon(mine == -1 ? Icons.thumb_down : Icons.thumb_down_outlined, size: 18),
                    label: Text('${p.down + (mine == -1 ? 1 : 0)}'),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Schmale Knöpfe, damit Name und Preis in eine Zeile passen.
final _voteStyle = TextButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(48, 40));

double? parsePrice(String text) {
  final value = double.tryParse(text.trim().replaceAll(',', '.'));
  return value == null || !value.isFinite || value <= 0 || value > 1000 ? null : value;
}

Future<Product?> askPrice(BuildContext context) =>
    showDialog<Product>(context: context, builder: (_) => const _PriceDialog());

class _PriceDialog extends StatefulWidget {
  const _PriceDialog();

  @override
  State<_PriceDialog> createState() => _PriceDialogState();
}

class _PriceDialogState extends State<_PriceDialog> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Preis angeben'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
              controller: _name,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Produkt')),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Preis in €', errorText: _error),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Abbrechen')),
        FilledButton(
          onPressed: () {
            final price = parsePrice(_price.text);
            if (_name.text.trim().isEmpty || price == null) {
              setState(() => _error = 'Bitte Produkt und gültigen Preis eingeben');
              return;
            }
            Navigator.pop(context, Product(_name.text.trim(), price));
          },
          child: const Text('Speichern'),
        ),
      ],
    );
  }
}
