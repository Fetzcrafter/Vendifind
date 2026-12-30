import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../art.dart';
import '../design.dart';
import '../mascot.dart';
import '../models.dart';
import '../services.dart';
import '../widgets.dart';
import 'detail_screen.dart';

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
      return ListTile(
        leading: const Icon(Icons.cloud_off),
        title: Text(_error!),
        trailing: TextButton(onPressed: _load, child: const Text('Erneut')),
      );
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
        for (final p in products)
          Card(
            child: ListTile(
              leading: ProductArt(artFor(p['name'] as String), size: 48),
              title: Text('${p['name']} · ${formatPrice((p['price'] as num).toDouble())}'),
              subtitle: const Text('Vom Server'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  vote(p, 1, Icons.thumb_up, Icons.thumb_up_outlined, '${p['up']}'),
                  vote(p, -1, Icons.thumb_down, Icons.thumb_down_outlined, '${p['down']}'),
                ],
              ),
            ),
          ),
        if (products.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: VendiSays('Noch keine Preise. Sei die erste Person!', mood: Mood.think),
          ),
        OutlinedButton.icon(
          onPressed: _addPrice,
          icon: const Icon(Icons.add),
          label: const Text('Produkt oder Preis teilen'),
        ),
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
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                ProductArt(artForCategory(widget.machine.category), size: 90),
                const SizedBox(width: 12),
                const Expanded(child: Text('Symbolbild. Es gibt noch kein echtes Foto.')),
              ],
            ),
          ),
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
