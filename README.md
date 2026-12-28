# Vendifind

Android-App (Flutter), die Verkaufs-, Geld- und andere Automaten auf einer Karte findet.

> **Frühe Testversion.** Es gibt noch keinen Server und kein Konto. Eigene Eingaben bleiben auf dem Gerät. Automaten und Läden kommen aus OpenStreetMap; erfundene Beispiele lassen sich zum Testen einblenden.

**Download:** die neueste APK unter [Releases](../../releases)

## Was die App kann

- Karte (OpenStreetMap) mit zusammengefassten Markern und eigenem Standort
- Automaten, Automatenkioske und 24/7-Läden automatisch aus OpenStreetMap laden und auf dem Gerät speichern
- Eigener Test-Server (PC oder in der App): siehe `server/README.md`.

Kategorien: Snack, Getränke, Lebensmittel, Kiosk, Laden 24/7, Tabak und Vape (18+, Selbstauskunft), Geld, Universal
- Ortssuche und Filter: geöffnet, verifiziert, Zahlungsart, Umkreis
- Automatenprofil mit Route, Preisen, Abstimmung und Leer/Defekt-Meldung
- Favoriten und eigene Automaten eintragen
- Hell/Dunkel, Material You, reduzierte Animationen
- Verstecktes Entwicklermenü mit Demos (Vorbestellung, Altersnachweis)

## Noch offen

Server (Supabase mit PostGIS), Anmeldung, gemeinsame Daten, Foto-Upload, Betreiberkonten und Moderation.

## Bauen

GitHub Actions baut die APK bei jedem Push auf `main` und `claude/**` ([Workflow](.github/workflows/apk.yml)) und legt sie als Vorab-Release ab. Der Ordner `android/` wird dabei erzeugt und liegt nicht im Repository.

Lokal, mit installiertem Flutter und Android-SDK:

```bash
flutter create --platforms=android --org de.fetzcrafter --project-name vendifind .
rm -f test/widget_test.dart
python3 ci/prepare_android.py
flutter pub get
flutter test
flutter build apk --release
```

Der Signierschlüssel unter `ci/` ist nur für Testversionen gedacht.

## Mitarbeit

Aufgaben werden im Trello-Board „Vendifind“ verteilt. Jede Aufgabe bekommt einen eigenen Branch und einen Pull Request, nie direkt auf `main`.

## Hinweise

Kartendaten © OpenStreetMap-Mitwirkende (ODbL). Die öffentlichen Kartenkacheln und die Adresssuche sind nur für Tests gedacht, nicht für den Echtbetrieb.

## Lizenz

[Apache 2.0](LICENSE)
