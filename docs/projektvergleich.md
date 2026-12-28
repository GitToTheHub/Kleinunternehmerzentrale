# Was sich aus dem Vereinsmanagement übernehmen lässt

Das lokale Nachbarprojekt `../organisation_management` dient als Referenz für
ähnliche Aufgaben. Die Kleinunternehmerzentrale muss auch allein aus ihrem
Repository startbar und testbar bleiben. Für Vergleiche genügen Quellcode,
Dokumentation und Tests. Datenbanken, Zertifikate, Schlüssel und Protokolle
bleiben beim jeweiligen Projekt.

## Formulare und Bedienung abgleichen

`bin/vereins-ui` vergleicht den in `config/vereins-ui.lock` erfassten Commit
mit dem letzten Commit im lokalen Vereinsmanagement. Es meldet auch neue und
geänderte Dateien in JavaScript, Ansichten, Stylesheets, View-Helfern und
Oberflächentests sowie lokale Änderungen im Vereinsmanagement. Ein leerer
Änderungsbericht bezieht sich nur auf den Stand des Nachbarprojekts.

`bin/vereins-ui --compare` zeigt zusätzlich für jede Datei in der Liste, ob
die lokale Fassung exakt der Referenz entspricht. Bei Testhilfen wird der
übernommene Teil verglichen. Auch reine Formatierung zählt als Abweichung.

Bei Änderungen zuerst die als manuell markierten Dateien prüfen. Anschließend
übernimmt `bin/vereins-ui --update` die Änderungen der gelisteten Bausteine
seit dem letzten Abgleich per Drei-Wege-Merge und schreibt den neuen Stand
in die Lockdatei. Die übrigen Dateien werden nur gemeldet. Das Skript liest
ausschließlich eingecheckte Fassungen für den Merge. Bei einem Konflikt
bleiben die lokalen Dateien und der Stand unverändert. Änderungen dann
manuell zusammenführen. Auch nach erfolgreichem Merge den Diff auf neue
Abhängigkeiten prüfen und die betroffenen Abläufe hier testen.

### Welche Teile zusammengehören

| Bereich im Vereinsmanagement | Verwendung in der Kleinunternehmerzentrale |
| --- | --- |
| `dialog_focus`, `dialog_scroll_lock` | Gemeinsamer Fokus je nach Eingabegerät und Scrollsperre. Bestätigungen, Kundendaten und Adressfreigabe verwenden die sichere Aktion. |
| `dialog_frame` mit Stimulus-Controller | Die Rechnungsvorschau öffnet einen frischen Rahmen. Erst das geladene Dokument wird sichtbar. Beim Schließen kehrt der Fokus zum Auslöser zurück. |
| `appointment_preview`, `loading` | Der Zahlungsdialog bricht beim Schließen das Nachladen ab. Eine laufende Buchung bleibt von diesem Abbruch getrennt. |
| `confirm_dialog`, `unsaved_changes`, `unsaved_form` | Turbo-Bestätigungen, Escape und Warnungen bei ungespeicherten Eingaben. Eigene Buttons und Symbole. Rechnungen speichern Entwürfe automatisch. Die Abbruchwarnung beim Seitenwechsel bleibt eine Browserabfrage. |
| `keyboard_navigation`, `scroll_to_context`, `suggestion_navigation` | Tab-Reihenfolge, Pfeiltasten und sichtbarer Fokus zwischen Überschrift und unterer Aktionsleiste. Trix verwaltet seinen eigenen Inhalt. |
| `form_errors`, `field_validation`, `validation_scroll`, `form_validation` | Feldhinweise, Fokus und Restfehler im gemeinsamen Partial. Bei Buchungen, Erstattungen, Anlagegütern, steuerlichen Ergänzungen und Betriebsangaben ersetzt Turbo bei Fehlern nur das eindeutig passende Formular. Dokumente, Import, Konto und Dialogzahlungen haben eigene Übermittlungswege. |
| `textarea_autosize`, Formulare und Auswahlkarten | Textfelder wachsen mit. Native Radios und Checkboxen bleiben bedienbar. Freie Einheiten werden direkt hinzugefügt und entfernt. |
| `date_picker`, `date_helper` | Tastatureingabe und Kalender sind auf Touchgeräten getrennt. Enter bestätigt am Feld, Tab schließt, Escape bricht ab. Der eigene Kalender unterstützt den Leistungszeitraum und bisherige Entwürfe. Flatpickr, Vereinszeiten und Feiertage sind nicht eingebunden. |
| `address_autocomplete`, Personensuche | Die Rechnungsapp behält die lokale Kundenauswahl und die abschaltbare Photon-Suche ab vier Zeichen. Keine Vereinsadressen, keine Änderung der Einwilligung. |
| `menu`, `navigation_history`, `back_button`, Filter und Ankersprünge | Gleiches Navigationsziel vermeidet doppelte Verlaufseinträge. Vorhandene Rücklinks und Listenfilter erhalten den Kontext im Tab. Es gibt keinen zusätzlichen Verlauf aus Seitentiteln, Kundendaten oder Suchbegriffen im Browserspeicher. |
| `flash_message`, `action_message` | Schließbare Seitenmeldungen mit eigenem Layout. Keine Kopie von Meldungen in Session Storage oder eigenen HTTP-Headern. |
| `print`, `safe_area.css` | Beim Drucken erst den Klick abschließen und danach die Leseposition wiederherstellen. Der Rechnungsdruck wartet auf die Seiteneinteilung. Kopfzeile, Dialoge und Aktionen berücksichtigen Bildschirmränder. |
| `application_system_test_case`, `validation_layout_test`, `safe_area_test` | Gemeinsame Hilfen für Controller-Start, frischen Chrome-Tab, Hell/Dunkel, Mobil/Desktop und simulierte Bildschirmausschnitte. Tests der fachlichen Abläufe bleiben lokal. |

