import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state.dart';
import '../widgets.dart';
import 'demo_screens.dart';
import 'test_machine_screen.dart';
import 'vision_screen.dart';

class DevPasswordDialog extends StatefulWidget {
  const DevPasswordDialog({super.key});

  @override
  State<DevPasswordDialog> createState() => _DevPasswordDialogState();
}

class _DevPasswordDialogState extends State<DevPasswordDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final state = AppScope.of(context);
    if (state.tryUnlockDev(_controller.text)) {
      Navigator.pop(context, true);
      return;
    }
    final wait = state.devLockRemaining;
    setState(() => _error =
        wait > Duration.zero ? 'Gesperrt für ${wait.inSeconds} s' : 'Falsches Passwort');
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.lock_outline),
      title: const Text('Entwicklermenü'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        obscureText: true,
        keyboardType: TextInputType.number,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: 'Passwort', errorText: _error),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
        FilledButton(onPressed: _submit, child: const Text('Öffnen')),
      ],
    );
  }
}

class DevScreen extends StatelessWidget {
  const DevScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Entwicklermenü')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Gilt nur für dieses Gerät. Kein Zugriff auf fremde Daten.'),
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
              onTap: () => Navigator.push(
                  context, MaterialPageRoute<void>(builder: (_) => const AgeProofDemo())),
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
              onTap: () => Navigator.push(
                  context, MaterialPageRoute<void>(builder: (_) => const VisionScreen())),
            ),
          ListTile(
            title: const Text('Testautomat (Simulator)'),
            subtitle: const Text('Reservieren, bezahlen, abholen, Punkte – ohne echtes Geld'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
                context, MaterialPageRoute<void>(builder: (_) => const TestMachineScreen())),
          ),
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
            onTap: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Wirklich löschen?'),
                  content: const Text('Favoriten, Vorschläge, Preise und Einstellungen.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Abbrechen')),
                    FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Löschen')),
                  ],
                ),
              );
              if (yes == true) await state.clearData();
            },
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () {
              state.lockDev();
              Navigator.pop(context);
            },
            child: const Text('Menü sperren'),
          ),
        ],
      ),
    );
  }
}
