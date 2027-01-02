# VendiFind – Release-Prüfung: Bestandsaufnahme und Einstufung (Phase 1 und 2)

Stand: 02.01.2027 · geprüfter Code: `claude/claude1-betreiber`, Commit `b4c228d` · Claude 1
**Deutsch** zuerst, [English](#english) darunter.

## Deutsch

### Kurzfazit
**Noch nicht freigabefähig.** Die Grundfunktionen der App sind vorhanden. Es fehlen sichere Signierung, Rechtstexte, ein geschützter Dev-Zugang, Moderation, PostgreSQL-Gleichstand und die Server-Verwaltung. In dieser Prüfung wurde **kein Code geändert und nichts veröffentlicht**.

### Wie geprüft wurde
- Quellcode gelesen (App, Server, Server-App, CI; vom DB-Schema nur README und Plattform-SQL, Migrationen nicht im Detail).
- Automatische Tests für `b4c228d`: APK-Build 26 grün (33 bestanden, 7 übersprungen, plus 7 Bildschirmfoto-Tests), DB-Lauf 11 grün.
- Keine eigenen Gerätetests. Der Inhaber meldete am 30./31.12. „bis jetzt läuft alles“, ohne Liste je Funktion. Betreiberfunktionen kamen danach und sind am Gerät ungetestet.
- Nicht geprüft: Verhalten unter Last, Android-Manifest des fertigen APK, Overpass-Nutzungsregeln, Git-Historie auf sonstige Geheimnisse (nur Dateinamen und das Dev-Passwort im Klartext: kein Treffer).

Tests: **A** = automatisch · **G** = nur die allgemeine Rückmeldung des Inhabers · **–** = keiner.
Einstufung: **Ö** = Public Release · **Ö\*** = öffentlich nach Nacharbeit · **Dev** · **Fehlt**.

### App
| Funktion | Implementierung · Status | Tests | Abhängigkeit · Daten | Einst. | Begründung · offen |
|---|---|---|---|---|---|
| Karte, Marker, Gruppen | vorhanden · funktioniert | A (Gruppierung), G | OSM-Kacheln | Ö | Kachel-Adresse einstellbar machen |
| Standort | vorhanden · funktioniert | G | Android-Berechtigung · nicht gespeichert | Ö | |
| Ortssuche | vorhanden · funktioniert | G | Nominatim, fest eingebaut | Ö\* | Regeln verlangen Abschalten/Wechseln ohne App-Update |
| Filter: Kategorie, offen, Umkreis | vorhanden · funktioniert | A | lokal | Ö | „offen“ versteht nur 24/7 und HH:MM-HH:MM |
| Filter „Betreiber verifiziert“ | vorhanden · **fehlerhaft** | – | – | Ö\* | Trifft nur Beispielautomaten; an Betreiber-Bestätigung anbinden |
| Filter Zahlungsart | vorhanden · „Handy“ **fehlerhaft** | – | OSM-Tags | Ö\* | „Handy“ trifft nur Beispielautomaten |
| Automaten aus OpenStreetMap | vorhanden · funktioniert | A (Zuordnung, Speicher), G | Overpass · lokal, max. 4000 | Ö\* | Öffentlicher Dienst; Nutzungsregeln prüfen |
| Detailseite, Herkunft | vorhanden · funktioniert | G | lokal | Ö\* | Server-Einträge mit `verified` heißen „(Beispiel)“ |
| Route | vorhanden · funktioniert | G | öffnet Google Maps im Browser/App | Ö | Keine Google-Maps-Einbindung in der Karte |
| Favoriten | vorhanden · funktioniert | A (Server), G | lokal, optional Server | Ö | Server-Automaten fehlen offline |
| Automat vorschlagen | vorhanden · funktioniert | A (Server), G | lokal, optional Server | Ö | Ohne Moderation |
| Vorhandene Automaten bearbeiten | **fehlt** | – | – | Fehlt | |
| Preise ergänzen, abstimmen | vorhanden · funktioniert | A (Eingabe, Server) | lokal oder Server | Ö | Lokale Preise werden nie nachträglich geteilt |
| Automaten selbst bewerten | **fehlt** (nur Preise und Fotos) | – | – | Fehlt | |
| Bestätigen, leer/defekt, „Lohnt sich der Weg?“ | vorhanden · funktioniert | A | lokal + Server (SQLite) | Ö | Nicht mit PostgreSQL |
| Fotos: hochladen, ansehen, bewerten, melden, eigene löschen | vorhanden · funktioniert | A (Server, Metadaten) | Server SQLite; kein lokaler Speicher | Ö\* | Keine Moderation; max. 300 Fotos je Server |
| Konto: registrieren, anmelden, Passwort, löschen | vorhanden · funktioniert | A | Server | Ö\* | Keine E-Mail-Prüfung, kein Zurücksetzen; nur HTTPS/LAN |
| Betreiber anfragen, Preise pflegen | vorhanden · ungetestet am Gerät | A | Server SQLite | Dev | Erst Gerätetest, dann Ö |
| Server verbinden und abgleichen | vorhanden · teilweise | A, G | Server | Ö\* | Keine Warteschlange: Preise, Status, Favoriten werden nicht wiederholt |
| Server auf diesem Handy | vorhanden · funktioniert | G | Vordergrunddienst, SQLite | **Entscheidung** | Unverschlüsselt; Testautomat dabei immer an |
| 18+-Abfrage (Tabak/Vape) | vorhanden · nur Selbstauskunft | A | lokal | **Entscheidung** | Kein Altersnachweis |
| Darstellung, Vendi, Einführung, Symbolbilder | vorhanden · funktioniert | A, G | lokal | Ö | Symbolbilder sind gekennzeichnet |
| Offline | teilweise | – | lokaler Speicher | Ö\* | Kein eigener Kartenspeicher; Server-Einträge nur im Arbeitsspeicher |
| Fehlerprotokoll kopieren | vorhanden · funktioniert | – | lokal | Ö | |
| Beispielautomaten (2 Schalter im Profil) | simuliert | A | lokal | **Dev** | Heute für alle sichtbar |
| Testautomat: reservieren, bezahlen, Code, Punkte | simuliert | A | Server-Arbeitsspeicher | Dev | Oberfläche schon im Dev-Menü |
| Vorbestellung, Altersnachweis, Vision (Surprise, Taste, Stempel) | simuliert | A (Vision) | lokal | Dev | „Menü sperren“ schaltet die Vision-Demo **nicht** ab |
| Debug- und Leistungsanzeige, Daten löschen | vorhanden | A (Sperre) | lokal | Dev | |

### Server
| Funktion | Implementierung · Status | Tests | Daten | Einst. | Begründung · offen |
|---|---|---|---|---|---|
| Start, Stopp, `/health` | vorhanden · funktioniert | A | – | Ö | CLI ohne sauberes Beenden bei Signal |
| Automaten, Meldungen | vorhanden · funktioniert | A | SQLite + PostgreSQL | Ö | Meldungen kann niemand abrufen; kein Löschen durch den Betreiber |
| Konten, Sitzungen, Begrenzungen | vorhanden · funktioniert | A | SQLite + PostgreSQL | Ö\* | Sitzung 90 Tage; Grenzen nur im Speicher; keine Liste/kein Widerruf |
| Preise, Stimmen, Status, Favoriten, Fotos | vorhanden · funktioniert | A | **nur SQLite** | Ö\* | PostgreSQL fehlt |
| Betreiber-Anfragen | vorhanden | A | **nur SQLite** | Dev | PostgreSQL fehlt |
| Betrieb ohne Konten (Standard der CLI) | vorhanden | A | SQLite | Dev | Jeder im Netz darf schreiben; Konten zum Standard machen |
| Testautomat | simuliert | A | Speicher | Dev | Handy- und Server-APK schalten ihn immer ein |
| Server-App (Android) | vorhanden · teilweise | nur Build | SQLite | Ö\* | Start, Adressen, Betreiber-Anfragen |
| Dashboard, Live-Log, Netzwerkmonitor | **fehlt** (nur Fehlerausgabe) | – | – | Fehlt | Auftrag 6.2 A–C |
| Konfigurationsverwaltung | teilweise (Startoptionen) | – | – | Fehlt | 6.2 D |
| Benutzer- und Geräteverwaltung | **fehlt** | – | – | Fehlt | 6.2 E–F |
| Rollen, Dev-Freigaben, Audit-Protokoll | **fehlt** | – | – | Fehlt | 5.2, 6.3 |
| Backup, Wiederherstellung, Update | **fehlt** | – | – | Fehlt | |
| HTTPS | nicht eingebaut (Proxy nötig, ungetestet) | – | – | – | |

### Plattformen
| | Quellcode | Build | Start geprüft | Am Gerät |
|---|---|---|---|---|
| Android App | ja | ja (CI) | Inhaber | teilweise (Inhaber) |
| Android Server-App | ja | ja (CI) | nicht dokumentiert | nicht dokumentiert |
| Windows Server | ja | ja (CI) | ja (`/health` in CI) | nein |
| Linux Server | ja | ja (CI) | ja (`/health` und Tests) | nein |
| macOS Server | ja | nur von Hand, nicht belegt | nein | nein |
| Windows/Linux/macOS App | nicht eingerichtet | nein | nein | nein |

### Release-Blocker
1. **Signierschlüssel liegt im öffentlichen Repository** (`ci/test-signing.keystore`). Jeder kann damit ein APK signieren, das sich als Update installiert. Neuer Schlüssel als GitHub-Secret nötig; Testinstallationen müssen einmal neu installiert werden.
2. **Dev-Zugang:** ein gemeinsames Passwort für alle, als ungesalzener Hash eines kurzen Zahlencodes im öffentlichen Code. Er gilt als bekannt und widerspricht Auftrag 5.2.
3. **Testbereich nicht getrennt:** Beispielautomaten im Profil; Testautomat auf jedem Handy-Server; Dev-Code steckt in derselben APK.
4. **Datenschutzerklärung und Impressum fehlen.** Angaben kann nur der Inhaber liefern; rechtliche Prüfung empfohlen.
5. **Nutzerinhalte ohne Moderation:** Gemeldete Fotos verschwinden nur für den Meldenden; der Server-Inhaber kann nichts löschen.
6. **OpenStreetMap-Dienste:** [Nominatim](https://operations.osmfoundation.org/policies/nominatim/) erlaubt höchstens 1 Anfrage/s für **alle Nutzer zusammen** und verlangt Abschaltbarkeit ohne Update. [Kacheln](https://operations.osmfoundation.org/policies/tiles/) nur ohne Garantie und ohne Offline-Download.
7. **Server-Verwaltung** (Auftrag 6.2) fehlt weitgehend.
8. **PostgreSQL** kann Preise, Fotos, Status, Favoriten und Betreiber nicht.
9. **Kein Release-Ablauf:** CI erstellt nur Vorab-Versionen; ein eigener Ablauf mit Versionsnummer (Vorschlag `v1.0.0`) fehlt. Die Änderungen sind nicht in `main`.

**Risiko, noch zu klären:** Google will die [Entwickler-Verifizierung](https://support.google.com/android-developer-console/answer/16561738?hl=en) 2027 weltweit ausweiten. Das kann die Installation eines APK von GitHub betreffen. Laut der Seite (Stand 24.12.2026) kostet das volle Konto 25 $, das kostenlose ist auf 50 Geräte begrenzt. Das berührt das Budget von 0 €.

Weitere Punkte: Das Anmelde-Token liegt unverschlüsselt in den App-Einstellungen und wird vermutlich ins Android-Backup übernommen (am APK nicht geprüft). README und Website-Plan sind teils veraltet.

### Entscheidungen des Inhabers
| Nr. | Frage | Vorschlag |
|---|---|---|
| 1 | Neuen Signierschlüssel anlegen und als Secret hinterlegen? | Ja, vor allem anderen |
| 2 | Dev-Zugang: signierte Freigabe je Gerät oder getrennte Dev-APK? | Freigabe je Gerät, vom Server unterschrieben, befristet, auch offline prüfbar; Widerruf greift dann bei Verbindung oder Ablauf |
| 3 | „Server auf diesem Handy“ öffentlich? | Vorerst Dev |
| 4 | Tabak/Vape öffentlich mit Selbstauskunft? | Rechtlich prüfen, bis dahin ausblenden |
| 5 | Plattformen für v1.0? | App nur Android; Server Windows und Linux |
| 6 | Impressum: Name, Anschrift, Kontakt | Vom Inhaber |
| 7 | Welches Repository gilt? Der Auftrag nennt `dtonk431/VendiFind`, gearbeitet wird in `Fetzcrafter/Vendifind` | Fetzcrafter |

### Reihenfolge der Arbeit
1. Ohne Entscheidung möglich: Beispielschalter ins Dev-Menü, Sperre schaltet alle Demos ab, Testautomat nur auf Wunsch, Filterfehler, Konten als Standard, Such- und Kachel-Adresse einstellbar.
2. PostgreSQL-Gleichstand.
3. Rollen, Geräte, Sitzungen, Audit; darauf der Dev-Zugang (Nr. 2).
4. Server-Oberfläche: Benutzer/Geräte, Dashboard, Log, Netzwerk, Einstellungen, Backup, Moderation.
5. Synchronisierung mit Warteschlange, nach der vorhandenen Architektur.
6. Plattformtests, Signierung, Rechtstexte, Release-Ablauf.

---

## English

### Summary
**Not ready for release.** The app's core features exist. Safe signing, legal texts, protected dev access, moderation, PostgreSQL parity and server administration are missing. This review **changed no code and published nothing**.

### Method
- Read the source (app, server, server app, CI; for the DB schema only README and platform SQL, not the migrations in detail).
- Automated tests for `b4c228d`: APK build 26 green (33 passed, 7 skipped, plus 7 screenshot tests), DB run 11 green.
- No device tests of my own. The owner reported "everything works so far" on 30/31 Dec without a per-feature list. Operator features came later and are untested on devices.
- Not checked: load behaviour, manifest of the built APK, Overpass usage rules, git history for other secrets (only file names and the dev password in plain text: no hit).

Tests: **A** = automated · **G** = owner's general feedback only · **–** = none.
Class: **P** = public release · **P\*** = public after rework · **Dev** · **Missing**.

### App
| Feature | Implementation · status | Tests | Depends · data | Class | Reason · open |
|---|---|---|---|---|---|
| Map, markers, clusters | present · works | A (clustering), G | OSM tiles | P | make tile URL configurable |
| Location | present · works | G | Android permission · not stored | P | |
| Place search | present · works | G | Nominatim, hard-coded | P\* | policy requires disabling/switching without app update |
| Filters: category, open, radius | present · works | A | local | P | "open" only understands 24/7 and HH:MM-HH:MM |
| Filter "operator verified" | present · **broken** | – | – | P\* | matches sample machines only; connect to operator approval |
| Payment filter | present · "Handy" (phone) **broken** | – | OSM tags | P\* | matches sample machines only |
| Machines from OpenStreetMap | present · works | A (mapping, cache), G | Overpass · local, max 4000 | P\* | public service; check usage rules |
| Detail page, data source | present · works | G | local | P\* | server entries with `verified` are labelled "(sample)" |
| Route | present · works | G | opens Google Maps | P | no Google Maps inside the map |
| Favourites | present · works | A (server), G | local, optional server | P | server machines missing offline |
| Suggest a machine | present · works | A (server), G | local, optional server | P | no moderation |
| Edit existing machines | **missing** | – | – | Missing | |
| Add prices, vote | present · works | A (input, server) | local or server | P | local prices are never shared later |
| Rate a machine itself | **missing** (prices and photos only) | – | – | Missing | |
| Confirm, empty/broken, "worth the trip?" | present · works | A | local + server (SQLite) | P | not with PostgreSQL |
| Photos: upload, view, vote, report, delete own | present · works | A (server, metadata) | SQLite server; no local store | P\* | no moderation; max 300 photos per server |
| Account: register, sign in, password, delete | present · works | A | server | P\* | no e-mail check or reset; HTTPS/LAN only |
| Operator claim, price management | present · untested on device | A | SQLite server | Dev | device test first, then P |
| Connect and sync server | present · partial | A, G | server | P\* | no queue: prices, status, favourites are not retried |
| Server on this phone | present · works | G | foreground service, SQLite | **Decision** | unencrypted; test machine always on |
| 18+ gate (tobacco/vape) | present · self-declaration only | A | local | **Decision** | no age verification |
| Appearance, Vendi, intro, placeholder art | present · works | A, G | local | P | placeholders are labelled |
| Offline | partial | – | local storage | P\* | no own tile store; server entries in memory only |
| Copy error log | present · works | – | local | P | |
| Sample machines (2 switches in profile) | simulated | A | local | **Dev** | visible to everyone today |
| Test machine: reserve, pay, code, points | simulated | A | server memory | Dev | UI already in dev menu |
| Pre-order, age proof, vision (surprise, taste, stamps) | simulated | A (vision) | local | Dev | "lock menu" does **not** switch the vision demo off |
| Debug/performance overlay, erase data | present | A (lockout) | local | Dev | |

### Server
| Feature | Implementation · status | Tests | Data | Class | Reason · open |
|---|---|---|---|---|---|
| Start, stop, `/health` | present · works | A | – | P | CLI has no graceful signal shutdown |
| Machines, reports | present · works | A | SQLite + PostgreSQL | P | nobody can read reports; owner cannot delete |
| Accounts, sessions, rate limits | present · works | A | SQLite + PostgreSQL | P\* | 90-day sessions; limits in memory; no list/revoke |
| Prices, votes, status, favourites, photos | present · works | A | **SQLite only** | P\* | PostgreSQL missing |
| Operator claims | present | A | **SQLite only** | Dev | PostgreSQL missing |
| Running without accounts (CLI default) | present | A | SQLite | Dev | anyone on the network can write; make accounts default |
| Test machine | simulated | A | memory | Dev | phone server and server APK always enable it |
| Server app (Android) | present · partial | build only | SQLite | P\* | start, addresses, operator claims |
| Dashboard, live log, network monitor | **missing** (error output only) | – | – | Missing | task 6.2 A–C |
| Configuration management | partial (start options) | – | – | Missing | 6.2 D |
| User and device management | **missing** | – | – | Missing | 6.2 E–F |
| Roles, dev grants, audit log | **missing** | – | – | Missing | 5.2, 6.3 |
| Backup, restore, update | **missing** | – | – | Missing | |
| HTTPS | not built in (proxy needed, untested) | – | – | – | |

### Platforms
| | Source | Build | Launch checked | On a device |
|---|---|---|---|---|
| Android app | yes | yes (CI) | owner | partly (owner) |
| Android server app | yes | yes (CI) | not documented | not documented |
| Windows server | yes | yes (CI) | yes (`/health` in CI) | no |
| Linux server | yes | yes (CI) | yes (`/health` and tests) | no |
| macOS server | yes | manual only, not evidenced | no | no |
| Windows/Linux/macOS app | not set up | no | no | no |

### Release blockers
1. **The signing key is in the public repository** (`ci/test-signing.keystore`). Anyone can sign an APK that installs as an update. A new key as a GitHub secret is needed; test installs must reinstall once.
2. **Dev access:** one shared password, stored as an unsalted hash of a short numeric code in public code. Treat it as known; it contradicts task 5.2.
3. **Test area not separated:** sample machines in the profile; test machine on every phone server; dev code ships in the same APK.
4. **Privacy policy and legal notice are missing.** Only the owner can supply the details; legal review recommended.
5. **User content without moderation:** reported photos disappear only for the reporter; the server owner cannot delete anything.
6. **OpenStreetMap services:** [Nominatim](https://operations.osmfoundation.org/policies/nominatim/) allows at most 1 request/s for **all users combined** and requires switching off without an update. [Tiles](https://operations.osmfoundation.org/policies/tiles/) come without guarantee and without offline download.
7. **Server administration** (task 6.2) is largely missing.
8. **PostgreSQL** cannot do prices, photos, status, favourites or operators.
9. **No release pipeline:** CI only creates pre-releases; a separate one with a version number (proposal `v1.0.0`) is missing. The changes are not in `main`.

**Risk to clarify:** Google plans to extend [developer verification](https://support.google.com/android-developer-console/answer/16561738?hl=en) worldwide in 2027, which may affect installing an APK from GitHub. Per that page (as of 24 Dec 2026) the full account costs $25 and the free one is limited to 50 devices. This touches the €0 budget.

Also: the session token is stored unencrypted in app preferences and is probably included in Android backup (not checked on the APK). README and website plan are partly outdated.

### Owner decisions
| No. | Question | Proposal |
|---|---|---|
| 1 | Create a new signing key and store it as a secret? | Yes, before anything else |
| 2 | Dev access: signed per-device grant or separate dev APK? | Per-device grant signed by the server, time-limited, verifiable offline; revocation then applies on connection or expiry |
| 3 | "Server on this phone" public? | Dev for now |
| 4 | Show tobacco/vape publicly with self-declaration? | Get legal review, hide until then |
| 5 | Platforms for v1.0? | App Android only; server Windows and Linux |
| 6 | Legal notice: name, address, contact | From the owner |
| 7 | Which repository counts? The task names `dtonk431/VendiFind`, work happens in `Fetzcrafter/Vendifind` | Fetzcrafter |

### Order of work
1. Possible without decisions: move sample switches to dev menu, lock disables all demos, test machine only on request, filter bugs, accounts by default, configurable search and tile URLs.
2. PostgreSQL parity.
3. Roles, devices, sessions, audit; dev access on top (no. 2).
4. Server UI: users/devices, dashboard, log, network, settings, backup, moderation.
5. Sync with a queue, following the existing architecture.
6. Platform tests, signing, legal texts, release pipeline.
