import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:vendifind_server/vendifind_server.dart';

/// Port und die Dienste, die verbundene Apps nutzen sollen.
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.file, required this.server});

  final File file;
  final VendifindServer? server;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final ServerConfig _config = ServerConfig.load(widget.file);
  late final _port = TextEditingController(text: '${_config.port}');
  late final _attribution = TextEditingController(text: _config.attribution);
  late final _services = {
    for (final key in serviceKeys.keys)
      key: TextEditingController(text: _config.services[key] ?? '')
  };
  final _errors = <String, String>{};

  @override
  void dispose() {
    _port.dispose();
    _attribution.dispose();
    for (final c in _services.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    _errors.clear();
    final port = int.tryParse(_port.text.trim());
    if (port == null || port < 1024 || port > 65535) _errors['port'] = '1024 bis 65535';
    for (final e in _services.entries) {
      final value = e.value.text.trim();
      final error = value.isEmpty ? null : checkService(e.key, value);
      if (error != null) _errors[e.key] = error;
    }
    if (_attribution.text.trim().length > 100) _errors['attribution'] = 'Höchstens 100 Zeichen';
    setState(() {});
    if (_errors.isNotEmpty) return;
    _config
      ..port = port!
      ..attribution = _attribution.text.trim()
      ..services.clear();
    for (final e in _services.entries) {
      final value = e.value.text.trim();
      if (value.isNotEmpty) _config.services[e.key] = value;
    }
    _config.save(widget.file);
    widget.server?.config = _config;
    widget.server?.monitor.log('info', 'einstellungen', 'Gespeichert');
    Navigator.pop(context);
  }

  void _tell(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _backup() async {
    final store = widget.server?.store;
    if (store is! SqliteStore) return;
    final temp = File('${widget.file.parent.path}/sicherung.tmp');
    try {
      store.backup(temp);
      final now = DateTime.now().toIso8601String().substring(0, 10);
      final target = await FilePicker.saveFile(
          fileName: 'vendifind-sicherung-$now.db', bytes: await temp.readAsBytes());
      if (target != null) {
        widget.server?.monitor.log('info', 'sicherung', 'Gespeichert');
        _tell('Sicherung gespeichert.');
      }
    } catch (e) {
      _tell('Sichern fehlgeschlagen: $e');
    } finally {
      if (temp.existsSync()) temp.deleteSync();
    }
  }

  Future<void> _restore() async {
    final temp = File('${widget.file.parent.path}/wiederherstellen.tmp');
    try {
      final picked = await FilePicker.pickFile();
      if (picked == null || !mounted) return;
      final sure = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Alle jetzigen Daten ersetzen?'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true), child: const Text('Ersetzen')),
          ],
        ),
      );
      if (sure != true) return;
      await temp.writeAsBytes(await picked.readAsBytes(), flush: true);
      SqliteStore.restore(temp, File('${widget.file.parent.path}/server.db'));
      _tell('Wiederhergestellt.');
    } on FormatException catch (e) {
      _tell(e.message);
    } catch (e) {
      _tell('Wiederherstellen fehlgeschlagen: $e');
    } finally {
      if (temp.existsSync()) temp.deleteSync();
    }
  }

  Widget _field(String key, TextEditingController controller, String label, [String? hint]) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: TextField(
          controller: controller,
          autocorrect: false,
          keyboardType: key == 'port' ? TextInputType.number : TextInputType.url,
          decoration: InputDecoration(
              labelText: label, helperText: hint, helperMaxLines: 2, errorText: _errors[key]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Einstellungen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field('port', _port, 'Port', 'Gilt ab dem nächsten Serverstart.'),
          const Text('Dienste für verbundene Apps. Leer = wie in der App eingebaut. '
              'Nur https, keine geheimen Schlüssel: Jeder Nutzer kann die Adressen sehen. '
              'Beachte die Nutzungsregeln des jeweiligen Dienstes.'),
          const SizedBox(height: 16),
          for (final e in serviceKeys.entries) _field(e.key, _services[e.key]!, e.value),
          _field('attribution', _attribution, 'Quellenangabe auf der Karte',
              'Nur falls dein Kartendienst das verlangt.'),
          FilledButton(onPressed: _save, child: const Text('Speichern')),
          const SizedBox(height: 24),
          Text('Datensicherung', style: Theme.of(context).textTheme.titleMedium),
          const Text('Die Sicherung enthält E-Mail-Adressen und Passwort-Hashes. '
              'Nur an einem sicheren Ort aufbewahren.'),
          ListTile(
            leading: const Icon(Icons.save_alt),
            title: const Text('Sicherung speichern'),
            subtitle: Text(widget.server == null
                ? 'Dafür den Server starten.'
                : 'Geht im laufenden Betrieb.'),
            enabled: widget.server != null,
            onTap: _backup,
          ),
          ListTile(
            leading: const Icon(Icons.restore),
            title: const Text('Sicherung wiederherstellen'),
            subtitle: Text(widget.server == null
                ? 'Ersetzt alle jetzigen Daten.'
                : 'Dafür den Server beenden.'),
            enabled: widget.server == null,
            onTap: _restore,
          ),
        ],
      ),
    );
  }
}
