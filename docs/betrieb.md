# Öffentlicher Betrieb

Die App soll direkt öffentlich zugänglich sein. Unter `/kontakt` stehen die
E-Mail-Adresse, öffentliche GitHub-Issues und die Version. Fehler mit erfundenen
Daten nachstellen. Keine echten Belege oder Protokolle veröffentlichen.
Sicherheitsmeldungen nur per E-Mail bearbeiten.

## Vor dem ersten Start

Die [Datenschutz- und Betriebsprüfung](datenschutz-betrieb.md) mit den
tatsächlichen Verträgen und Einstellungen abgleichen. Die Umstellung auf
einzelne Anmeldungen verlangt einmalig eine neue Anmeldung für bestehende
Konten. Gast-Cookies bleiben gültig.

- [Deployment](deployment.md) einschließlich DNS, verifiziertem SSH-Zugang,
  Mailversand und Produktionsschlüssel einrichten. Die Umgebung `production`
  auf den geschützten Hauptbranch beschränken. Änderungen an Workflows und
  Betriebsskripten besonders prüfen, da sie Serverzugriff erhalten.
- Betreiberangaben, tatsächliche Hosting- und Mailanbieter, Speicherorte,
  Protokollfristen, Verantwortlichkeiten für Kundendaten und Verträge zur
  Auftragsverarbeitung prüfen. Die Datenschutzerklärung nennt Hetzner.
- Auf dem Linux-Host Bash und SQLite CLI installieren. Der SSH-Benutzer
  braucht Zugriff auf den lokalen Docker-Dienst und das eingehängte Volume.
  Die Erstinstallation verweigert ein schon vorhandenes Storage-Volume.
  Bei einem abgebrochenen Setup zuerst den Datenbestand prüfen.

## Sicherungen auf dem Server

Alle Sicherungen bleiben im Docker-Volume `kleinunternehmerzentrale_storage`.
Bei Verlust dieses Volumes gehen auch die Sicherungen verloren. Die Dateien
sind SQLite-Datenbanken ohne zusätzliche Dateiverschlüsselung. Zugriff auf
Server und Volume einschränken und die Sicherungen außerhalb des Webroots halten.

- Der Rails-Job erstellt täglich um 03:00 Uhr unabhängig von GitHub eine
  Sicherung der Hauptdatenbank. In `storage/backups` bleiben sieben Tagesstände.
- Vor jedem regulären Deployment startet GitHub per SSH das Sicherungsskript.
  Es prüft eine zurückgespielte Kopie und ersetzt erst danach auf dem Server
  `storage/pre-deploy.sqlite3`. Der Stand bleibt bis zur nächsten erfolgreichen
  Sicherung vor einem Deployment erhalten. Bei einem Fehler stoppt das Deployment.
  Für die temporären Kopien Platz für zwei weitere Datenbanken einplanen.
- GitHub erhält keine Datenbankkopien. Die CI prüft die Skripte mit
  `script/operations/check` ausschließlich an erfundenen Testdaten.

## Aktivieren und kontrollieren

1. Nach dem ersten Start den lokalen Tagesstand abwarten oder im
   Produktionscontainer `bin/rails runner 'BackupDatabaseJob.perform_now'`
   ausführen. Anmeldung, Bestätigung und Passwort-Rücksetzung mit Testkonto prüfen.
2. Manuelle und geplante Betriebsprüfungen setzen die Repository-Variable
   `DEPLOYMENT_ENABLED=true` voraus. Unter Actions **Betriebsprüfung** auf main manuell ausführen. Die Prüfung
   kontrolliert unter anderem das Alter der Tageskopie. Auf dem Server separat
   die unten beschriebene Wiederherstellungsprobe durchführen.
3. Unter Settings → Secrets and variables → Actions die **Repository-Variable**
   `OPERATIONS_ENABLED=true` setzen. Der Job prüft sie vor dem Laden der
   Umgebung. Geplant ist alle vier Stunden um Minute 25 eine Betriebsprüfung.
   Um 04:25 UTC und bei manuellem Start wird zusätzlich der jüngste Tagesstand
   auf dem Server in eine temporäre Datei zurückgespielt und geprüft. Dafür
   Platz für eine vollständige Kopie vorhalten. Wächst der Tagesstand gegenüber
   dem vorherigen um mehr als 100 MiB und zugleich um mehr als 50 Prozent,
   meldet der Workflow einen Fehler. Importe und Speicherbedarf prüfen.
4. In den persönlichen [GitHub-Benachrichtigungen für Actions](https://docs.github.com/en/actions/monitoring-and-troubleshooting-workflows/monitoring-workflows/notifications-for-workflow-runs)
   die Zustellung bei Fehlern aktivieren und mit einem fehlgeschlagenen Lauf
   kontrollieren. Auch den Workflow **Steuerjahr prüfen** beachten. Er erinnert
   im letzten Quartal an fehlende Jahresstände. Fehlende oder deaktivierte
   Zeitpläne erzeugen selbst keinen Fehlerlauf. Regelmäßig das Alter der
   letzten erfolgreichen Sicherung kontrollieren.

Ein roter Lauf nennt den betroffenen Schritt. Bei Ausfall zuerst `/up`, DNS,
TLS und Container prüfen. Danach freien Platz (mehr als 1 GiB), Tagesstand
(jünger als 30 Stunden), Worker (Lebenszeichen innerhalb von fünf Minuten),
fehlgeschlagene Jobs und offene Mailaufträge über 30 Minuten prüfen. Den
Versandstatus klären, bevor Nachrichten erneut ausgelöst werden. Ein grüner
Worker-Test bestätigt keinen Posteingang.

## Wiederherstellung

Regelmäßig auf dem Server eine Kopie prüfen. Den Pfad zu einem vorhandenen
Tagesstand oder der letzten Sicherung vor einem Deployment angeben.

```sh
storage=$(docker volume inspect --format '{{.Mountpoint}}' kleinunternehmerzentrale_storage)
script/operations/restore-check "$storage/pre-deploy.sqlite3"
```

Der Test erstellt eine temporäre Kopie, prüft SQLite-Struktur, Fremdschlüssel
und zentrale Tabellen und entfernt die Testkopie. Zusätzlich mit passendem
Code und Rails-Schlüssel in einer isolierten Umgebung auf dem Server ohne
ausgehende E-Mails den Anwendungsstart und den letzten Datenstand prüfen.

Bei einem echten Ausfall Schreibzugriffe und Worker stoppen, das bestehende
Volume auf dem Server separat sichern und einen geeigneten Stand auswählen.
Die geprüfte Kopie in ein frisches Volume als `production.sqlite3` übertragen.
Zugriffsrechte für den App-Benutzer setzen. Keine alten WAL-, SHM- oder
Queue-Dateien übernehmen. Passende App-Version mit dem ursprünglichen
Rails-Schlüssel starten, Migrationen und Datenstand prüfen. Spätere Änderungen
und Löschungen abgleichen, bevor der Zugriff wieder freigegeben wird.
