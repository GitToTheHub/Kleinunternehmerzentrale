# Kleinunternehmerzentrale

Eine deutschsprachige Anwendung für Rechnungen, Buchhaltung und die Vorbereitung
der Einnahmenüberschussrechnung (EÜR). Ziel ist ein kostenloser, spendenfinanzierter
Betrieb ohne Werbung und Tracking. Die Anwendung richtet sich an Kleinunternehmer;
sie ersetzt keine steuerliche Prüfung des eigenen Geschäftsfalls.

## Öffentlicher Start

Unter `/nutzung` sind Funktionen und Grenzen beschrieben. `/neuigkeiten`
zeigt die jüngsten Änderungen. Bestehende Konten melden sich nach dem
Wechsel auf einzelne Geräteanmeldungen einmal neu an. Unter `/session` lassen
sich andere Geräte abmelden. Gastbereiche bleiben über ihr Cookie erreichbar.
Vor der Veröffentlichung die [Prüfpunkte zum Datenschutz](docs/datenschutz-betrieb.md)
mit den Betreiberangaben abgleichen.

Der Beispielbetrieb unter `/beispielbetrieb` arbeitet mit erfundenen Daten.
Unter `/kontakt` lassen sich Fehler per E-Mail oder öffentlich über GitHub
melden. Bitte keine persönlichen Daten veröffentlichen. Die App kann Fehler
enthalten. Rechnungen und Ergebnisse vor der Verwendung kontrollieren.

