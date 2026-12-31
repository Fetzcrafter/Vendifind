import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../design.dart';
import '../models.dart';
import '../services.dart';
import '../widgets.dart';
import 'detail_screen.dart';
import '../art.dart';
import '../vendi.dart';

/// Geteilte Preise, Bestätigungen und Fotos vom Server.
class ServerDetails extends StatefulWidget {
  const ServerDetails(
      {super.key, required this.machine, required this.api, required this.canShare});

  final Machine machine;
  final DetailApi api;

  /// false = erst anmelden; Lesen geht trotzdem.
  final bool canShare;

  @override
  State<ServerDetails> createState() => _ServerDetailsState();
}

class _ServerDetailsState extends State<ServerDetails> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await widget.api.details(widget.machine.id);
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  /// Führt eine Änderung aus und lädt neu.
  Future<void> _run(Future<void> Function() action) async {
    if (!widget.canShare) {
      showMessage(context, 'Zum Mitmachen unter Profil anmelden.');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) showMessage(context, errorText(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _addPrice() async {
    if (!widget.canShare) return _run(() async {});
    final p = await askPrice(context);
    if (p != null) await _run(() => widget.api.addProduct(widget.machine.id, p.name, p.price));
  }

  Future<void> _claim() async {
    var note = '';
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Das ist mein Automat'),
        content: TextField(
          maxLength: 200,
          maxLines: 3,
          onChanged: (v) => note = v,
          decoration: const InputDecoration(
              labelText: 'Woran erkennt man das?',
              helperText: 'Der Server-Inhaber sieht diesen Text und deine E-Mail.',
              helperMaxLines: 2),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Anfragen')),
        ],
      ),
    );
    if (send == true && mounted) {
      await _run(() => widget.api.claim(widget.machine.id, widget.machine.name, note));
    }
  }

  Future<void> _removePrice(Map<String, dynamic> p) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Preis entfernen?'),
        content: Text('${p['name']}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false), child: const Text('Abbrechen')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Entfernen')),
        ],
      ),
    );
    if (yes == true && mounted) await _run(() => widget.api.deleteProduct(p['id'] as int));
  }

  Future<void> _addPhoto() async {
    if (!widget.canShare) return _run(() async {});
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Foto aufnehmen'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Aus der Galerie'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    // Verkleinern spart Platz; dabei entsteht ein JPEG.
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 80);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) await _run(() => widget.api.addPhoto(widget.machine.id, bytes));
  }

  Future<void> _showPhoto(int id, bool mine) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Image.network(widget.api.photoUrl(id),
            headers: widget.api.headers, loadingBuilder: imageProgress),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(mine ? 'Löschen' : 'Melden')),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Schließen')),
        ],
      ),
    );
    if (remove == true && mounted) {
      await _run(() => mine ? widget.api.deletePhoto(id) : widget.api.reportPhoto(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (_error != null) {
      return VendiNote(_error!,
          mood: Mood.sad, action: TextButton(onPressed: _load, child: const Text('Erneut')));
    }
    if (data == null) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: VendLoader(label: 'Wird vom Server geladen …')),
      );
    }

    final products = (data['products'] as List).cast<Map<String, dynamic>>();
    final photos = (data['photos'] as List).cast<Map<String, dynamic>>();
    final confirmations = (data['confirmations'] as Map<String, dynamic>)['count'] as int;

    Widget vote(Map<String, dynamic> p, int value, IconData on, IconData off, String count) {
      final mine = p['mine'] == value;
      return TextButton.icon(
        onPressed: () => _run(() => widget.api.vote(p['id'] as int, mine ? 0 : value)),
        icon: Icon(mine ? on : off, size: 18),
        label: Text(count),
      );
    }

    Widget photoVote(Map<String, dynamic> p, int value, IconData on, IconData off, String key) {
      final mine = p['vote'] == value;
      return TextButton.icon(
        style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(56, 40)),
        onPressed: () => _run(() => widget.api.votePhoto(p['id'] as int, mine ? 0 : value)),
        icon: Icon(mine ? on : off, size: 18),
        label: Text('${p[key] ?? 0}'),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LoadingBar(busy: _busy),
        if (data['operator']?['verified'] == true)
          const Chip(avatar: Icon(Icons.verified, size: 18), label: Text('Betreiber bestätigt')),
        for (final p in products)
          Card(
            child: ListTile(
              leading: ProductArt(name: p['name'] as String, category: widget.machine.category),
              title: Text('${p['name']} · ${formatPrice((p['price'] as num).toDouble())}'),
              subtitle: Text([
                p['operator'] == true ? 'Vom Betreiber' : 'Vom Server',
                if (p['removable'] == true) 'antippen zum Entfernen',
              ].join(' · ')),
              onTap: p['removable'] == true ? () => _removePrice(p) : null,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  vote(p, 1, Icons.thumb_up, Icons.thumb_up_outlined, '${p['up']}'),
                  vote(p, -1, Icons.thumb_down, Icons.thumb_down_outlined, '${p['down']}'),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: _addPrice,
          icon: const Icon(Icons.add),
          label: const Text('Produkt oder Preis teilen'),
        ),
        // Nur mit Konto, und nur wenn der Server Anfragen kennt.
        if (widget.api.token.isNotEmpty && data['operator'] != null)
          switch (data['operator']['mine']) {
            'approved' => const Text('Du pflegst diesen Automaten als Betreiber.'),
            'pending' => const Text('Deine Betreiber-Anfrage wartet auf Bestätigung.'),
            _ => TextButton.icon(
                onPressed: _claim,
                icon: const Icon(Icons.storefront_outlined),
                label: const Text('Das ist mein Automat'),
              ),
          },
        if (confirmations > 0)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(confirmations == 1
                ? '1 Person hat die Angaben bestätigt.'
                : '$confirmations Personen haben die Angaben bestätigt.'),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Text('Fotos', style: Theme.of(context).textTheme.titleMedium),
        ),
        if (photos.isEmpty)
          const VendiNote('Noch kein Foto. Magst du das erste machen?', mood: Mood.wave),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in photos)
              SizedBox(
                width: 140,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => _showPhoto(p['id'] as int, p['mine'] as bool),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.network(
                          widget.api.photoUrl(p['id'] as int),
                          loadingBuilder: imageProgress,
                          headers: widget.api.headers,
                          width: 140,
                          height: 140,
                          cacheWidth: 420,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        photoVote(p, 1, Icons.thumb_up, Icons.thumb_up_outlined, 'up'),
                        photoVote(p, -1, Icons.thumb_down, Icons.thumb_down_outlined, 'down'),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: _busy ? null : _addPhoto,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: const Text('Foto teilen'),
        ),
      ],
    );
  }
}
