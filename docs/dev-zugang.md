# Dev-Zugang und Server-Dashboard

*English version below.*

## Einrichten

1. Server-App installieren, „Mit Anmeldung“ an, Server starten.
2. In der Vendifind-App unter **Profil → Server-Adresse** die angezeigte Adresse eintragen und ein Konto anlegen (beide Geräte im selben WLAN; es reicht auch ein einziges Handy).
3. Unter Profil 7-mal auf **Version** tippen und mit E-Mail und Passwort anmelden. Die erste Anmeldung legt nur eine Anfrage an.
4. In der Server-App unter **Rechte** das Gerät antippen, Rechte und Dauer wählen, speichern.
5. In der App erneut anmelden.

| Recht | Schaltet frei |
|---|---|
| Beispiel- und Testautomat | erfundene Automaten, Kauf am Simulator |
| Vorschau-Funktionen | Vorbestellung, Altersnachweis, Vision (Demos) |
| Debug und Protokoll | Debug- und Performance-Anzeige, Fehlerprotokoll, lokale Daten löschen |
| Server auf dem Handy | Server direkt aus der App starten |

Ohne Server-App (Linux, Windows): `server --data daten.db --devices`, `--grant 1 --rights test,debug,demos,server --days 7`, `--revoke 1`.

## Grenzen

- Die Anmeldung gilt bis zum Beenden der App. Entzug greift, sobald die App den Dev-Bereich wieder öffnet; der Testautomat wird bei jeder Anfrage am Server geprüft.
- Vorschau- und Debug-Funktionen laufen nur in der App. Wer die App selbst verändert, kann sie dort freischalten; Serverdaten erreicht er damit nicht.
- Server ohne Konten vergeben keine Dev-Rechte. Ein mit `--simulator` gestarteter solcher Server lässt jeden am Testautomaten kaufen (kein echtes Geld).
- Der aus der App gestartete Server lässt den Testautomaten für alle im WLAN offen.
- Das Dashboard zeigt Anfragen ohne Inhalte und ohne den gesuchten Kartenausschnitt. Anfragen und Ereignisse bleiben nur im Arbeitsspeicher, Freigaben und Sperren dauerhaft.

## Signierschlüssel

GitHub → Settings → Secrets and variables → Actions: `VENDIFIND_KEYSTORE_B64` und `VENDIFIND_KEYSTORE_PASSWORD`. Fehlen sie, wird mit dem alten, öffentlichen Testschlüssel signiert. Nach dem Wechsel beide Apps einmal neu installieren (lokale Daten gehen verloren).

---

# Developer access and server dashboard

## Setup

1. Install the server app, enable "with sign-in", start the server.
2. In the Vendifind app, enter the shown address under **Profile → Server address** and create an account (same Wi-Fi; one phone is enough).
3. Tap **Version** seven times and sign in with e-mail and password. The first sign-in only files a request.
4. In the server app open **Rights**, tap the device, choose permissions and duration, save.
5. Sign in again in the app.

| Permission | Unlocks |
|---|---|
| Demo and test machine | made-up machines, purchases at the simulator |
| Preview features | pre-order, age check, vision (demos) |
| Debug and log | debug and performance overlays, error log, delete local data |
| Server on this phone | start the server from within the app |

Without the server app (Linux, Windows): `server --data daten.db --devices`, `--grant 1 --rights test,debug,demos,server --days 7`, `--revoke 1`.

## Limits

- The sign-in lasts until the app is closed. Revocation applies when the dev area is opened again; the test machine is checked by the server on every request.
- Preview and debug features run in the app only. A modified app could unlock them locally, but not reach server data.
- Servers without accounts do not grant dev rights. Such a server started with `--simulator` lets anyone use the test machine (no real money).
- A server started from within the app leaves the test machine open to everyone on the Wi-Fi.
- The dashboard shows requests without contents or searched map area. Requests and events are kept in memory only; grants and blocks are stored.

## Signing key

GitHub → Settings → Secrets and variables → Actions: `VENDIFIND_KEYSTORE_B64` and `VENDIFIND_KEYSTORE_PASSWORD`. Without them the old, public test key is used. After switching, reinstall both apps once (local data is lost).

## PostgreSQL

Zusätzlich `db/platform/selfhosted_details.sql` als Datenbank-Administrator ausführen (nach `selfhosted_sessions.sql`). Server-Befehle dann mit `--database postgres://vendifind_server@localhost/vendifind` statt `--data`.

English: also run `db/platform/selfhosted_details.sql` as database administrator (after `selfhosted_sessions.sql`), then use `--database` instead of `--data`.

## PostgreSQL

Zusätzlich `db/platform/selfhosted_details.sql` als Datenbank-Administrator ausführen (nach `selfhosted_sessions.sql`). Server-Befehle dann mit `--database postgres://vendifind_server@localhost/vendifind` statt `--data`.

English: also run `db/platform/selfhosted_details.sql` as database administrator (after `selfhosted_sessions.sql`), then use `--database` instead of `--data`.
