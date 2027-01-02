<p align="center"><img src="design/icon-1024.png" width="120" alt="Vendifind"></p>
<h1 align="center">Vendifind</h1>
<p align="center"><b>Gemeinsam gegen Öffnungszeiten.</b></p>

<p align="center"><a href="#deutsch">Deutsch</a> · <a href="#english">English</a></p>

---

## Deutsch

Vendifind zeigt Verkaufsautomaten, Geldautomaten, Automatenkioske und 24/7-Läden auf einer Karte.

> **Alpha.** Zum Ausprobieren, nicht für den Alltag. Die APKs liegen als Vorab-Versionen unter [Releases](../../releases).

### Was es heute gibt
| Bereich | Funktionen |
|---|---|
| Karte und Suche | OpenStreetMap, eigener Standort, Ortssuche, Filter (geöffnet, verifiziert, Zahlungsart, Umkreis) |
| Daten | Automaten und 24/7-Läden automatisch aus OpenStreetMap, auf dem Gerät gespeichert |
| Automaten | Details, Route, Preise und Abstimmung, Leer/Defekt melden, Favoriten, selbst eintragen |
| Eigener Server | Automaten, Meldungen, Preise, Abstimmungen, Bestätigungen, Favoriten und Fotos teilen; Konto mit E-Mail und Passwort |
| Darstellung | Hell/Dunkel, Material You, reduzierte Animationen |

**Ohne Server** bleibt alles auf dem Gerät. Teilen von Preisen und Fotos geht bisher mit der eingebauten Datenbank (SQLite), noch nicht mit PostgreSQL.

### Geplant
Foto-Freigabe und Moderation · Betreiberkonten · [Website und Web-App](docs/website-plan.md)

### Aufbau
| Ordner | Inhalt |
|---|---|
| `lib/`, `test/` | die App (Flutter) |
| `server/` | Server in Dart, SQLite oder PostgreSQL ([Anleitung](server/README.md)) |
| `server_app/` | der Server als eigene Android-App |
| `db/` | PostgreSQL-Schema mit PostGIS ([Anleitung](db/README.md)) |
| `ci/`, `.github/` | automatische Builds und Tests |

### Selbst bauen
GitHub Actions baut bei jedem Push auf `main`, `claude/**`, `codex/**` und `opencode/**`. Lokal mit Flutter und Android-SDK (diese lokale Folge ist nicht eigens getestet; verbindlich ist der [Workflow](.github/workflows/apk.yml)):

```bash
flutter create --platforms=android --org de.fetzcrafter --project-name vendifind .
rm -f test/widget_test.dart
python3 ci/prepare_android.py
flutter pub get
flutter test
flutter build apk --release
```

Der Schlüssel unter `ci/` ist nur für Testversionen.

### Sicherheit und Datenschutz
Suchen geht ohne Konto. Der Server verschlüsselt selbst nicht: ohne HTTPS-Proxy nur im eigenen WLAN betreiben. Die Anmeldung ist noch nicht für den Internetbetrieb freigegeben. Datenschutzerklärung und Impressum fehlen noch.

Mitmachen: [CONTRIBUTING.md](CONTRIBUTING.md) · Lizenz: [Apache 2.0](LICENSE) · Kartendaten © OpenStreetMap-Mitwirkende (ODbL); die öffentlichen Kartenkacheln und die Adresssuche sind nur für Tests gedacht.

---

## English

Vendifind shows vending machines, ATMs, automated kiosks and 24/7 shops on a map. The app is currently German only.

> **Alpha.** For trying out, not for daily use. APKs are published as pre-releases under [Releases](../../releases).

### Available today
| Area | Features |
|---|---|
| Map and search | OpenStreetMap, own location, place search, filters (open, verified, payment, radius) |
| Data | machines and 24/7 shops loaded automatically from OpenStreetMap, cached on the device |
| Machines | details, route, prices and voting, report empty/broken, favourites, add your own |
| Own server | share machines, reports, prices, votes, confirmations, favourites and photos; e-mail and password accounts |
| Appearance | light/dark, Material You, reduced motion |

**Without a server** everything stays on the device. Sharing prices and photos works with the built-in database (SQLite), not yet with PostgreSQL.

### Planned
Photo approval and moderation · operator accounts · [website and web app](docs/website-plan.md)

### Layout
`lib/`, `test/` app (Flutter) · `server/` Dart server, SQLite or PostgreSQL · `server_app/` the server as an Android app · `db/` PostgreSQL schema with PostGIS · `ci/`, `.github/` builds and tests

### Building
GitHub Actions builds every push to `main`, `claude/**`, `codex/**` and `opencode/**`. To build locally, use the commands in the German section above (that local sequence has not been tested separately; the [workflow](.github/workflows/apk.yml) is authoritative).

### Security and privacy
Searching needs no account. The server does not encrypt by itself: without an HTTPS proxy, run it on your own Wi-Fi only. Sign-in is not yet approved for internet use. Privacy policy and legal notice are still missing.

Contributing: [CONTRIBUTING.md](CONTRIBUTING.md) · License: [Apache 2.0](LICENSE) · Map data © OpenStreetMap contributors (ODbL); the public map tiles and address search are for testing only.
