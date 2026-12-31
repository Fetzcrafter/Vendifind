# VendiFind – Bestandsaufnahme / Inventory

[Deutsch](#deutsch) · [English](#english)

## Deutsch

Stand: 31.12.2026, Code-Stand `09984ac` (`claude/claude2-admin`, enthält alle Arbeitszweige außer dem doppelten `claude1-vendi`). Erstellt von Claude 2.

**Lesart:** „funktioniert“ = durch automatische Tests oder den Inhaber belegt (Spalte Tests, „teilweise“ = nur ein Teil davon). „fehlerhaft“ = beim Lesen des Codes gefunden, nicht am Gerät nachgestellt. CI-Lauf 27 (APK) und DB-Test 12 waren erfolgreich. In dieser Bestandsaufnahme wurde nichts am Gerät getestet. Laut Trello-Verlauf (31.12., Eintrag von Claude 1) hat der Inhaber bestätigt, dass alles läuft; daraufhin wurden 14 Karten nach „Fertig“ verschoben. Welche Funktion dabei wie geprüft wurde, ist nicht festgehalten.

### App

| Funktion | Implementierung | Status | Tests | Abhängigkeiten | Daten | Einstufung | Begründung | Offen |
|---|---|---|---|---|---|---|---|---|
| Karte, Marker, Cluster | vorhanden | funktioniert | teilweise | OSM-Kacheln | – | Public nach Fix | Kernfunktion | Kartenanbieter für den Betrieb festlegen |
| Eigener Standort | vorhanden | ungetestet | keine | Berechtigung, GPS | Arbeitsspeicher | Public | Grundfunktion | Gerätetest |
| Ortssuche | vorhanden | ungetestet | keine | Nominatim | – | Public nach Fix | Grundfunktion | Anbieter für den Betrieb |
| Filter: Kategorie, Umkreis | vorhanden | funktioniert | Auto | keine | lokal | Public | getestet | Filter werden nicht gespeichert |
| Filter: jetzt geöffnet | teilweise | funktioniert | Auto | OSM-Zeiten | – | Public | nur 24/7 und HH:MM-HH:MM | weitere OSM-Formate |
| Filter: Zahlungsart | teilweise | fehlerhaft | keine | OSM-Tags | – | Public nach Fix | „Handy“ findet nie echte Einträge | Handy-Zahlung auslesen oder Auswahl entfernen |
| Filter: Betreiber verifiziert | teilweise | fehlerhaft | keine | Betreiberkonten | Server | Public nach Fix | SQLite-Server liefert immer verified=false | bestätigte Anfragen in die Liste übernehmen; Text „(Beispiel)“ entfernen |
| Automaten aus OpenStreetMap + Cache | vorhanden | funktioniert | teilweise | Overpass | lokal | Public nach Fix | Zuordnung und Cache getestet, Abruf nicht | Nutzungsbedingungen prüfen, eigener Anbieter/Import |
| Automat vorschlagen | vorhanden | funktioniert | Auto | keine | synchronisiert | Public | Kernfunktion | eigene Einträge nicht änderbar/löschbar |
| Automatenprofil + Route (Google Maps extern) | vorhanden | ungetestet | teilweise | Browser/Karten-App | – | Public | Grundfunktion | Gerätetest |
| Google-Maps-Karte in der App | fehlend | – | keine | API-Schlüssel, Kosten | – | Entscheidung Inhaber | nur Routen-Link vorhanden | wird sie überhaupt gebraucht? |
| Herkunft und Verifizierung | teilweise | fehlerhaft | keine | keine | – | Public nach Fix | Herkunft wird angezeigt, Verifizierung siehe oben | einheitliches Modell |
| Favoriten lokal | vorhanden | funktioniert | teilweise | keine | lokal | Public | Grundfunktion | – |
| Favoriten synchronisieren | teilweise | fehlerhaft | Auto | Konto | synchronisiert | Public nach Fix | ohne Netz entfernte Favoriten kommen beim nächsten Anmelden zurück | Warteschlange; Konfliktregel entscheidet der Inhaber |
| Preise und Abstimmung ohne Server | vorhanden | ungetestet | teilweise | keine | lokal | Public nach Fix | lokal nutzbar, wird nie an den Server übertragen | Übertragung oder klarer Hinweis |
| Preise und Abstimmung mit Server | vorhanden | funktioniert | Auto | SQLite-Server | Server | Public | getestet | PostgreSQL fehlt |
| „Alles stimmt“, Leer/Defekt, „Lohnt sich der Weg?“ | vorhanden | funktioniert | Auto | Server zum Teilen | synchronisiert | Public | getestet | Meldungen ohne Netz werden nicht nachgesendet |
| Fotos: hochladen, ansehen, bewerten, melden, eigene löschen | vorhanden | funktioniert | Auto | SQLite-Server, Kamera/Galerie | Server | Public | Server getestet; Kamera am Gerät nicht belegt | Gesamtgrenze 300 Fotos; PostgreSQL fehlt |
| Registrierung, Anmeldung, Passwort ändern, Konto löschen | vorhanden | funktioniert | Auto + Inhaber am Gerät | Server, HTTPS | Server | Public nach Fix | getestet; ohne HTTPS nur im Heimnetz | HTTPS am Server; keine Passwort-vergessen-Funktion; Token unverschlüsselt gespeichert |
| Betreiber-Anfrage und Preispflege | vorhanden | funktioniert | Auto | Konto, SQLite | Server | Public | getestet; Prüfung der Person ist manuell | Prüfverfahren festlegen |
| Server eintragen und Abgleich | teilweise | funktioniert | Auto + Inhaber am Gerät | Server | synchronisiert | Entscheidung Inhaber | öffentlich braucht es eine feste Serveradresse | DynDNS-Name, HTTPS, Voreinstellung |
| Server auf diesem Handy | vorhanden | funktioniert | Auto + Inhaber am Gerät | Vordergrunddienst | Server | Dev | Testwerkzeug, Testautomat immer an | nach Dev verschieben (Vorschlag) |
| Design, Themes, Animationen, Vendi, Hilfe | vorhanden | funktioniert | teilweise | keine | lokal | Public | fertig | Gerätetest, Barrierefreiheit |
| 18+-Bestätigung (Selbstauskunft) | vorhanden | funktioniert | Auto | keine | lokal | Entscheidung Inhaber | reine Selbstauskunft | rechtlich klären |
| Beispielautomaten (Schalter im Profil) | vorhanden | simuliert | teilweise | keine | lokal | Dev | erfundene Daten sind öffentlich erreichbar | nach Dev verschieben |
| Testautomat: reservieren, bezahlen, Code, Punkte | vorhanden | simuliert | Auto | Simulator | Arbeitsspeicher | Dev | kein echtes Geld | am öffentlichen Server abschalten |
| Demos: Vorbestellung, Alter, Überraschung, Geschmack, Stempel | vorhanden | simuliert | teilweise | keine | lokal | Dev | Demo | Vision-Schalter bleibt nach „Menü sperren“ aktiv; Demo-Knöpfe auch nach Neustart sichtbar |
| Entwicklerzugang | teilweise | fehlerhaft | Auto | keine | lokal | Dev | ein festes Passwort für alle (nur Hash im Code): widerspricht Auftrag §5.2 | serverseitige Rechte je Person und Gerät |
| Debug-/Leistungsanzeige, Fehlerprotokoll, Daten löschen | vorhanden | ungetestet | keine | keine | Arbeitsspeicher | Dev | Werkzeuge; Datenlöschung sollte auch öffentlich sein | „Daten löschen“ ins Profil |
| Offline-Nutzung | teilweise | ungetestet | keine | Cache | lokal | Public nach Fix | gespeicherte Daten bleiben; keine allgemeine Sync-Warteschlange | Kartenkacheln offline, Warteschlange |
| Datenschutzerklärung und Impressum | fehlend | – | keine | Angaben des Inhabers | – | Entscheidung Inhaber | nur kurzer, veralteter Testtext | Release-Blocker |
| Update-Hinweis, geteilte APK, Live-Updates | fehlend | – | keine | keine | – | Entscheidung Inhaber | offene Trello-Karte / Wunsch | Umfang entscheiden |

### Server

| Funktion | Implementierung | Status | Tests | Abhängigkeiten | Daten | Einstufung | Begründung | Offen |
|---|---|---|---|---|---|---|---|---|
| Automaten, Meldungen, Konten (SQLite) | vorhanden | funktioniert | Auto | SQLite | Server | Public | getestet | Liste ohne Ausschnitt, max. 5000 |
| Automaten, Meldungen, Konten (PostgreSQL) | vorhanden | funktioniert | Auto | PostGIS | Server | Public | CI-Test mit echter Datenbank | mehr Testfälle |
| Preise, Stimmen, Status, Fotos, Favoriten, Betreiber (PostgreSQL) | fehlend | – | keine | Schema teils vorhanden | Server | Entscheidung Inhaber | Projektentscheidung nennt PostgreSQL | umsetzen oder SQLite für Release 1 freigeben |
| Sicherheit: PBKDF2, Token-Hashes, Ratenbegrenzung, Größenlimits, Foto-Metadaten | vorhanden | funktioniert | teilweise | keine | Server | Public | vorhanden; keine externe Prüfung | Ratenbegrenzung nur im Speicher |
| HTTPS / DynDNS-Betrieb | fehlend | – | keine | Proxy, Zertifikat | – | Entscheidung Inhaber | Server spricht nur HTTP | Release-Blocker für Internetbetrieb |
| A Dashboard | fehlend | – | keine | keine | – | Dev | Auftrag §6.2 | bauen |
| B Live-Protokoll | fehlend | – | keine | keine | – | Dev | nur Ausgabe auf stderr | strukturiertes Protokoll ohne Geheimnisse |
| C Netzwerkmonitor | fehlend | – | keine | B | – | Dev | Auftrag §6.2 | bauen |
| D Konfiguration, Backup/Restore | teilweise | ungetestet | keine | keine | Server | Dev | nur Startparameter | geprüfte Konfiguration, Sicherung |
| E Benutzerverwaltung | fehlend | – | keine | Konten | Server | Dev | Auftrag §6.2 | bauen |
| F Geräteverwaltung, Dev-Freigaben | fehlend | – | keine | E | Server | Dev | keine Geräteregistrierung | bauen |
| Verwaltung: Anfragen, Meldungen, Fotos, Automaten | vorhanden | funktioniert | Auto | SQLite, nur lokaler Rechner | Server | Dev | API getestet, Seite nicht im Browser geprüft | Browser-Test; nur 100 neueste Automaten |
| Start/Stopp, Robustheit | teilweise | ungetestet | teilweise | keine | Server | Public nach Fix | kein Signal-Handling, kein Wiederverbinden-Test | Fehlerfälle testen (DB weg, voll, parallel) |
| Server-App (Android) | vorhanden | ungetestet | keine | Vordergrunddienst | Server | Dev | Testautomat immer an | Simulator schaltbar machen |

### Plattformen

- **Android App:** Code ja · Build in CI ja · Start: vom Inhaber genutzt (frühere Testversion) · aktuelle Version nicht am Gerät belegt
- **Android Server-App:** Code ja · Build in CI ja · Verbindung vom Inhaber bestätigt (frühere Version)
- **Linux, Windows (nur Server):** Build ja · Start in CI mit /health geprüft · nicht auf echter Hardware belegt
- **macOS (nur Server):** nur Handstart des Workflows · nicht geprüft
- **Desktop-/iOS-App:** nicht vorhanden

### Release-Blocker

1. Die APKs sind mit einem Testschlüssel signiert, der im öffentlichen Repo liegt. Nötig: eigener Release-Schlüssel als GitHub-Secret. Ein Schlüsselwechsel erzwingt eine Neuinstallation.
2. Datenschutzerklärung und Impressum fehlen. Die Angaben kann nur der Inhaber liefern.
3. Entwicklerzugang mit festem Passwort für alle; Test- und Demofunktionen im öffentlichen Teil.
4. Kein HTTPS und keine feste Serveradresse.
5. Öffentliche OSM-, Nominatim- und Overpass-Dienste sind im Code als „nur Testversion“ vermerkt.
6. Verwaltung A, B, C, E, F fehlt.
7. CI veröffentlicht alles als Pre-Release mit Testtexten; der Auftrag verlangt einen regulären Release.
8. main enthält nur PR #1 und #2; die spätere Arbeit liegt in offenen, gestapelten Pull Requests.

### Entscheidungen des Inhabers

1. Welches Repository gilt? Der Auftrag nennt dtonk431/VendiFind. Dort liegt ein Kotlin-Prototyp (letzter Commit 17.08.2025, Firebase und Google Maps). Die Flutter-App liegt in Fetzcrafter/Vendifind. Empfehlung: Fetzcrafter.
2. Dürfen die gestapelten PRs der Reihe nach in main gemergt werden? Empfehlung: ja, vor Phase 3.
3. Erster Release mit SQLite, PostgreSQL später? Oder erst PostgreSQL vervollständigen? (Die bisherige Entscheidung nennt PostgreSQL.)
4. Läuft zum Release ein eigener öffentlicher Server (DynDNS + HTTPS), oder startet die App ohne voreingestellten Server?
5. Impressums- und Datenschutzangaben (bitte nicht in Chat oder Repo schreiben, bevor sie zur Veröffentlichung bestimmt sind).

### Nächste Schritte (Vorschlag)

1. Sofort ohne Entscheidung: die gefundenen Fehler beheben, Demo- und Testfunktionen aus dem öffentlichen Teil nehmen, Release- und Test-Build trennen.
2. Danach: Rechte je Person und Gerät am Server, Verwaltung A–F.
3. Zum Schluss: Tests auf echten Geräten, Signierschlüssel, Datenschutz/Impressum, regulärer Release.

## English

As of 2026-12-31, code state `09984ac` (`claude/claude2-admin`, contains all work branches except the duplicate `claude1-vendi`). Written by Claude 2.

**Reading:** "works" = backed by automated tests or the owner (column Tests, "partial" = only part of it). "faulty" = found by reading the code, not reproduced on a device. CI run 27 (APK) and DB test 12 succeeded. Nothing was tested on a device during this inventory. The Trello history (31 Dec, entry by Claude 1) records that the owner confirmed everything runs, after which 14 cards were moved to Done. It does not record which function was checked how.

### App

| Function | Implementation | Status | Tests | Dependencies | Data | Release | Reason | Open |
|---|---|---|---|---|---|---|---|---|
| Map, markers, clusters | present | works | partial | OSM tiles | – | Public after fix | core | choose production map provider |
| Own location | present | untested | none | permission, GPS | memory | Public | basic | device test |
| Place search | present | untested | none | Nominatim | – | Public after fix | basic | production provider |
| Filters: category, radius | present | works | auto | none | local | Public | tested | filters not persisted |
| Filter: open now | partial | works | auto | OSM hours | – | Public | only 24/7 and HH:MM-HH:MM | more OSM formats |
| Filter: payment | partial | faulty | none | OSM-Tags | – | Public after fix | "Handy" never matches real entries | parse mobile payment or remove chip |
| Filter: operator verified | partial | faulty | none | operator accounts | server | Public after fix | SQLite server always returns verified=false | include approved claims; remove "(Beispiel)" label |
| Machines from OpenStreetMap + cache | present | works | partial | Overpass | local | Public after fix | mapping and cache tested, fetching not | check usage terms, own provider/import |
| Suggest a machine | present | works | auto | none | synced | Public | core | own entries cannot be edited/deleted |
| Machine page + route (external Google Maps) | present | untested | partial | browser/maps app | – | Public | basic | device test |
| Google Maps inside the app | missing | – | none | API key, cost | – | Owner decision | only route link exists | is it needed at all? |
| Source and verification | partial | faulty | none | none | – | Public after fix | source shown, verification see above | one consistent model |
| Favourites (local) | present | works | partial | none | local | Public | basic | – |
| Favourite sync | partial | faulty | auto | account | synced | Public after fix | favourites removed offline return at next sign-in | queue; owner decides conflict rule |
| Prices and votes without server | present | untested | partial | none | local | Public after fix | usable locally, never uploaded | upload or clear notice |
| Prices and votes with server | present | works | auto | SQLite server | server | Public | tested | PostgreSQL missing |
| Confirm, empty/broken, freshness card | present | works | auto | server for sharing | synced | Public | tested | offline reports are not resent |
| Photos: upload, view, vote, report, delete own | present | works | auto | SQLite server, camera/gallery | server | Public | server tested; camera on device not proven | 300 photo cap; PostgreSQL missing |
| Register, sign in, change password, delete account | present | works | auto + owner on device | Server, HTTPS | server | Public after fix | tested; without HTTPS home network only | HTTPS on server; no password reset; token stored unencrypted |
| Operator claim and price upkeep | present | works | auto | account, SQLite | server | Public | tested; identity check is manual | define verification process |
| Server address and sync | partial | works | auto + owner on device | Server | synced | Owner decision | a public release needs a fixed server address | DynDNS name, HTTPS, default |
| Server on this phone | present | works | auto + owner on device | foreground service | server | Dev | test tool, simulator always on | move to Dev (proposal) |
| Design, themes, animations, Vendi, help | present | works | partial | none | local | Public | done | device test, accessibility |
| 18+ self-declaration | present | works | auto | none | local | Owner decision | self-declaration only | clarify legally |
| Sample machines (profile switch) | present | simulated | partial | none | local | Dev | invented data is publicly reachable | move to Dev |
| Test machine: reserve, pay, code, points | present | simulated | auto | Simulator | memory | Dev | no real money | disable on public server |
| Demos: preorder, age, surprise, taste, stamps | present | simulated | partial | none | local | Dev | demo | vision switch survives "lock"; demo buttons stay after restart |
| Developer access | partial | faulty | auto | none | local | Dev | one fixed password for everyone (hash in code): violates mandate §5.2 | server-side rights per user and device |
| Debug/perf overlay, error log, clear data | present | untested | none | none | memory | Dev | tools; data wipe should also be public | add data wipe to profile |
| Offline use | partial | untested | none | Cache | local | Public after fix | cached data stays; no general sync queue | offline tiles, queue |
| Privacy policy and imprint | missing | – | none | owner details | – | Owner decision | only a short outdated test text | release blocker |
| Update notice, split APK, live updates | missing | – | none | none | – | Owner decision | open card / wish | decide scope |

### Server

| Function | Implementation | Status | Tests | Dependencies | Data | Release | Reason | Open |
|---|---|---|---|---|---|---|---|---|
| Machines, reports, accounts (SQLite) | present | works | auto | SQLite | server | Public | tested | list without area, max 5000 |
| Machines, reports, accounts (PostgreSQL) | present | works | auto | PostGIS | server | Public | CI test with real database | more test cases |
| Prices, votes, status, photos, favourites, operators (PostgreSQL) | missing | – | none | schema partly exists | server | Owner decision | project decision names PostgreSQL | implement or approve SQLite for release 1 |
| Security: PBKDF2, token hashes, rate limits, size limits, photo metadata | present | works | partial | none | server | Public | present; no external audit | rate limits in memory only |
| HTTPS / DynDNS operation | missing | – | none | proxy, certificate | – | Owner decision | server speaks HTTP only | blocker for internet use |
| A Dashboard | missing | – | none | none | – | Dev | mandate §6.2 | build |
| B Live log | missing | – | none | none | – | Dev | stderr output only | structured log without secrets |
| C Network monitor | missing | – | none | B | – | Dev | mandate §6.2 | build |
| D Configuration, backup/restore | partial | untested | none | none | server | Dev | start flags only | validated config, backup |
| E User management | missing | – | none | Konten | server | Dev | mandate §6.2 | build |
| F Device management, Dev grants | missing | – | none | E | server | Dev | no device registration | build |
| Admin: claims, reports, photos, machines | present | works | auto | SQLite, local machine only | server | Dev | API tested, page not tried in a browser | browser test; newest 100 machines only |
| Start/stop, robustness | partial | untested | partial | none | server | Public after fix | no signal handling, no reconnect test | test failures (DB down, full, concurrency) |
| Server app (Android) | present | untested | none | foreground service | server | Dev | simulator always on | make simulator optional |

### Platforms

- **Android App:** code yes · CI build yes · start: used by owner (earlier test build) · current version not proven on device
- **Android Server-App:** code yes · CI build yes · connection confirmed by owner (earlier version)
- **Linux, Windows (server only):** build yes · start checked in CI via /health · not proven on real hardware
- **macOS (server only):** manual workflow only · not checked
- **Desktop/iOS app:** does not exist

### Release blockers

1. APKs are signed with a test key that is in the public repo. Needed: own release key as a GitHub secret. Changing keys forces a reinstall.
2. Privacy policy and imprint are missing. Only the owner can provide the details.
3. Developer access uses one fixed password; test and demo features are in the public part.
4. No HTTPS and no fixed server address.
5. Public OSM, Nominatim and Overpass services are marked "test version only" in the code.
6. Admin areas A, B, C, E, F are missing.
7. CI publishes everything as pre-release with test wording; the mandate requires a regular release.
8. main only has PR #1 and #2; later work sits in open, stacked pull requests.

### Owner decisions

1. Which repository counts? The mandate names dtonk431/VendiFind. It holds a Kotlin prototype (last commit 2025-08-17, Firebase and Google Maps). The Flutter app is in Fetzcrafter/Vendifind. Recommendation: Fetzcrafter.
2. May the stacked PRs be merged into main in order? Recommendation: yes, before phase 3.
3. First release on SQLite, PostgreSQL later? Or complete PostgreSQL first? (The current decision names PostgreSQL.)
4. Is there a public own server (DynDNS + HTTPS) at release, or does the app ship without a default server?
5. Imprint and privacy details (please do not post them in chat or repo before they are meant for publication).

### Next steps (proposal)

1. Right away, no decision needed: fix the faults found, move demo/test features out of the public part, separate release and test builds.
2. Then: per-user and per-device rights on the server, admin areas A–F.
3. Finally: real-device tests, signing key, privacy/imprint, regular release.
