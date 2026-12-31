import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_background/flutter_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vendifind_server/vendifind_server.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

void main() => runApp(MaterialApp(
      title: 'Vendifind Server',
      theme: ThemeData(colorSchemeSeed: const Color(0xFF8FE3D9), brightness: Brightness.dark),
      home: const ServerPage(),
    ));

class ServerPage extends StatefulWidget {
  const ServerPage({super.key});

  @override
  State<ServerPage> createState() => _ServerPageState();
}

class _ServerPageState extends State<ServerPage> {
  VendifindServer? _server;
  List<String> _addresses = [];
  bool _accounts = true;
  bool _busy = false;
  String? _error;
  bool _background = false;

  /// Vordergrunddienst mit Benachrichtigung, sonst hält Android die App an.
  Future<bool> _keepAlive(bool on) async {
    try {
      if (!on) {
        if (FlutterBackground.isBackgroundExecutionEnabled) {
          await FlutterBackground.disableBackgroundExecution();
        }
        return false;
      }
      const config = FlutterBackgroundAndroidConfig(
        notificationTitle: 'Vendifind Server läuft',
        notificationText: 'Zum Beenden die Server-App öffnen.',
        enableWifiLock: true,
      );
      if (!await FlutterBackground.initialize(androidConfig: config)) return false;
      return await FlutterBackground.enableBackgroundExecution();
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _server?.stop();
    super.dispose();
  }

  Future<void> _toggle(bool on) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (on) {
        final dir = await getApplicationSupportDirectory();
        final file = File('${dir.path}/server.db');
        final server = VendifindServer.withStore(
            _accounts ? SqliteAccountStore(file) : SqliteStore(file));
        server.shop = Shop(SimulatedMachine());
        await server.start();
        _server = server;
        _background = await _keepAlive(true);
        _addresses = await lanAddresses(server.port);
      } else {
        await _server?.stop();
        _server = null;
        _addresses = [];
        await _keepAlive(false);
      }
      // Ohne Hintergrunddienst muss der Bildschirm an bleiben.
      await WakelockPlus.toggle(enable: _server != null && !_background);
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Vendifind Server (Test)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Server läuft'),
            subtitle: Text(_server != null && !_background
                ? 'Im Hintergrund nicht erlaubt: diese App offen lassen.'
                : 'Läuft mit Benachrichtigung auch im Hintergrund.'),
            value: _server != null,
            onChanged: _busy ? null : _toggle,
          ),
          SwitchListTile(
            title: const Text('Mit Anmeldung'),
            subtitle: const Text('Zum Testen von Konten. Vor dem Start wählen.'),
            value: _accounts,
            onChanged: _server != null || _busy ? null : (v) => setState(() => _accounts = v),
          ),
          if (_error != null)
            Card(child: ListTile(title: const Text('Fehler'), subtitle: Text(_error!))),
          if (_server != null) ...[
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Diese Adresse in der Vendifind-App unter Profil → Server eintragen:'),
            ),
            if (_addresses.isEmpty)
              const ListTile(
                  leading: Icon(Icons.wifi_off),
                  title: Text('Kein WLAN gefunden. WLAN einschalten und Server neu starten.')),
            for (final a in _addresses)
              ListTile(leading: const Icon(Icons.wifi), title: SelectableText(a)),
            ListTile(
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: const Text('Verwaltungslink kopieren'),
              subtitle: const Text('Nur im Browser dieses Handys. Nicht weitergeben.'),
              onTap: () => Clipboard.setData(ClipboardData(text: _server!.enableAdmin())),
            ),
          ],
          if (_server?.store case final SqliteAccountStore store) ...[
            ListTile(
              title: const Text('Betreiber-Anfragen'),
              subtitle: const Text('Nur bestätigen, wenn du die Person geprüft hast.'),
              trailing: IconButton(
                  tooltip: 'Neu laden',
                  onPressed: () => setState(() {}),
                  icon: const Icon(Icons.refresh)),
            ),
            for (final c in store.claims())
              Card(
                child: ListTile(
                  title: Text('${c['name']}'),
                  subtitle: Text('${c['email']}\n${c['note']}\n'
                      '${c['status'] == 'approved' ? 'Bestätigt' : 'Wartet'}'),
                  isThreeLine: true,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (c['status'] != 'approved')
                      IconButton(
                          tooltip: 'Bestätigen',
                          icon: const Icon(Icons.check),
                          onPressed: () =>
                              setState(() => store.decideClaim(c['id'] as int, true))),
                    IconButton(
                        tooltip: 'Ablehnen oder entziehen',
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() => store.decideClaim(c['id'] as int, false))),
                  ]),
                ),
              ),
          ],
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Unverschlüsselt. Nur im eigenen WLAN benutzen.'),
          ),
        ],
      ),
    );
  }
}
