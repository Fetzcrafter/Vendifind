import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_background/flutter_background.dart';
import 'package:path_provider/path_provider.dart';
import 'package:vendifind_server/vendifind_server.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'format.dart';
import 'manage.dart';
import 'monitoring.dart';
import 'settings.dart';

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
  int _tab = 0;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    // Dashboard, Netzwerk und Protokoll laufen mit.
    _refresh = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_server != null && mounted) setState(() {});
    });
  }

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
    _refresh?.cancel();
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
        server.config = ServerConfig.load(File('${dir.path}/server.json'));
        await server.start(port: server.config.port);
        _server = server;
        _background = await _keepAlive(true);
        _addresses = await lanAddresses(server.port);
      } else {
        await _server?.stop();
        _server = null;
        _tab = 0;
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

  Future<void> _settings() async {
    final dir = await getApplicationSupportDirectory();
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) =>
                SettingsPage(file: File('${dir.path}/server.json'), server: _server)));
  }

  Widget _overview(BuildContext context) {
    final server = _server;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SwitchListTile(
          title: const Text('Server läuft'),
          subtitle: Text(server != null && !_background
              ? 'Im Hintergrund nicht erlaubt: diese App offen lassen.'
              : 'Läuft mit Benachrichtigung auch im Hintergrund.'),
          value: server != null,
          onChanged: _busy ? null : _toggle,
        ),
        SwitchListTile(
          title: const Text('Mit Anmeldung'),
          subtitle: const Text('Nötig für Konten und Dev-Rechte. Vor dem Start wählen.'),
          value: _accounts,
          onChanged: server != null || _busy ? null : (v) => setState(() => _accounts = v),
        ),
        ListTile(
          leading: const Icon(Icons.settings_outlined),
          title: const Text('Einstellungen'),
          subtitle: const Text('Port, Karten- und Suchdienste'),
          onTap: _settings,
        ),
        if (_error != null)
          Card(child: ListTile(title: const Text('Fehler'), subtitle: Text(_error!))),
        if (server != null) ...[
          Card(
            child: Column(children: [
              _fact(Icons.timer_outlined, 'Laufzeit',
                  duration(DateTime.now().difference(server.monitor.started))),
              _fact(Icons.devices, 'Gegenstellen (5 min)', '${server.monitor.clients().length}'),
              _fact(Icons.swap_vert, 'Anfragen',
                  '${server.monitor.requestCount}, davon ${server.monitor.errorCount} fehlerhaft'),
              _fact(Icons.data_usage, 'Verkehr',
                  '↓${size(server.monitor.bytesIn)} ↑${size(server.monitor.bytesOut)}'),
              if (server.store case final SqliteStore store)
                _fact(Icons.storage, 'Eingetragene Automaten', '${store.count}'),
              if (server.store case final SqliteAccountStore store)
                _fact(Icons.hourglass_empty, 'Geräte ohne Rechte',
                    '${store.devDevices().where((d) => (d['rights'] as String).isEmpty).length}'),
              _fact(Icons.info_outline, 'Version', serverVersion),
            ]),
          ),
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
            title: const Text('Link zur Browser-Verwaltung kopieren'),
            subtitle: const Text('Nur im Browser dieses Handys. Nicht weitergeben.'),
            onTap: () => Clipboard.setData(ClipboardData(text: server.enableAdmin())),
          ),
        ],
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Unverschlüsselt. Nur im eigenen WLAN benutzen.'),
        ),
      ],
    );
  }

  Widget _fact(IconData icon, String label, String value) =>
      ListTile(dense: true, leading: Icon(icon), title: Text(label), trailing: Text(value));

  @override
  Widget build(BuildContext context) {
    final server = _server;
    const needsAccounts = Center(
        child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Dafür den Server mit Anmeldung starten.', textAlign: TextAlign.center)));
    final body = server == null
        ? _overview(context)
        : switch (_tab) {
            1 => NetworkPage(server: server),
            2 => LogPage(server: server),
            3 => server.store is SqliteAccountStore
                ? RightsPage(store: server.store as SqliteAccountStore)
                : needsAccounts,
            4 => ContentPage(store: server.store as SqliteStore),
            _ => _overview(context),
          };
    return Scaffold(
      appBar: AppBar(title: const Text('Vendifind Server (Test)')),
      body: body,
      bottomNavigationBar: server == null
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Übersicht'),
                NavigationDestination(icon: Icon(Icons.swap_vert), label: 'Netzwerk'),
                NavigationDestination(icon: Icon(Icons.article_outlined), label: 'Protokoll'),
                NavigationDestination(icon: Icon(Icons.key), label: 'Rechte'),
                NavigationDestination(icon: Icon(Icons.inventory_2_outlined), label: 'Inhalte'),
              ],
            ),
    );
  }
}
