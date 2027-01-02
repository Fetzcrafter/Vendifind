
# Einstellungen / Configuration

Server-App: **Übersicht → Einstellungen**. PC: Datei `vendifind-server.json` neben dem Server (oder `--config <Datei>`):

```json
{ "port": 8080, "searchUrl": "https://suche.example/search", "tileUrl": "https://karten.example/{z}/{x}/{y}.png", "overpassUrl": "https://overpass.example/api/interpreter", "attribution": "" }
```

Fehlende Einträge nutzt die App wie eingebaut. Verbundene Apps übernehmen die Adressen beim Abgleich. Nur https.

English: set port and map, search and loading services in the server app (Overview → Settings) or in the JSON file. Missing entries keep the built-in services. Connected apps apply them on sync. https only.

## Sicherung / Backup

Server-App: **Einstellungen → Datensicherung** (Sichern bei laufendem, Wiederherstellen bei beendetem Server). PC: `--data daten.db --backup kopie.db` und `--restore kopie.db`. PostgreSQL: `pg_dump` / `pg_restore`. Die Sicherung enthält E-Mail-Adressen und Passwort-Hashes; die Einstellungsdatei ist nicht enthalten.

English: Settings → backup in the server app, or `--backup` / `--restore` on a PC (restore with the server stopped). Use `pg_dump` for PostgreSQL. Backups contain e-mail addresses and password hashes; the settings file is not included.
