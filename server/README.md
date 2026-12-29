# Vendifind-Server

Zwei Betriebsarten:
- **Ohne Datenbank:** eine JSON-Datei, keine Anmeldung. Nur im eigenen WLAN.
- **Mit PostgreSQL + PostGIS:** Konten mit E-Mail und Passwort, Schema aus `../db`.

## Starten
- Fertiges Programm aus dem Release `server-test-…` ausführen (Windows, Linux, macOS)
- oder mit Dart: `dart pub get && dart run bin/server.dart`
- oder in der App: Profil → Server → „Server auf diesem Handy starten“
- oder als eigene Android-App `vendifind-server-….apk` (Quelle: `../server_app`), dort auch mit Test-Konten

Optionen: `--port 8080 --host 0.0.0.0 --data vendifind-daten.json --accounts`

## Mit Konten
1. PostgreSQL und PostGIS installieren, Datenbank `vendifind` anlegen.
2. Als Datenbank-Administrator in `db/` ausführen: `platform/selfhosted.sql`, alle `migrations/*.sql`,
   `platform/selfhosted_accounts.sql`, `platform/selfhosted_sessions.sql`.
3. Der Rolle `vendifind_server` auf dem Server ein Passwort geben (nie ins Repo).
4. `VENDIFIND_DB=postgres://vendifind_server@localhost/vendifind` und `PGPASSWORD` setzen, Server starten.

**Aus dem Internet nur über HTTPS:** einen Reverse-Proxy davorstellen (z. B. Caddy mit deinem
DynDNS-Namen) und den Server mit `--host 127.0.0.1` starten. Hinter dem Proxy teilen sich alle
Nutzer die Grenzen je IP-Adresse (noch offen).

## Schnittstelle
| Anfrage | Zweck |
|---|---|
| `GET /health` | läuft der Server? |
| `GET /machines?south=&west=&north=&east=` | Einträge (Ausschnitt optional) |
| `POST /machines` | `{id, name, category, lat, lon, description?, hours?}` |
| `POST /machines/{id}/reports` | `{text}` |
| `POST /auth/register`, `/auth/login` | `{email, password}` → `{token}` |
| `POST /auth/logout` | `{}` |

Mit Konten brauchen Eintragen und Melden `Authorization: Bearer <token>`.