Die Prüfung betrifft die gemeinsamen Bedienmuster. Eigene Oberflächen für
Vereinsprojekte, Besuche, Teilnehmer, Terminplanung, Push-Nachrichten,
Dokumentenverwaltung und Analysechat sind nicht Bestandteil dieser App.
Bei Änderungen an einem solchen Modul dessen allgemeine Bedienmuster prüfen,
sofern hier eine entsprechende Oberfläche existiert.

## Bereits übernommen

- **Tagesstand sichern.** Wie in `script/backup/production.rb` wird eine neue
  Kopie vor dem Austausch geprüft. Hier genügt für die Hauptdatenbank
  `BackupDatabaseJob` mit SQLite. Ein Fehler darf weder die letzte gute
  Kopie ersetzen noch die Aufbewahrung auslösen. Der Test arbeitet in einem
  eigenen temporären Verzeichnis. Grenzen und Betrieb stehen in
  [Deployment](deployment.md#daten-übernehmen-und-sichern).
- **Browser bedienen.** Wie im dortigen `test/application_system_test_case.rb`
  wartet `visit` auf die Stimulus-Controller. Nach einem Turbo-Wechsel zuerst
  das erwartete neue Element prüfen, bei Bedarf dann
  `wait_for_page_controllers` verwenden. Für die Seitenbreite gibt es
  `assert_no_horizontal_overflow`. Offene Dialoge und Druckseiten brauchen
  eigene Prüfungen, weil sie innerhalb einer passenden Seite überlaufen können.

- **Listen filtern.** Die Suche in Rechnungen und Buchungen merkt sich beim
  Zurückgehen die Auswahl im Tab. Filter wirken auf die geladenen Zeilen
  des jeweiligen Bereichs. Jahreszahlen und Zuordnungen bleiben unverändert.
- **Betrieb.** Sicherungen auf dem Server, Betriebsprüfungen und
  Wiederherstellungsprobe sind vorbereitet. Siehe [Betrieb](betrieb.md).

## Wo ein Vergleich als Nächstes lohnt

1. **Formularfehler auf dem iPhone.** Vorbild ist
   `test/system/validation_layout_test.rb`. Bei Änderungen am gemeinsamen
   Belegformular nach einem fehlgeschlagenen Speichern das fehlerhafte Feld,
   den Hinweis und die untere Aktionsleiste gemeinsam prüfen. Kleine Breite,
   helles und dunkles Farbschema sowie Tastaturfokus einbeziehen. Die
   bestehende Druckansicht getrennt prüfen.
2. **Lokale HTTP-Links.** Das Vereinsprojekt erkennt in
   `config/puma/local_https_gateway.rb` unverschlüsselte Aufrufe und leitet
   sie auf HTTPS am gleichen Port um. Dafür läuft Puma auf einem zweiten
   internen Port. Hier bleibt der direkte Start auf
   [https://localhost:4000](https://localhost:4000). Falls alte Links häufig
   stören, vor einer Übernahme Pfad, Suchparameter, IPv4, IPv6 und das
   Beenden beider Listener testen. Das Zertifikatsvertrauen bleibt separat.

## Grenzen

Das Vereinsprojekt protokolliert Änderungen mehrerer Mitarbeitender über
SQLite-Trigger. Hier zeichnet `BookingEvent` ausgewählte Änderungen an
Einzelbuchungen ohne frühere Beschreibungstexte auf. Der Verlauf gehört
zum Datenexport und wird mit dem Workspace gelöscht.
