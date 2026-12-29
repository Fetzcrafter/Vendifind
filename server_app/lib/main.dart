import 'dart:io';

import 'package:flutter/material.dart';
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
  bool _accounts = false;
  bool _busy = false;
  String? _error;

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
        await server.start();
        _server = server;
        final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
        _addresses = [
          for (final i in interfaces)
            for (final a in i.addresses) 'http://${a.address}:${server.port}',
        ];
      } else {
        await _server?.stop();
        _server = null;
        _addresses = [];
      }
      // Bildschirm anlassen, sonst legt Android den Server schlafen.
      await WakelockPlus.toggle(enable: _server != null);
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
            subtitle: const Text('Diese App offen lassen; der Bildschirm bleibt an.'),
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
            for (final a in _addresses)
              ListTile(leading: const Icon(Icons.wifi), title: SelectableText(a)),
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
