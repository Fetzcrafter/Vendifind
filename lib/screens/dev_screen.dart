import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vendifind_server/vendifind_server.dart';

import '../design.dart';
import '../services.dart';
import '../state.dart';
import '../widgets.dart';
import 'claims_screen.dart';
import 'demo_screens.dart';
import 'test_machine_screen.dart';
import 'vision_screen.dart';

/// Anmeldung mit Konto und Passwort am eingetragenen Server. Ob dieses Gerät etwas darf,
/// entscheidet die Server-App.
class DevLoginDialog extends StatefulWidget {
  const DevLoginDialog({super.key});

  @override
  State<DevLoginDialog> createState() => _DevLoginDialogState();
}

class _DevLoginDialogState extends State<DevLoginDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_email.text.isEmpty) _email.text = AppScope.of(context).accountEmail;
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final state = AppScope.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await state.signInDev(_email.text, _password.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is ServerError ? e.message : errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final server = AppScope.of(context).serverUrl;
    final safe = server.isNotEmpty && isSafeForPassword(server);
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.lock_outline),
      title: const Text('Dev-Bereich'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!safe)
            Text(server.isEmpty
                ? 'Zuerst unter Profil → Server-Adresse den Server eintragen.'
                : 'Über das Internet nur mit https:// anmelden.')
          else ...[
            Text('Konto auf $server'),
            TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'E-Mail')),
            TextField(
                controller: _password,
                obscureText: true,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'Passwort')),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: safe && !_busy ? _submit : null, child: const Text('Anmelden')),
      ],
    );
  }
}

/// Zeigt nur, wozu dieses Konto auf diesem Gerät freigegeben ist.
class DevScreen extends StatefulWidget {
  const DevScreen({super.key});

  @override
  State<DevScreen> createState() => _DevScreenState();
}

class _DevScreenState extends State<DevScreen> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Entzug und Ablauf sofort anwenden.
    WidgetsBinding.instance
        .addPostFrameCallback((_) => AppScope.of(context).refreshDevRights());
  }

  Future<void> _run(Future<void> Function() action) async {
    final state = AppScope.of(context);
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      state.logError(errorText(e));
      if (mounted) showMessage(context, errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _moveDemo() => _run(() async {
        final state = AppScope.of(context);
        final p = await currentPosition();
        state.setUserPosition(p);
        state.moveDemoData(p);
        mapTarget.value = p;
        if (mounted) showMessage(context, 'Beispielautomaten liegen jetzt um deinen Standort.');
      });

  Future<void> _clear(AppState state) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Wirklich löschen?'),
        content: const Text('Favoriten, Vorschläge, Preise und Einstellungen.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Löschen')),
        ],
      ),
    );
    if (yes == true) await state.clearData();
  }

  void _open(Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final expires = state.dev?.expires;
    String two(int n) => n.toString().padLeft(2, '0');
    return Scaffold(
      appBar: AppBar(title: const Text('Dev-Bereich')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LoadingBar(busy: _busy),
          Text(!state.devUnlocked
              ? 'Keine Freigabe (mehr).'
              : 'Freigegeben: ${[
                  for (final r in devRights.entries)
                    if (state.can(r.key)) r.value
                ].join(', ')}'
                  '${expires == null ? '' : '\nGültig bis ${two(expires.day)}.${two(expires.month)}.${expires.year} ${two(expires.hour)}:${two(expires.minute)}'}'),
          if (state.can('test')) ...[
            SwitchListTile(
              title: const Text('Beispielautomaten anzeigen'),
              subtitle: const Text('Erfunden, sie existieren nicht'),
              value: state.showDemo,
              onChanged: (v) => state.setFlag('showDemo', v),
            ),
            ListTile(
              title: const Text('Beispielautomaten zu mir holen'),
              subtitle: const Text('Setzt die erfundenen Automaten um deinen Standort'),
              onTap: _busy ? null : _moveDemo,
            ),
            ListTile(
              title: const Text('Testautomat (Simulator)'),
              subtitle: const Text('Reservieren, bezahlen, abholen, Punkte – ohne echtes Geld'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(const TestMachineScreen()),
            ),
          ],
          if (state.can('demos')) ...[
            const Divider(),
            SwitchListTile(
              title: const Text('Vorbestellung (Demo)'),
              subtitle: const Text('Knopf erscheint im Automatenprofil'),
              value: state.demoPreorder,
              onChanged: (v) => state.setFlag('demoPreorder', v),
            ),
            SwitchListTile(
              title: const Text('Altersnachweis (Demo)'),
              value: state.demoAgeProof,
              onChanged: (v) => state.setFlag('demoAgeProof', v),
            ),
            if (state.demoAgeProof)
              ListTile(
                title: const Text('Altersnachweis-Demo öffnen'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(const AgeProofDemo()),
              ),
            SwitchListTile(
              title: const Text('Vision: Überraschungstüten, Geschmack, Stempel (Demo)'),
              value: state.demoVision,
              onChanged: (v) => state.setFlag('demoVision', v),
            ),
            if (state.demoVision)
              ListTile(
                title: const Text('Vision-Demo öffnen'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(const VisionScreen()),
              ),
          ],
          if (state.can('server')) ...[
            const Divider(),
            SwitchListTile(
              title: const Text('Server auf diesem Handy starten'),
              subtitle: Text(state.localServer == null
                  ? 'Für andere Geräte im selben WLAN. Mit Konto.'
                  : '${state.localServerInBackground ? 'Läuft auch im Hintergrund.' : 'Nur solange die App offen ist.'}'
                      '\n${state.localAddresses.isEmpty ? 'Kein WLAN gefunden.' : state.localAddresses.join('\n')}'),
              value: state.localServer != null,
              onChanged: _busy
                  ? null
                  : (on) =>
                      _run(() => on ? state.startLocalServer() : state.stopLocalServer()),
            ),
            if (state.localServer?.store case final SqliteAccountStore store)
              ListTile(
                title: const Text('Betreiber-Anfragen'),
                subtitle: const Text('Für den Server auf diesem Handy'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(ClaimsScreen(store: store)),
              ),
          ],
          if (state.can('debug')) ...[
            const Divider(),
            SwitchListTile(
              title: const Text('Debug-Anzeige auf der Karte'),
              value: state.debugOverlay,
              onChanged: (v) {
                state.debugOverlay = v;
                state.changed();
              },
            ),
            SwitchListTile(
              title: const Text('Performance-Anzeige'),
              value: state.performanceOverlay,
              onChanged: (v) {
                state.performanceOverlay = v;
                state.changed();
              },
            ),
            ListTile(
              title: Text('Fehlerprotokoll kopieren (${state.errorLog.length})'),
              onTap: () async {
                await Clipboard.setData(ClipboardData(
                    text: state.errorLog.isEmpty ? 'Keine Fehler.' : state.errorLog.join('\n')));
                if (context.mounted) showMessage(context, 'In die Zwischenablage kopiert.');
              },
            ),
            ListTile(
              title: const Text('Alle lokalen Daten löschen'),
              onTap: () => _clear(state),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () async {
              Navigator.pop(context);
              await state.lockDev();
            },
            child: const Text('Abmelden und sperren'),
          ),
        ],
      ),
    );
  }
}