[Deployment](docs/deployment.md) und [Betrieb](docs/betrieb.md) beschreiben
Einrichtung, ausschließlich serverlokale Sicherungen, Wiederherstellung und Warnungen.
`script/operations/check` testet die Sicherung mit Testdaten. `bin/check-xrechnung`
prüft fünf Muster mit dem [KoSIT-Validator](https://github.com/itplr-kosit/validator-configuration-xrechnung).
Die Prüfung umfasst keine individuellen Rechnungen. Bei Steuernummer ohne USt-ID
dient die Steuernummer zusätzlich als Verkäuferkennung. Verlangt der Empfänger
eine eigene Lieferantennummer, ist das vor dem Versand zu klären.

## Funktionen

- Filter für Rechnungen und Buchungen, Verlauf für Änderungen an Einzelbuchungen.

- Rechnungen mit Entwürfen, Vorschau, Druck/PDF, XRechnung sowie Storno/Korrektur.
- Angebote, Aufträge, Anzahlungs-, Abschlags- und Schlussrechnungen.
- Kunden, Stundensätze und deutsche Datumseingabe; Entwürfe geräteübergreifend
  fortsetzen, wenn sie zum selben Benutzerkonto gehören.
- Erfassung von Zahlungen, Ausgaben, Einlagen, Entnahmen und Anlagegütern.
- Jahresübersichten und EÜR-Vorbereitung für die geprüften Jahre 2025 und 2026.
- Vorschau für die Übernahme bisheriger Buchhaltung per Eingabe, CSV oder
  textbasiertem sevdesk-EÜR-PDF.
- E-Rechnungsviewer ausschließlich lokal im Browser, ohne Datei-Upload.
- Gastbereiche, optionale Benutzerkonten, persönlicher Datenexport und Löschung.

Die Anwendung übermittelt keine Daten direkt an ELSTER. Zahlungserfassung und
Datenexport ersetzen keine Belegaufbewahrung. Fachlicher Umfang und Grenzen stehen
in [docs/buchhaltung-umfang.md](docs/buchhaltung-umfang.md) und in der Anwendungshilfe.

## Entwicklung

Rails 8.1, Ruby gemäß `.tool-versions`, SQLite, ERB, Hotwire/Stimulus und Importmap.
Ein zusätzlicher Frontend-Build ist nicht nötig. Node gemäß `.nvmrc` wird für
JavaScript-Tests verwendet. Außerdem werden Chrome, libvips und Poppler benötigt.
Unter macOS: `brew install vips poppler`.

```sh
bundle install
bin/rails db:prepare
bin/dev
```

### Lokales HTTPS

`bin/dev` startet die App immer über HTTPS unter [https://localhost:4000](https://localhost:4000).
Für einen anderen HTTPS-Port verwende beispielsweise `PORT=4443 bin/dev`.

Optional für lokal vertrauenswürdiges HTTPS unter macOS:

```sh
brew install mkcert
mkcert -install
```

Die zweite Anweisung richtet eine lokale Zertifizierungsstelle ein, der das
System auch für andere Domains vertraut. Halte den CA-Schlüssel privat.
`bin/dev` selbst ändert keine Vertrauenseinstellungen. Mit mkcert und vorhandener
lokaler CA nutzt es `tmp/ssl/mkcert.crt` und `tmp/ssl/mkcert.key`, erneuert sie
bei Bedarf und lässt das bisherige Zertifikat bestehen. Nach der Einrichtung
den Entwicklungsserver neu starten. Für eine Prüfung mit expliziter CA:

```sh
curl --cacert "$(mkcert -CAROOT)/rootCA.pem" https://localhost:4000/up
```

Ohne mkcert oder lokale CA verwendet der Start weiterhin das selbstsignierte
OpenSSL-Paar in `tmp/ssl/` und erneuert es nach Ablauf. Browser können warnen.
Prüfung: `curl --cacert tmp/ssl/localhost.crt https://localhost:4000/up`.

Bei `Puma compiled without SSL support` lässt sich Puma unter macOS mit
Homebrew-OpenSSL neu bauen:

```sh
bundle config set --local build.puma "--with-openssl-dir=$(brew --prefix openssl)"
bundle pristine puma
```

## Qualität prüfen

```sh
PARALLEL_WORKERS=1 bin/rails test
node --test test/javascript/*.mjs
bin/rails test:system
bin/rubocop
git diff --check
```

Rails-Testläufe nicht gleichzeitig gegen dieselbe SQLite-Testdatenbank starten.
Systemtests starten ihren eigenen Server und verwenden Testdaten. Fehlerbilder
liegen unter `tmp/screenshots`. Der vollständige Ablauf einschließlich
Sicherheitsprüfungen und Docker-Produktionsstart ist `bin/ci`; dafür muss Docker laufen.
Nur den Produktionscontainer prüfen: `bash bin/check-production-image`.

## Veröffentlichung

Die Anwendung läuft aktuell nur lokal. Die CI prüft weiterhin jeden Push auf
`main`. Erst mit der Repository-Variable `DEPLOYMENT_ENABLED=true` startet
nach erfolgreichen Prüfungen das Kamal-Deployment. Pull Requests deployen nicht.
Gebaut wird ausschließlich eingecheckter Code. Daten bleiben im persistenten
Storage-Volume; Secrets kommen aus der Umgebung.

Server, DNS, GitHub-Secrets, Erstinstallation, Sicherungen und Übernahme lokaler
Daten: [docs/deployment.md](docs/deployment.md).

## Fachliche Dokumentation

- [Anzahlungen, Abschläge und Schlussrechnungen](docs/teilrechnungen.md)
- [Buchhaltung und EÜR: Umfang](docs/buchhaltung-umfang.md)
- [EÜR-Jahreswechsel](docs/euer-jahreswechsel.md)
- [EÜR-Änderungen 2026](docs/euer-aenderungsprotokoll-2026.md)
- [Pauschalen und Voraussetzungen](docs/euer-pauschalen.md)
- [Entwicklungsleitlinien](AGENTS.md)

Die JavaScript-Pakete werden lokal ausgeliefert; Versionen stehen in
`config/importmap.rb`. Der PDF-Viewer verwendet Mozilla PDF.js, die Druckaufteilung
Paged.js. Bibliotheken und zugehörige Lizenzdateien liegen in `vendor/javascript`.
Der E-Rechnungsviewer ist keine vollständige Prüfung gegen die XRechnungs-Geschäftsregeln.

## Unterstützen und Lizenz

Spenden: [GitHub Sponsors](https://github.com/sponsors/GitToTheHub).
Spender erhalten keine Gegenleistung.

© 2026 Manuel Beck. Alle Rechte vorbehalten. Der Code ist öffentlich einsehbar,
darf aber ohne ausdrückliche Erlaubnis nicht kopiert, verändert oder weiterverwendet werden.
