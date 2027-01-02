# Datenbank-Schema (Entwurf)

PostgreSQL mit PostGIS. Läuft auf dem **eigenen Server** und auf **Supabase**; welches es wird,
ist noch offen. Die App erreicht sie über den Server in `server/`.

## Einspielen (in dieser Reihenfolge)
| Eigener Server | Supabase |
|---|---|
| `platform/selfhosted.sql` | `platform/supabase.sql` |
| `migrations/001…`, `002…` | `migrations/001…`, `002…` |
| `platform/selfhosted_accounts.sql` | `platform/supabase_accounts.sql` |
| `platform/selfhosted_sessions.sql` | – |
| `platform/selfhosted_details.sql` | – |

## Idee
- `machines`: Ort, Name, Kategorie, Herkunft. `operator_id` gesetzt = vom Betreiber bestätigt.
- `statements`: jede Angabe (Preis, Öffnungszeit, Zahlart, Beschreibung) mit eigener Herkunft.
- `votes`: eine Stimme pro Konto und Angabe.
- Ohne Konto nur lesen. Wer etwas angelegt oder wie jemand gestimmt hat, ist nicht öffentlich.
- Konto löschen entfernt Stimmen, Favoriten und Meldungen; Angaben bleiben ohne Namen.
- Preise in Cent mit Währung, Länderkürzel am Automaten, Kategorienamen je Sprache.

## Noch offen
- Hosting (eigener Server oder Supabase).
- Fotos: jetzt erst nach Freigabe sichtbar.
- Kein Schutz gegen Massen-Einträge (Ratenbegrenzung gehört in den Server).
- Der Server nutzt das Schema für Konten, Automaten und Meldungen (siehe `server/README.md`).
- Preise, Abstimmungen, Favoriten und Fotos nutzt er noch nicht.

## Testen
`db/test.sh` (läuft auf GitHub bei jeder Änderung unter `db/`, Ergebnis im Zweig `ci-logs-db`).
Die Supabase-Seite ist nur gegen eine kleine Nachbildung geprüft.
