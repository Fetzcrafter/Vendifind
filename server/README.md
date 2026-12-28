# Vendifind-Server (Test)

Speichert von Nutzern eingetragene Automaten und Meldungen in einer JSON-Datei.
Keine Anmeldung, keine Verschlüsselung: **nur im eigenen WLAN betreiben.**

## Starten
- Fertiges Programm aus dem Release `server-test-…` ausführen (Windows, Linux, macOS)
- oder mit Dart: `dart pub get && dart run bin/server.dart`
- oder in der App: Profil → Server → „Server auf diesem Handy starten“

Optionen: `--port 8080 --host 0.0.0.0 --data vendifind-daten.json`

## Schnittstelle
| Anfrage | Zweck |
|---|---|
| `GET /health` | läuft der Server? |
| `GET /machines?south=&west=&north=&east=` | Einträge (Ausschnitt optional) |
| `POST /machines` | `{id, name, category, lat, lon, description?, hours?}` |
| `POST /machines/{id}/reports` | `{text}` |
