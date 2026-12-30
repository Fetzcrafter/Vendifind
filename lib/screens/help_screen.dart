/// Frag Vendi: feste Antworten, die ohne Internet funktionieren. Keine KI.
library;

import 'package:flutter/material.dart';

import '../mascot.dart';

class HelpTopic {
  const HelpTopic(this.icon, this.question, this.answer, this.keywords);

  final IconData icon;
  final String question;
  final String answer;
  final String keywords;
}

const helpTopics = [
  HelpTopic(Icons.map_outlined, 'Wie finde ich Automaten?',
      'Auf der Karte erscheinen sie von selbst, wenn du nah genug heranzoomst. Unter „Suche“ kannst du nach Ort oder PLZ suchen und filtern.',
      'finden suchen karte ort plz filter'),
  HelpTopic(Icons.download_outlined, 'Die Karte ist leer. Was tun?',
      'Näher heranzoomen und auf „Neu laden“ tippen. Prüfe die Internetverbindung und ob oben ein Filter aktiv ist. Die Daten kommen aus OpenStreetMap, manche Gegenden sind lückenhaft.',
      'leer nichts keine automaten laden zoom filter'),
  HelpTopic(Icons.my_location, 'Wie nutze ich meinen Standort?',
      'Tippe auf der Karte auf den runden Knopf mit dem Zielkreuz und erlaube den Standort.',
      'standort gps position entfernung'),
  HelpTopic(Icons.add_location_alt_outlined, 'Ein Automat fehlt.',
      'Tippe auf der Karte auf den Knopf mit dem Plus-Pin, schiebe die Karte an die richtige Stelle und speichere.',
      'fehlt vorschlagen neu hinzufügen eintragen'),
  HelpTopic(Icons.euro, 'Preise und Fotos teilen',
      'Öffne einen Automaten. Mit verbundenem Server und Anmeldung kannst du Preise und Fotos teilen. Ohne Server bleiben Preise nur auf deinem Handy.',
      'preis foto bild teilen hochladen abstimmen daumen'),
  HelpTopic(Icons.dns_outlined, 'Server verbinden und anmelden',
      'Unter „Profil“ die Server-Adresse eintragen oder den Server auf diesem Handy starten. Danach dort registrieren oder anmelden.',
      'server konto anmelden registrieren passwort verbindung zeitüberschreitung wlan'),
  HelpTopic(Icons.favorite_border, 'Favoriten speichern',
      'Öffne einen Automaten und tippe oben rechts auf das Herz.',
      'favorit herz merken speichern'),
  HelpTopic(Icons.no_adult_content, 'Warum sehe ich keine Tabak-Automaten?',
      'Sie sind erst sichtbar, wenn du bestätigst, dass du volljährig bist. Tippe dazu auf den Tabak- oder Vape-Filter.',
      'tabak zigaretten vape alter 18 ausgeblendet'),
  HelpTopic(Icons.image_outlined, 'Sind die Bilder echt?',
      'Gezeichnete Bilder sind Symbolbilder, nicht das echte Produkt. Echte Fotos stammen von Nutzern.',
      'bild symbolbild echt zeichnung foto'),
  HelpTopic(Icons.lock_outline, 'Was passiert mit meinen Daten?',
      'Kein Tracking. Karte, Adresssuche und Automaten werden bei OpenStreetMap und Overpass abgefragt. Deine Einträge gehen nur an einen Server, den du selbst einträgst.',
      'daten datenschutz privat tracking löschen'),
];

/// Passende Themen, beste zuerst. Leere Eingabe zeigt alle.
List<HelpTopic> findHelp(String query) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'[^a-zäöüß0-9]+'))
      .where((w) => w.length > 1 && !const {'ich', 'die', 'der', 'das', 'wie', 'ist', 'ein'}.contains(w))
      .toList();
  if (words.isEmpty) return helpTopics;
  int score(HelpTopic t) {
    final text = '${t.question} ${t.keywords}'.toLowerCase();
    return words.where(text.contains).length;
  }

  return helpTopics.where((t) => score(t) > 0).toList()
    ..sort((a, b) => score(b).compareTo(score(a)));
}

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = findHelp(_query);
    return Scaffold(
      appBar: AppBar(title: const Text('Frag Vendi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VendiSays(
            found.isEmpty
                ? 'Das weiß ich noch nicht. Probier ein anderes Wort, zum Beispiel „Karte“ oder „Server“.'
                : 'Hallo, ich bin Vendi! Wobei hängst du? Tippe ein Stichwort oder such dir eine Frage aus.',
            mood: found.isEmpty ? Mood.think : Mood.wave,
            size: 76,
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'Stichwort eingeben',
              prefixIcon: const Icon(Icons.chat_bubble_outline),
              filled: true,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),
          for (final t in found)
            Card(
              key: ValueKey(t.question),
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                shape: const Border(),
                leading: Icon(t.icon, color: Theme.of(context).colorScheme.primary),
                title: Text(t.question, style: const TextStyle(fontWeight: FontWeight.w700)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [Text(t.answer)],
              ),
            ),
        ],
      ),
    );
  }
}
