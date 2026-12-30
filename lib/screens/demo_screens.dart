import 'package:flutter/material.dart';

import '../art.dart';
import '../models.dart';
import '../state.dart';
import '../widgets.dart';

class _DemoNotice extends StatelessWidget {
  const _DemoNotice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Card(
        color: const Color(0xFF2A2417),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Text('DEMO: $text', style: const TextStyle(color: Color(0xFFF0D9A0))),
        ),
      );
}

class PreorderDemo extends StatefulWidget {
  const PreorderDemo({super.key, required this.machine});
  final Machine machine;

  @override
  State<PreorderDemo> createState() => _PreorderDemoState();
}

class _PreorderDemoState extends State<PreorderDemo> {
  final Map<int, int> _amounts = {};
  bool _reserved = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    var products = state.productsOf(widget.machine);
    if (products.isEmpty) products = [Product('Beispielprodukt', 2.00)];
    var sum = 0.0;
    _amounts.forEach((i, n) => sum += products[i].price * n);

    return Scaffold(
      appBar: AppBar(title: Text(_reserved ? 'Dein Code (Demo)' : 'Vorbestellen (Demo)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _DemoNotice('Es wird nichts bestellt, reserviert oder bezahlt.'),
          Text(widget.machine.name, style: Theme.of(context).textTheme.titleMedium),
          if (_reserved) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text('000 000',
                    style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, letterSpacing: 4)),
              ),
            ),
            const Text('Beispielcode. Er funktioniert an keinem Automaten.'),
            const SizedBox(height: 16),
            OutlinedButton(
                onPressed: () => setState(() => _reserved = false),
                child: const Text('Reservierung abbrechen')),
          ] else ...[
            for (var i = 0; i < products.length; i++)
              Card(
                child: ListTile(
                  leading: ProductArt(artFor(products[i].name), size: 48),
                  title: Text(products[i].name),
                  subtitle: Text(formatPrice(products[i].price)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Weniger',
                        onPressed: (_amounts[i] ?? 0) == 0
                            ? null
                            : () => setState(() => _amounts[i] = _amounts[i]! - 1),
                        icon: const Icon(Icons.remove),
                      ),
                      Text('${_amounts[i] ?? 0}'),
                      IconButton(
                        tooltip: 'Mehr',
                        onPressed: () => setState(() => _amounts[i] = (_amounts[i] ?? 0) + 1),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text('Summe (Beispiel): ${formatPrice(sum)}'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: sum > 0 ? () => setState(() => _reserved = true) : null,
              child: const Text('Reservieren (Demo)'),
            ),
          ],
        ],
      ),
    );
  }
}

class AgeProofDemo extends StatelessWidget {
  const AgeProofDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Altersnachweis (Demo)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _DemoNotice('Es wird kein Ausweis gelesen oder gespeichert. Ob ein solcher Nachweis '
              'am Automaten gilt, ist rechtlich nicht geklärt.'),
          SizedBox(height: 12),
          Text('So könnte es später ablaufen:'),
          ListTile(leading: Text('1'), title: Text('Ausweis einmalig über einen Prüfdienst bestätigen.')),
          ListTile(leading: Text('2'), title: Text('Am Automaten einen Einmalcode aus der App eintippen.')),
          ListTile(leading: Text('3'), title: Text('Der Automat erfährt nur: über 18, ja oder nein.')),
        ],
      ),
    );
  }
}
