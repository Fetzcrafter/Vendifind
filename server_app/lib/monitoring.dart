import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:vendifind_server/vendifind_server.dart';

import 'format.dart';

/// Netzwerkverkehr: wer fragt was an. Inhalte werden nicht aufgezeichnet.
class NetworkPage extends StatefulWidget {
  const NetworkPage({super.key, required this.server});

  final VendifindServer server;

  @override
  State<NetworkPage> createState() => _NetworkPageState();
}

class _NetworkPageState extends State<NetworkPage> {
  bool _errorsOnly = false;

  @override
  Widget build(BuildContext context) {
    final m = widget.server.monitor;
    final shown = [
      for (final r in m.requests.reversed)
        if (!_errorsOnly || r.status >= 400) r
    ];
    return Column(
      children: [
        ListTile(
          title: Text('${m.requestCount} Anfragen, ${m.errorCount} abgelehnt oder fehlerhaft'),
          subtitle: Text('Empfangen ${size(m.bytesIn)}, gesendet ${size(m.bytesOut)}\n'
              'Gegenstellen (5 min): ${m.clients().isEmpty ? 'keine' : m.clients().join(', ')}'),
          trailing: FilterChip(
              label: const Text('Nur Fehler'),
              selected: _errorsOnly,
              onSelected: (v) => setState(() => _errorsOnly = v)),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final r = shown[i];
              return ListTile(
                dense: true,
                leading: Text('${r.status}',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: r.status >= 400 ? Theme.of(context).colorScheme.error : null)),
                title: Text('${r.method} ${r.path}'),
                subtitle: Text('${clock(r.at)} · ${r.client} · ${r.millis} ms · '
                    '↓${size(r.bytesIn)} ↑${size(r.bytesOut)}'),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Serverereignisse und das dauerhafte Protokoll der Freigaben.
class LogPage extends StatefulWidget {
  const LogPage({super.key, required this.server});

  final VendifindServer server;

  @override
  State<LogPage> createState() => _LogPageState();
}

class _LogPageState extends State<LogPage> {
  static const _filters = ['alle', 'warnung', 'fehler', 'freigaben'];
  String _filter = 'alle';
  String _search = '';

  List<String> _lines() {
    final store = widget.server.store;
    final lines = _filter == 'freigaben'
        ? [
            if (store is DevStore)
              for (final e in (store as DevStore).auditLog())
                '${day(DateTime.fromMillisecondsSinceEpoch(e['at'] as int))}  ${e['text']}'
          ]
        : [
            for (final e in widget.server.monitor.events.reversed)
              if (_filter == 'alle' || e.level == _filter)
                '${clock(e.at)}  ${e.level}  ${e.component}: ${e.message}'
          ];
    return [
      for (final line in lines)
        if (line.toLowerCase().contains(_search)) line
    ];
  }

  @override
  Widget build(BuildContext context) {
    final lines = _lines();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            decoration: InputDecoration(
              labelText: 'Suchen',
              suffixIcon: IconButton(
                  tooltip: 'Angezeigte Zeilen kopieren',
                  icon: const Icon(Icons.copy),
                  onPressed: () => Clipboard.setData(ClipboardData(text: lines.join('\n')))),
            ),
            onChanged: (v) => setState(() => _search = v.toLowerCase()),
          ),
        ),
        Wrap(spacing: 8, children: [
          for (final f in _filters)
            ChoiceChip(
                label: Text(f),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f)),
        ]),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: lines.length,
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: SelectableText(lines[i]),
            ),
          ),
        ),
      ],
    );
  }
}
