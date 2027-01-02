/// „Lohnt sich der Weg?“: was andere zuletzt über diesen Automaten gemeldet haben.
library;

import 'package:flutter/material.dart';

import 'design.dart';
import 'services.dart';

/// Wird nach einer eigenen Meldung erhöht, damit die Karte neu lädt.
final freshnessChanged = ValueNotifier<int>(0);

enum Freshness { good, problem, old, unknown }

String ago(DateTime then, DateTime now) {
  final d = now.difference(then);
  if (d.inMinutes < 60) return 'gerade eben';
  if (d.inHours < 24) return d.inHours == 1 ? 'vor 1 Stunde' : 'vor ${d.inHours} Stunden';
  return d.inDays == 1 ? 'vor 1 Tag' : 'vor ${d.inDays} Tagen';
}

/// Meldungen gehen vor, sonst zählt die letzte Bestätigung. Nach 14 Tagen gilt sie als alt.
(Freshness, String) judge(Map<String, dynamic> details, DateTime now) {
  DateTime time(int ms) => DateTime.fromMillisecondsSinceEpoch(ms);
  final status = details['status'] as Map<String, dynamic>?;
  if (status != null && (status['count'] as int) > 0) {
    final n = status['count'] as int;
    final what = status['kind'] == 'broken' ? 'defekt' : 'leer';
    final who = n == 1 ? '1 Person meldet' : '$n Personen melden Probleme, zuletzt';
    return (Freshness.problem, '$who: $what (${ago(time(status['at'] as int), now)}).');
  }
  final last = (details['confirmations'] as Map<String, dynamic>?)?['last'] as int?;
  if (last == null) return (Freshness.unknown, 'Noch keine Rückmeldung. Warst du da?');
  final when = ago(time(last), now);
  return now.difference(time(last)).inDays < 14
      ? (Freshness.good, 'Zuletzt bestätigt $when.')
      : (Freshness.old, 'Letzte Bestätigung $when. Vielleicht veraltet.');
}

class FreshnessCard extends StatefulWidget {
  const FreshnessCard({super.key, required this.api, required this.machine});

  final DetailApi api;
  final String machine;

  @override
  State<FreshnessCard> createState() => _FreshnessCardState();
}

class _FreshnessCardState extends State<FreshnessCard> {
  (Freshness, String)? _result;

  @override
  void initState() {
    super.initState();
    freshnessChanged.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    freshnessChanged.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final result = judge(await widget.api.details(widget.machine), DateTime.now());
      if (mounted) setState(() => _result = result);
    } catch (_) {
      // Den Fehler zeigt schon der Bereich mit Preisen und Fotos.
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (result == null) return const SizedBox.shrink();
    final (kind, text) = result;
    final (color, icon) = switch (kind) {
      Freshness.good => (mint, Icons.check_circle),
      Freshness.problem => (const Color(0xFFF5A044), Icons.warning_amber_rounded),
      Freshness.old => (const Color(0xFF9A9CA6), Icons.history),
      Freshness.unknown => (const Color(0xFF9A9CA6), Icons.help_outline),
    };
    return DropIn(
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.6)),
        ),
        child: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Lohnt sich der Weg?', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text(text),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
