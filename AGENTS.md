# Arbeitsregeln für alle KIs

Aufgaben stehen im Trello-Board „Vendifind“; die Regeln dort gelten zuerst.

- Code: Claude 1, Claude 2, Codex, OpenCode. Brainstorming: ChatGPT, Gemini. Der Mensch testet und entscheidet.
- Nur Karten aus der eigenen Liste, von oben nach unten, eine gleichzeitig. Liste leer: passende Karte aus „Backlog“ holen.
- Eigener Branch (`claude/claude1-…`, `claude/claude2-…`, `codex/…`, `opencode/…`). Nie direkt auf main.
- Nur ändern, was zur Karte gehört. Anderes als neue Karte ins Backlog.
- Pull Request öffnen, Link und Stand an die Karte, dann nach „Testen“.
- Nie Passwörter, Schlüssel oder Tokens ins Repo oder ins Trello.

## Entscheidungen
- Flutter-App, Android zuerst; Deutschland zuerst, Start auf Deutsch.
- Kein Hoster: eigener Server (`server/`) mit PostgreSQL + PostGIS (`db/`), auf eigener Hardware mit DynDNS.
- Daten aus OpenStreetMap und eigenen Einträgen. Suchen ohne Konto; Anmeldung nur E-Mail + Passwort.
- Design: Schwarz/Grau mit weißen Akzenten, Material You, leichte Animationen, Funktion zuerst.
- App kostenlos, Budget 0 €.

## Prüfen
Jeder Push baut über GitHub Actions: APK (`apk.yml`), Server (`server.yml`), Datenbank (`db-test.yml`).
Protokolle liegen in den Zweigen `ci-logs` und `ci-logs-db`.
