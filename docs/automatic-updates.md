# Automatische Updates

Der Workflow [Dependency maintenance](../.github/workflows/dependency-maintenance.yml)
prüft montags um **01:15 UTC** stabile Ruby-, Rails- und Gem-Updates.
Nach Übernahme der Konfiguration auf `main` ist der Zeitplan aktiv.

## Umfang

- Ruby: Patch- und Minor-Releases innerhalb derselben Hauptversion aus dem
  offiziellen Ruby-Releaseindex. Die Automatik hält `.tool-versions`, den
  Docker-Buildparameter und die Ruby-Metadaten im Lockfile synchron.
- Rails und Gems: `bundle update --all --minor --strict`. Die Vorgaben des
  Gemfiles bleiben maßgeblich. Rails darf innerhalb von Version 8 auch auf neue
  Minor-Releases wechseln; die bisherige Sicherheitsuntergrenze bleibt erhalten.
- Eine zusätzliche Versionsprüfung verhindert Hauptversionssprünge,
  Vorabversionen und Downgrades bereits vorhandener Gems. Neu benötigte Gems
  dürfen ebenfalls keine Vorabversionen sein.
- Neuere Versionen außerhalb der erlaubten Grenzen werden im Workflow-Ergebnis
  und im Artefakt `dependency-maintenance-report` zur manuellen Prüfung aufgeführt.
  Fehlgeschlagene Versionsabfragen werden dort als Warnung sichtbar.
- GitHub Actions erhalten weiterhin Dependabot-Pull-Requests. Patch- und
  Minor-Updates werden nach erfolgreicher CI automatisch zusammengeführt.
  Dafür muss der Pull Request aus demselben Repository stammen und genau
  einen von Dependabot signierten Commit mit eindeutigem Update-Typ enthalten.
  Ändert sich der getestete Stand oder `main`, muss die CI erneut laufen.
  Hauptversionssprünge bleiben manuell zu prüfen.
- Alte Dependabot-Vorschläge für Gems nicht zusätzlich übernehmen, wenn
  die wöchentliche Wartung bereits dieselbe oder eine neuere Version installiert hat.

Einzelne engere Gem-Vorgaben bleiben bewusst bestehen, zum Beispiel für
`zugpferd`. Lokal nach einem Ruby-Update `asdf install` ausführen. Das System-Ruby
des Servers wird nicht verändert. Node, separat eingebundene JavaScript-Dateien
und Betriebssystempakete gehören nicht zu dieser Versionsautomatik;
das bestehende Importmap-Audit prüft weiterhin bekannte JavaScript-Sicherheitslücken.

## Prüfung und Veröffentlichung

1. Ruby-Update planen, passende Ruby-Version installieren, Gems aktualisieren.
2. Versionsgrenzen und Beschränkung auf die drei Versionsdateien prüfen.
3. Bei Änderungen `bin/ci` ausführen: Stil, Sicherheitsprüfungen, vollständige
   Rails-, JavaScript- und Systemtests, Seeds mit Testdaten sowie Bau und Start
   des Produktionsimages mit leerer Testdatenbank.
4. Ausschließlich bei erfolgreicher Prüfung einen Bot-Commit erstellen und
   `main` ohne Force-Push fortschreiben. Zwischenzeitliche Änderungen stoppen
   den Push, statt überschrieben zu werden.
5. CI für `main` ausdrücklich per `repository_dispatch` starten. Pushes und
   Dependabot-Merges mit `GITHUB_TOKEN` lösen von sich aus keine Push-Workflows
   aus. Auch nach einem Lauf ohne neue Versionen wird CI beim Veröffentlichungslauf
   gestartet, damit ein unterbrochener Dispatch erneut angestoßen werden kann.
6. Die separate CI prüft den aktuellen Stand von `main` auch ohne Deployment.
   Nur mit der Repository-Variable `DEPLOYMENT_ENABLED=true` veröffentlicht
   sie die Anwendung nach erfolgreichen Prüfungen mit Kamal auf dem Server.

Die Browsertests berücksichtigen eine Inkompatibilität von Capybara 3.40 mit
Chrome 158: Lehnt Chrome den Storage-Reset mit `origin: "*"` ab, wird der
Testbrowser vollständig beendet. Die nächste Sitzung startet damit ohne
gespeicherte Cookies oder Browserdaten; andere Fehler werden weiterhin gemeldet.

Wartung und der Deployment-Job verwenden dieselbe Sperre `production-deployment`.
Laufende Veröffentlichungen werden nicht abgebrochen. Pull Requests deployen
nicht. Der vorhandene persistente Storage bleibt erhalten; die Automatik fügt
keine Datenmigrationen hinzu. Die täglichen Datenbanksicherungen und die
Hinweise zu zusätzlichen Sicherungen in [deployment.md](deployment.md) gelten
weiterhin. Branchschutz wird nicht umgangen; erforderlichenfalls stoppt der
automatische Push mit einem Fehler.

## Bedienung

Unter **Actions → Dependency maintenance → Run workflow** auf `main` bleibt
die Veröffentlichungsoption standardmäßig ausgeschaltet. Dann werden Kandidaten
nur lokal auf dem Runner geprüft. Zum Veröffentlichen die Option aktivieren.
Nur das optionale Deployment benötigt die Secrets im Environment `production`.
Das Workflow-Token benötigt Schreibrechte für Repository-Inhalte, der
Dependabot-Merge zusätzlich Schreibrechte für Pull Requests.

Die Repository-Variable `AUTOMATIC_UPDATES_ENABLED=false` schaltet automatische
Veröffentlichungsläufe ab. Manuelle Testläufe bleiben möglich. Eine fehlende
Variable oder `true` aktiviert die Automatik.

Ergebnisse stehen in der Actions-Zusammenfassung und im JSON-Artefakt; bei
Browserfehlern werden Screenshots angehängt. Es werden keine Berichts-E-Mails
aus der Anwendung versendet. Für Fehlermeldungen können die persönlichen
GitHub-Actions-Benachrichtigungen verwendet werden.
