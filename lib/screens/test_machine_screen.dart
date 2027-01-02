import 'package:flutter/material.dart';

import '../art.dart';
import '../design.dart';
import '../models.dart';
import '../services.dart';
import '../state.dart';
import '../vendi.dart';
import '../widgets.dart';

const _machine = 'testautomat';

const _stateLabels = {
  'reserved': 'Reserviert',
  'paying': 'Zahlung läuft',
  'paid': 'Bezahlt – abholbereit',
  'dispensing': 'Wird ausgegeben',
  'done': 'Abgeholt',
  'cancelled': 'Storniert',
  'refunded': 'Erstattet',
};

/// Kaufablauf am gespielten Automaten des Servers. Es fließt kein Geld.
class TestMachineScreen extends StatefulWidget {
  const TestMachineScreen({super.key});

  @override
  State<TestMachineScreen> createState() => _TestMachineScreenState();
}

class _TestMachineScreenState extends State<TestMachineScreen> {
  DetailApi? _api;
  List<Map<String, dynamic>>? _offers;
  List<Map<String, dynamic>> _orders = [];
  int _points = 0;
  bool _redeem = false;
  bool _busy = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_api != null) return;
    _api = AppScope.of(context).detailApi;
    if (_api != null) _load();
  }

  Future<void> _load() async {
    try {
      final offers = await _api!.offers(_machine);
      final account = await _api!.shopAccount();
      if (!mounted) return;
      setState(() {
        _offers = offers;
        _orders = (account['orders'] as List).cast<Map<String, dynamic>>();
        _points = account['points'] as int;
        if (_points < 100) _redeem = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ServerError && e.status == 404
          ? 'Auf diesem Server läuft kein Testautomat.'
          : errorText(e));
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      if (mounted) showMessage(context, errorText(e));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _collect(Map<String, dynamic> order) => _run(() async {
        final result = await _api!
            .orderAction(order['id'] as int, 'collect', order['code'] as String);
        if (!mounted) return;
        if (result['state'] == 'done') {
          celebrate(context);
        } else {
          showMessage(context, 'Nichts ausgegeben – der Betrag wurde erstattet.');
        }
      });

  Widget _offer(Map<String, dynamic> o) {
    final available = o['available'] as int;
    final minAge = o['minAge'] as int;
    return Card(
      child: ListTile(
        leading: ProductArt(name: o['name'] as String, category: Category.universal),
        title: Text(o['name'] as String),
        subtitle: Text('${formatPrice((o['cents'] as int) / 100)} · '
            '${minAge > 0 ? 'ab $minAge, Altersnachweis folgt' : 'noch $available'}'),
        trailing: FilledButton(
          onPressed: _busy || minAge > 0 || available == 0
              ? null
              : () => _run(() => _api!.reserve(_machine, o['id'] as String, redeem: _redeem)),
          child: const Text('Reservieren'),
        ),
      ),
    );
  }

  Widget _order(Map<String, dynamic> o) {
    final id = o['id'] as int;
    final state = o['state'] as String;
    return Card(
      child: Column(
        children: [
          ListTile(
            title: Text('${o['name']} · ${formatPrice((o['cents'] as int) / 100)}'),
            subtitle: Text(state == 'paid'
                ? '${_stateLabels[state]} · Code ${o['code']}'
                : _stateLabels[state] ?? state),
          ),
          if (state == 'reserved' || state == 'paid')
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed:
                      _busy ? null : () => _run(() => _api!.orderAction(id, 'cancel')),
                  child: const Text('Stornieren'),
                ),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : state == 'paid'
                          ? () => _collect(o)
                          : () => _run(() => _api!.orderAction(id, 'pay')),
                  child: Text(state == 'paid' ? 'Am Automaten abholen' : 'Test-Zahlung'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final offers = _offers;
    return Scaffold(
      appBar: AppBar(title: const Text('Testautomat')),
      body: _api == null
          ? const VendiNote('Verbinde oder starte zuerst unter Profil einen Server.')
          : _error != null
              ? VendiNote(_error!,
                  mood: Mood.sad,
                  action: TextButton(onPressed: _load, child: const Text('Erneut')))
              : offers == null
                  ? const Center(child: VendLoader(label: 'Automat wird gefragt …'))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        LoadingBar(busy: _busy),
                        const Text('Nur zum Testen: kein echtes Geld, keine echte Ware.'),
                        SwitchListTile(
                          title: Text('$_points Punkte'),
                          subtitle: const Text('100 Punkte = 1 € Rabatt, 10 Punkte je Euro'),
                          value: _redeem,
                          onChanged:
                              _points >= 100 ? (v) => setState(() => _redeem = v) : null,
                        ),
                        for (final o in offers) _offer(o),
                        if (_orders.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text('Deine Bestellungen',
                              style: Theme.of(context).textTheme.titleMedium),
                          for (final o in _orders) _order(o),
                        ],
                      ],
                    ),
    );
  }
}
