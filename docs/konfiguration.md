
# Einstellungen / Configuration

Server-App: **Übersicht → Einstellungen**. PC: Datei `vendifind-server.json` neben dem Server (oder `--config <Datei>`):

```json
{ "port": 8080, "searchUrl": "https://suche.example/search", "tileUrl": "https://karten.example/{z}/{x}/{y}.png", "overpassUrl": "https://overpass.example/api/interpreter", "attribution": "" }
```

Fehlende Einträge nutzt die App wie eingebaut. Verbundene Apps übernehmen die Adressen beim Abgleich. Nur https.

English: set port and map, search and loading services in the server app (Overview → Settings) or in the JSON file. Missing entries keep the built-in services. Connected apps apply them on sync. https only.
