# Datenschutz vor dem öffentlichen Start

Arbeitsstand für die Prüfung des Betriebs bei Hetzner. Die vertragliche und
rechtliche Freigabe steht aus. Keine Kundendaten in dieser Datei ablegen.

## Datenflüsse und technische Maßnahmen

| Bereich | Verarbeitung und Schutz | Löschung oder Grenze |
| --- | --- | --- |
| Gast | Signiertes Cookie, serverseitiger Bereich, in Produktion HTTPS und HttpOnly | Gast und unbestätigtes Konto nach drei Monaten Inaktivität. Ein verlorenes Cookie verhindert den Zugriff. |
| Konto | Passwort als bcrypt-Hash. Pro Anmeldung zufälliger Schlüssel mit serverseitigem SHA-256-Prüfwert. Gespeichert werden Browserfamilie und Zeitangaben. | Widerruf beim Abmelden, Passwortwechsel und Löschen. Schlüsselwechsel nach sieben Tagen bei nächster Nutzung. Ablauf nach 30 Tagen, tägliche Bereinigung. |
| Geschäftsdaten | Zugriff über den eigenen Workspace. Trennungstests mit zwei Konten, persönlicher Export und vollständige Bereichslöschung. | Bestätigtes Konto bis zur Löschung. Ausgewählte Änderungsangaben zu Einzelbuchungen bleiben bis dahin erhalten. |
| Dokumente | E-Rechnungsviewer im Browser. Separater serverseitiger Summenimport mit Vorschau und Bestätigung. | CSV bis 1 MB, sevdesk-PDF bis 10 MB. Originale selbst aufbewahren. |
| Externe Dienste | Hetzner für Server und Mail. Photon bei aktivierter Adresssuche, Websiteabruf bei Impressumssuche. GitHub für Betriebsmeldungen und freiwillige öffentliche Fehlerberichte. | Tatsächliche Anbieter, Fristen, Speicherorte und Zugriffe unten prüfen. |
| Sicherungen | Sieben Tagesstände und eine Kopie vor dem Deployment im selben Volume. Automatische Struktur- und Wiederherstellungstests. | Ohne zusätzliche Dateiverschlüsselung. Der Stand vor dem Deployment bleibt bis zum nächsten erfolgreichen Austausch bestehen. Kein Schutz bei Verlust des Volumes. |

## Prüfpunkte für den Betreiber

- [Impressum](https://manuelbeck.software/impressum/) dem Angebot eindeutig
  zuordnen und Angaben nach [§ 5 DDG](https://www.gesetze-im-internet.de/ddg/__5.html)
  prüfen. Kontaktadresse und Zuständigkeit für Anfragen dokumentieren.
- Für Konto, Betrieb, fremde Kunden- und Rechnungsdaten, Support und freiwillige
  Zahlungen jeweils tatsächliche Zwecke, Rechtsgrundlage und Rollen festhalten.
  Klären, für welche Leistungen ein Vertrag mit den Nutzern erforderlich ist.
  Bei Auftragsverarbeitung Weisungen, Vertraulichkeit, Unterauftragnehmer,
  Unterstützung bei Betroffenenrechten, Löschung und Kontrollen regeln.
- [Hetzner](https://www.hetzner.com/de/legal/privacy-policy/) mit den gebuchten
  Produkten abgleichen. Verträge, Rechenzentrum, Mailstandort, Unterauftragnehmer,
  Protokollierung und Drittlandbezüge einschließlich GitHub prüfen. Nachweise
  außerhalb des öffentlichen Repositorys aufbewahren.
- Tatsächliche Aufbewahrung bei Proxy, Docker, Hosting, Mail und Support prüfen.
  Keine vollständigen URLs mit Bestätigungs- oder Reset-Token protokollieren.
  Löschfristen festlegen und in der Datenschutzerklärung nachtragen.
- Berechtigungen für SSH, GitHub und Hosting auf die benötigten Personen
  beschränken, Mehrfaktoranmeldung und Wiederherstellungszugänge prüfen.
  Keine Geschäftsdaten in Fehlermeldungen, Screenshots oder GitHub-Logs.
- Hinweise unter /nutzung und /datenschutz einschließlich der Rechtsgrundlagen
  sowie die Behandlung freiwilliger Zahlungen auf Privatkonto und PayPal
  fachlich prüfen. Keine Spendenbescheinigung oder steuerliche Abziehbarkeit zusagen.
- Bei einem Vorfall Zugriffe begrenzen, betroffene Daten und Zeitraum
  dokumentieren, Verantwortliche einbeziehen und mögliche Melde- und
  Benachrichtigungspflichten unmittelbar bewerten. Nach einer Wiederherstellung
  gelöschte Bereiche und widerrufene Anmeldungen vor Freigabe berücksichtigen.

Prüfgrundlage ist die [DSGVO](https://eur-lex.europa.eu/legal-content/DE/TXT/?uri=CELEX%3A32016R0679),
insbesondere Art. 5, 6, 13, 14, 28 und 32 bis 34.
