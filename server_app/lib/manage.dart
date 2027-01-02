import 'package:flutter/material.dart';
import 'package:vendifind_server/vendifind_server.dart';

import 'format.dart';

Future<bool> _sure(BuildContext context, String question) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(question),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Ja')),
        ],
      ),
    ) ??
    false;

Widget _heading(BuildContext context, String text) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.titleMedium),
    );

/// Geräte mit Dev-Rechten und Benutzerkonten.
class RightsPage extends StatefulWidget {
  const RightsPage({super.key, required this.store});

  final DevStore store;

  @override
  State<RightsPage> createState() => _RightsPageState();
}

class _RightsPageState extends State<RightsPage> {
  static const _durations = {0: 'Unbegrenzt', 1: '1 Tag', 7: '7 Tage', 30: '30 Tage'};

  Future<void> _edit(Map<String, dynamic> device) async {
    final rights = (device['rights'] as String).split(',').where(devRights.containsKey).toSet();
    var days = 0;
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          scrollable: true,
          title: Text('${device['name']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${device['email']}'),
              for (final r in devRights.entries)
                CheckboxListTile(
                  title: Text(r.value),
                  value: rights.contains(r.key),
                  onChanged: (v) => update(() => v! ? rights.add(r.key) : rights.remove(r.key)),
                ),
              DropdownButton<int>(
                value: days,
                isExpanded: true,
                items: [
                  for (final d in _durations.entries)
                    DropdownMenuItem(value: d.key, child: Text('Gültig: ${d.value}'))
                ],
                onChanged: (v) => update(() => days = v!),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true), child: const Text('Speichern')),
          ],
        ),
      ),
    );
    if (save != true || !mounted) return;
    setState(() => widget.store.grantDevice(device['id'] as int, rights,
        days == 0 ? null : DateTime.now().add(Duration(days: days))));
  }

  String _state(Map<String, dynamic> d) {
    final rights = (d['rights'] as String).split(',').where(devRights.containsKey);
    if (rights.isEmpty) return 'Keine Rechte';
    final expires = d['expires_at'] as int?;
    final until = expires == null ? null : DateTime.fromMillisecondsSinceEpoch(expires);
    if (until != null && until.isBefore(DateTime.now())) return 'Abgelaufen';
    return '${rights.map((r) => devRights[r]).join(', ')}'
        '${until == null ? '' : '\nbis ${day(until)}'}';
  }

  @override
  Widget build(BuildContext context) {
    final devices = widget.store.devDevices();
    return ListView(
      children: [
        _heading(context, 'Geräte'),
        if (devices.isEmpty)
          const ListTile(
              title: Text('Noch keine Anfrage'),
              subtitle: Text('In der Vendifind-App diesen Server eintragen, ein Konto anlegen, '
                  'dann unter Profil 7-mal auf die Version tippen und anmelden.')),
        for (final d in devices)
          ListTile(
            leading: Icon((d['rights'] as String).isEmpty
                ? Icons.hourglass_empty
                : Icons.phonelink_lock),
            title: Text('${d['name']} · ${d['email']}'),
            subtitle: Text(_state(d)),
            onTap: () => _edit(d),
            trailing: IconButton(
              tooltip: 'Gerät entfernen',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await _sure(context, 'Gerät „${d['name']}“ entfernen?') && mounted) {
                  setState(() => widget.store.deleteDevice(d['id'] as int));
                }
              },
            ),
          ),
        _heading(context, 'Benutzer'),
        for (final u in widget.store.users())
          SwitchListTile(
            title: Text('${u['email']}'),
            subtitle: Text(u['blocked'] as bool ? 'Gesperrt' : 'Aktiv'),
            value: !(u['blocked'] as bool),
            onChanged: (on) async {
              if (!on && !await _sure(context, '${u['email']} sperren?')) return;
              if (mounted) setState(() => widget.store.blockUser(u['id'] as int, !on));
            },
          ),
      ],
    );
  }
}

/// Betreiber-Anfragen, Meldungen, gemeldete Fotos und Automaten.
class ContentPage extends StatefulWidget {
  const ContentPage({super.key, required this.store});

  /// Ablage des laufenden Servers; muss auch [AdminStore] sein.
  final Store store;

  @override
  State<ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<ContentPage> {
  AdminStore get _admin => widget.store as AdminStore;

  Future<void> _act(String action, Object? id, [String? question]) async {
    if (question != null && !await _sure(context, question)) return;
    if (mounted) setState(() => _admin.adminAction(action, id as int));
  }

  Widget _button(IconData icon, String tooltip, VoidCallback onPressed) =>
      IconButton(tooltip: tooltip, icon: Icon(icon), onPressed: onPressed);

  @override
  Widget build(BuildContext context) {
    final data = _admin.adminData();
    List<Map<String, dynamic>> rows(String key) =>
        (data[key] as List).cast<Map<String, dynamic>>();
    final store = widget.store;
    return ListView(
      children: [
        _heading(context, 'Betreiber-Anfragen (${rows('claims').length})'),
        for (final c in rows('claims'))
          ListTile(
            title: Text('${c['name']} · ${c['email']}'),
            subtitle: Text('${c['note']}\n${c['status'] == 'approved' ? 'Bestätigt' : 'Wartet'}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (c['status'] != 'approved')
                _button(
                    Icons.check,
                    'Bestätigen',
                    () => _act('claim-approve', c['id'],
                        'Hast du die Person geprüft?')),
              _button(Icons.close, 'Ablehnen oder entziehen',
                  () => _act('claim-reject', c['id'], 'Anfrage entfernen?')),
            ]),
          ),
        _heading(context, 'Meldungen (${rows('reports').length})'),
        for (final r in rows('reports'))
          ListTile(
            title: Text('${r['name']}'),
            subtitle: Text('${r['text']}'),
            trailing: _button(Icons.done, 'Erledigt', () => _act('report-done', r['id'])),
          ),
        _heading(context, 'Gemeldete Fotos (${rows('photos').length})'),
        if (store is DetailStore)
          for (final p in rows('photos'))
            if ((store as DetailStore).photo(p['id'] as int) case final image?)
              Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(children: [
                  Image.memory(image, height: 200, gaplessPlayback: true),
                  ListTile(
                    title: Text('${p['reports']}-mal gemeldet'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      _button(Icons.check, 'Behalten', () => _act('photo-keep', p['id'])),
                      _button(Icons.delete_outline, 'Löschen',
                          () => _act('photo-delete', p['id'], 'Foto löschen?')),
                    ]),
                  ),
                ]),
              ),
        _heading(context, 'Neueste Automaten (${rows('machines').length})'),
        for (final m in rows('machines'))
          ListTile(
            title: Text('${m['name']}'),
            subtitle: Text('${m['category']} · ${m['lat']}, ${m['lon']}'),
            trailing: _button(Icons.delete_outline, 'Löschen',
                () => _act('machine-delete', m['row'], '„${m['name']}“ mit allem löschen?')),
          ),
      ],
    );
  }
}
