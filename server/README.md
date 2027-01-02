# Vendifind-Server

Zwei Betriebsarten:
- **Eingebaute Datenbank (SQLite):** nichts zu installieren, eine Datei. Konten mit `--accounts`.
- **PostgreSQL + PostGIS** (für den Dauerbetrieb): Konten mit E-Mail und Passwort, Schema aus `../db`.

## Starten
- Archiv aus dem Release `server-test-…` entpacken und `bundle/bin/server` starten (Windows, Linux)
- oder mit Dart: `dart pub get && dart run bin/server.dart`
- oder in der App: Profil → Server → „Server auf diesem Handy starten“
- oder als eigene Android-App `vendifind-server-….apk` (Quelle: `../server_app`), dort auch mit Test-Konten

Optionen: `--port 8080 --host 0.0.0.0 --data vendifind-daten.db --accounts` `--simulator` schaltet den Testautomaten ein. `--admin` zeigt den Link zur Verwaltung.

## Verwaltung im Browser (`--admin`)
Betreiber-Anfragen bestätigen, Meldungen abhaken, gemeldete Fotos und falsche Automaten löschen.
Der Link gilt bis zum Beenden und funktioniert nur im Browser auf dem Server-Rechner (von
woanders über `ssh -L 8080:127.0.0.1:8080`). Hinter einem Reverse-Proxy `/admin` zusätzlich
sperren. Nur mit der eingebauten Datenbank, noch nicht mit PostgreSQL.

## PostgreSQL
1. PostgreSQL und PostGIS installieren, Datenbank `vendifind` anlegen.
2. Als Datenbank-Administrator in `db/` ausführen: `platform/selfhosted.sql`, alle `migrations/*.sql`,
   `platform/selfhosted_accounts.sql`, `platform/selfhosted_sessions.sql`, `platform/selfhosted_details.sql`.
3. Der Rolle `vendifind_server` auf dem Server ein Passwort geben (nie ins Repo).
4. `VENDIFIND_DB=postgres://vendifind_server@localhost/vendifind` und `PGPASSWORD` setzen, Server starten.

**Aus dem Internet nur über HTTPS:** einen Reverse-Proxy davorstellen (z. B. Caddy mit deinem
DynDNS-Namen) und den Server mit `--host 127.0.0.1` starten. Der Proxy muss `X-Forwarded-For`
setzen (Caddy tut das von selbst), damit die Grenzen je Nutzer gelten. Ausgewertet wird der Wert
nur bei Anfragen vom selben Rechner.

## Schnittstelle
| Anfrage | Zweck |
|---|---|
| `GET /health` | läuft der Server? |
| `GET /machines?south=&west=&north=&east=` | Einträge (Ausschnitt optional) |
| `POST /machines` | `{id, name, category, lat, lon, description?, hours?}` |
| `POST /machines/{id}/reports` | `{text}` |
| `POST /auth/register`, `/auth/login` | `{email, password}` → `{token}` |
| `POST /auth/logout` | `{}` |
| `POST /photos/{id}/vote` | `{value: 1, -1 oder 0}` |
| `POST /auth/password` | `{password, newPassword}` → neues `{token}`, andere Geräte werden abgemeldet |
| `POST /auth/delete` | `{password}` löscht das Konto |

### Testautomat (`--simulator`, in den Test-APKs immer an)
Gespielter Automat `testautomat`: kein Geld, keine Hardware. Bestellungen und Punkte gehen beim
Neustart verloren. Echte Anbieter (z. B. Nayax) werden als `MachineLink` in `lib/shop.dart`
angebunden. Ware mit Altersgrenze wird abgelehnt, solange es keinen Altersnachweis gibt.

| Anfrage | Zweck |
|---|---|
| `GET /shop/testautomat/offers` | Angebote und Bestand |
| `POST /shop/testautomat/orders` | `{offer, redeem?}` reservieren (10 Minuten) |
| `POST /shop/orders/{id}/pay` | bezahlen, liefert den Abholcode (24 Stunden gültig) |
| `POST /shop/orders/{id}/collect` | `{code}` ausgeben; klappt es nicht, wird erstattet |
| `POST /shop/orders/{id}/cancel` | stornieren |
| `GET /shop/me` | eigene Punkte und Bestellungen |

Mit Konten brauchen Eintragen und Melden `Authorization: Bearer <token>`.
