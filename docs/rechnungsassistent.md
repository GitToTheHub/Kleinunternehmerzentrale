# KI-Rechnungsassistent in der Kleinunternehmerzentrale

Der Assistent steht in der lokalen Entwicklungsumgebung unter **Rechnungen → KI-Rechnungsassistent** für angemeldete Konten zur Verfügung. Er bereitet reguläre Kleinunternehmerrechnungen in EUR als bearbeitbare Entwürfe vor.

## Lokales Modell einrichten

1. Installiere [Ollama](https://ollama.com/download) und lade ein lokal ausführbares Modell herunter, das strukturierte Ausgaben unterstützt. Behalte den Modellnamen aus `ollama list` bei.
2. Starte Ollama auf dem Rechner, auf dem Rails läuft. Aktiviere für rein lokale Verarbeitung in Ollama die Einstellung für deaktivierte Cloud-Funktionen (`OLLAMA_NO_CLOUD=1`).
3. Starte Rails mit dem Namen des installierten Modells. Ersetze `MODELLNAME` durch den Eintrag aus `ollama list`.

   ```sh
   INVOICE_ASSISTANT_MODEL=MODELLNAME bin/rails server
   ```

Rails greift auf Ollama unter `127.0.0.1:11434` zu. Ollama erhält die Beschreibung und die erlaubten Rechnungseinheiten. Die Kundenzuordnung sowie die Übernahme gespeicherter Adress-, Zahlungs- und Absenderdaten erfolgen in Rails.

## Entwurf vorbereiten

> Für Musterfirma heute geleisteten IT-Support pauschal mit 100 Euro abrechnen.

Gib bei einem Leistungszeitraum Beginn und Ende an, zum Beispiel „vom 01.10.2026 bis 05.10.2026“. Der Assistent öffnet den Entwurf im gewöhnlichen Rechnungsformular. Dort prüfst du die Daten und schreibst die Rechnung fest. Gibt es mehrere gleichnamige Kunden, wählst du den passenden im Assistenten aus. Bei fehlenden Angaben kannst du die Beschreibung ergänzen und erneut absenden.

Gib den Einzelpreis bei jeder Position mit „Euro“, „EUR“ oder „€“ an. Bei zwei Positionen mit gleichem Preis nenne ihn für beide. Die App vergleicht die genannten Beträge mit den vorgeschlagenen Einzelpreisen, bevor sie den Entwurf speichert.
