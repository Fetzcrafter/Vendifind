/// Für den, auf dessen Handy der Server läuft: Betreiber-Anfragen prüfen.
library;

import 'package:flutter/material.dart';
import 'package:vendifind_server/vendifind_server.dart';

import '../vendi.dart';

class ClaimsScreen extends StatefulWidget {
  const ClaimsScreen({super.key, required this.store});

  final SqliteAccountStore store;

  @override
  State<ClaimsScreen> createState() => _ClaimsScreenState();
}

class _ClaimsScreenState extends State<ClaimsScreen> {
  @override
  Widget build(BuildContext context) {
    final claims = widget.store.claims();
    return Scaffold(
      appBar: AppBar(title: const Text('Betreiber-Anfragen')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Bestätige nur, wenn du sicher bist, dass die Person den Automaten '
              'wirklich betreibt, zum Beispiel nach einem Anruf oder Besuch.'),
          const SizedBox(height: 8),
          if (claims.isEmpty) const VendiNote('Gerade keine Anfragen.'),
          for (final c in claims)
            Card(
              child: ListTile(
                title: Text('${c['name']}'),
                subtitle: Text('${c['email']}\n${c['note']}\n'
                    '${c['status'] == 'approved' ? 'Bestätigt' : 'Wartet'}'),
                isThreeLine: true,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (c['status'] != 'approved')
                      IconButton(
                        tooltip: 'Bestätigen',
                        icon: const Icon(Icons.check),
                        onPressed: () =>
                            setState(() => widget.store.decideClaim(c['id'] as int, true)),
                      ),
                    IconButton(
                      tooltip: c['status'] == 'approved' ? 'Entziehen' : 'Ablehnen',
                      icon: const Icon(Icons.close),
                      onPressed: () =>
                          setState(() => widget.store.decideClaim(c['id'] as int, false)),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
