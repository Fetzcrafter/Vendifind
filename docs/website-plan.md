# Website und Web-App: Plan (Vorschlag, 29.12.2026)

## Deutsch

### Ziel
- **Website:** kurz erklären, was Vendifind ist, APK-Download, Datenschutz, Impressum.
- **Web-App:** Karte, Suche und Automatendetails im Browser, ohne Installation (auch iPhone).

### Vorschlag
Alles liefert **dein eigener Server** aus: `/` = Website (einfache HTML-Seiten), `/app/` = Web-App, `/api/` = Daten.
Davor Caddy für HTTPS mit deinem DynDNS-Namen. Kein Hoster, keine Zusatzkosten, und Browser-Sperren zwischen verschiedenen Adressen (CORS) entfallen.

Die Web-App kommt aus demselben Flutter-Code wie die Android-App, also keine zweite App zu pflegen.

| | Eigener Server (Vorschlag) | Kostenloser Seiten-Hoster |
|---|---|---|
| Unabhängig | ja | nein |
| Erreichbarkeit | nur wenn dein Gerät läuft | hoch |
| Deine IP-Adresse | über DynDNS sichtbar | verborgen |
| Aufwand | Router und HTTPS einrichten | gering |

GitHub Pages geht mit einem privaten Repo im Gratis-Tarif nicht.

### Schritte
1. **Probe-Build:** `flutter build web` im CI. Bekanntes Hindernis: `lib/state.dart` und das Server-Paket nutzen `dart:io`; der Handy-Server und der Hintergrunddienst müssen für das Web abgetrennt werden. Ob alle Pakete im Web laufen, zeigt erst der Build.
2. **Web-App nur zum Lesen** (Karte, Suche, Details), breite Darstellung für PC.
3. **Server liefert Dateien aus** und bekommt die Pfade oben.
4. **Website** mit Datenschutz und Impressum.
5. **Anmeldung und Eintragen im Web**, erst nach den offenen Sicherheitspunkten.

### Vor der Veröffentlichung nötig
- Impressum und Datenschutzerklärung (bitte fachlich prüfen lassen).
- Ein Kartenanbieter bzw. eine Nutzung, die die OpenStreetMap-Regeln erlauben.
- HTTPS, Sicherungen, die Punkte aus der Server-Gegenprüfung.
- Entscheidung, wie Tabak- und Vape-Automaten öffentlich gezeigt werden.

### Deine Entscheidungen
1. Eigener Server für die Website – ja oder nein?
2. Domain: kostenloser DynDNS-Name oder eigene Domain (kostet jährlich)?
3. Web-App zuerst nur lesend?

## English
**Goal:** a small website (what it is, APK download, privacy, legal notice) and a web app (map, search, details) built from the same Flutter code.
**Proposal:** your own server delivers `/` (website), `/app/` (web app) and `/api/` (data), with Caddy providing HTTPS on your DynDNS name. No hoster, no extra cost, no cross-origin issues. Downside: reachable only while your device runs, and your IP is exposed.
**Steps:** (1) trial `flutter build web` in CI – `dart:io` usage in `lib/state.dart` and the server package must be separated first; (2) read-only web app; (3) server serves static files; (4) website with legal pages; (5) sign-in on the web after the open security items.
**Required before going public:** legal notice and privacy policy, a map tile source permitted by OpenStreetMap policy, HTTPS, backups, the security review items, a decision on showing tobacco/vape machines.
**Open decisions:** own server yes/no; DynDNS name or paid domain; read-only first?
