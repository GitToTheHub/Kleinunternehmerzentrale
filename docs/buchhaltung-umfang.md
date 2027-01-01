# Verständliche Buchhaltung: Entwicklungsumfang

## Ziel

Die nächste Entwicklungsstufe unterstützt einen kleinen IT-Dienstleistungsbetrieb:
Softwareentwicklung, Webseiten- und Anwendungsbetreuung sowie IT-Support.
Jede Eingabe und jede Auswirkung auf die Jahressummen soll nachvollziehbar sein.
Die Anwendung bildet zunächst keine vollständige Buchhaltungssoftware für alle
Berufsgruppen ab. Persönliche Beträge, Verträge und Aufenthaltsdaten gehören
nicht in diese Dokumentation.

## Benötigter Kern

- Rechnungen erstellen und tatsächliche Kundenzahlungen zuordnen.
- Bezahlte betriebliche Kosten erfassen, insbesondere Hosting, Server,
  Software und Telekommunikation.
- Bei gemischten laufenden Kosten Gesamtbetrag, betriebliche Nutzung und
  deren Begründung erhalten; die Aufteilung sichtbar erklären.
- Betriebliche und private Zahlungen unterscheiden, auch bei einzelnen
  Geschäftsvorfällen auf dem Privatkonto. Automatische Einlagen und Entnahmen
  nicht ein zweites Mal erfassen.
- Geräte mit Anschaffungsdaten, bisherigem Kostenabzug und privater Nutzung
  nachvollziehbar verwalten. Neue Anschaffung und Übernahme eines bestehenden
  Geräts unterscheiden.
- Einnahmen, abziehbare Ausgaben und Gewinn je Kalenderjahr zeigen und die
  enthaltenen Buchungen sowie steuerlichen Anpassungen erklären.
- Geprüfte bisherige Jahressummen nach Vorschau übernehmen. Der letzte
  vollständig erfasste Zahlungstag bestimmt den Anschlusszeitraum; das
  Erstellungsdatum einer Auswertung ist dafür kein Beleg.
- Belegnummern als Verbindung zu getrennt aufbewahrten Originalbelegen nutzen.
  Die Anwendung enthält derzeit kein Belegarchiv.

## Einstieg über einen konkreten Vorgang

Die Jahresübersicht zeigt nur belegte Buchungsgruppen. „Wie buche ich das?“
führt über eine konkrete Frage zur passenden Eingabe: Bei Serverkosten zählt
die Leistung, beim Smartphone der Unterschied zwischen Kauf und Vertrag. Die
Auswahl setzt nur änderbare Formularwerte. Kein Markenname bestimmt allein
eine Kategorie, einen Nutzungsanteil oder eine Abschreibungsdauer.

Privat bezahlt und privat genutzt sind zwei verschiedene Fragen. Bei gemischten
Kosten bezieht sich die automatische Einlage nur auf den betrieblichen Anteil.
Geld für eine fremde Rechnung vorzustrecken ist nicht dasselbe wie die eigene
Rechnung privat zu bezahlen. Für durchlaufende Posten gibt es keine eigene
Verwaltung (siehe [§ 4 Abs. 3 EStG](https://www.gesetze-im-internet.de/estg/__4.html)).

Bei den Fragen zu Hosting, Tarifen und Software-Abos öffnet sich die passende
Ausgabe direkt unter der Auswahl. Die Zuordnung lässt sich am Formular ändern.
Der Kauf oder die Übernahme eines Geräts führt ins Anlageverzeichnis.

## Zahlung über PayPal, Stripe, eBay oder GitHub Sponsors

„Geld erhalten“ fragt zuerst nach dem Zahlungsweg (Überweisung, Bargeld
oder „Zahlungsdienst“). Alle drei Karten bleiben sichtbar. Unter der markierten
Auswahl „Zahlungsdienst“ erscheinen die Anbieter auf derselben Seite.
Nach der Wahl von Stripe erscheinen darunter Direktabruf, Bericht und manuelle Eingabe.
Die Eingabe für den gewählten Weg wird darunter nachgeladen. Bei Überweisungen
bleibt nur die Wahl zwischen Geschäfts- und Privatkonto. Erst die Prüfung oder
das Speichern verlässt die Seite. Direktlinks zu den Formularen bleiben nutzbar.
Bei Stripe hilft der Status, den tatsächlichen Eingang von
einer Reservierung oder der späteren Freigabe zu unterscheiden. Die App zeigt
das Jahr zum eingegebenen Datum an, prüft aber keine Daten bei Stripe.
Die Statusauswahl gehört nur zur Vorschau, nicht zur gespeicherten Buchung.

`BookkeepingEntry.payment_service` ist eine optionale Angabe zum Zahlungsweg,
kein zweites Konto. Sie lässt sich bei Einnahmen, Ausgaben, Rechnungszahlungen
und Rückzahlungen erfassen. Sie erscheint in der Suche und in beiden Exporten.
Alte Buchungen bleiben ohne automatische Zuordnung. Für automatische private
Geldbewegungen zählt weiterhin `payment_account`, nicht der Dienst.

Unter „Neue Buchung“ führt eine eigene Auswahl zur Erfassung einer einzelnen
betrieblichen Plattformzahlung in Euro. Die Zahlung vor Abzügen und die bewusst
gewählten Kosten (Transaktionsgebühr, zusätzlich berechnete Gebühr oder bei
eBay Versandetikett) werden zuerst nach Jahr aufgeschlüsselt. Nur eine direkt
verrechnete Gebühr übernimmt bei leerem Datum den Tag der Einnahme.
Der Restbetrag dient dem Abgleich und wird nicht zusätzlich gebucht.

`PlatformPayment` erstellt nach Bestätigung der signierten Vorschau gemeinsam
gewöhnliche `BookkeepingEntry`-Einträge mit derselben Belegnummer. Eine schon
verwendete Belegnummer im eigenen Bereich stoppt diesen Ablauf. Unterschiedliche
IDs für dieselbe GitHub- und Stripe-Zahlung erkennt die App nicht automatisch.
Die Einträge lassen sich anschließend einzeln ändern und löschen. Es gibt keine
dauerhafte Gruppenverknüpfung, automatische Währungsumrechnung oder Kontensynchronisation.
Zahlungen zu vorhandenen Rechnungen werden weiterhin bei der Rechnung erfasst.

Die [Hilfe zum Zufluss](../app/views/pages/_payment_timing.html.erb) unterscheidet
den Eingang beim bevollmächtigten Zahlungsdienst, die Freigabe und die Auszahlung.
Das Zahlungsdatum wird manuell geprüft. Weder der Plattformstatus noch der
Versandnachweis löst eine automatische Zuordnung zum Steuerjahr aus.

## Stripe direkt abrufen

Unter „Geld erhalten → Zahlungsdienst → Stripe“ liest die App auf Knopfdruck ausschließlich
[Saldenbewegungen](https://docs.stripe.com/api/balance_transactions/list)
per HTTPS-GET. Bei eingerichteter Stripe App kann ein bestätigtes Konto die
Verbindung direkt bei Stripe freigeben. Andernfalls einen
[eingeschränkten API-Schlüssel](https://dashboard.stripe.com/apikeys)
mit Leserecht für „Balance“ verwenden, keine Schreibrechte erteilen. Ein
Testschlüssel prüft nur die Verbindung. Kein automatischer Abruf, keine
Webhooks, keine Auszahlungen und keine Änderungen bei Stripe.

Der Abruf verwendet Berliner Kalendertage einschließlich des Endtags. Die
Vorgabe umfasst heute und die 29 Tage davor. Bei mehr als 200 Vorgängen wird
kein Teilimport angeboten. Wähle in diesem Fall einen kürzeren Zeitraum.
Beträge der Euro-Saldenbewegungen werden aus Cent umgerechnet. Der Import schlägt
das Erstellungsdatum der Saldenbewegung vor. Auch bei ausstehender Freigabe
ist das kein Nachweis einer bloßen Kartenreservierung. Bei einem Jahreswechsel
zeigt die App das vorgeschlagene EÜR-Jahr; der Tag bleibt bis zur Prüfung änderbar.
CSV und API verwenden dieselbe Zuordnung, Vorschau und Dublettenprüfung.

Ohne ausdrückliche Auswahl wird kein Schlüssel gespeichert. Im bestätigten
Konto kann der Live-Schlüssel nach erfolgreichem Abruf verschlüsselt am Workspace
gespeichert werden. Die Verschlüsselung ist an die Workspace-ID und an einen
aus dem Rails-Anwendungsgeheimnis abgeleiteten Schlüssel gebunden.
Nach Austausch des Geheimnisses ggf. die Verbindung trennen und neu einrichten.
Die Trennung löscht nur den lokalen Zugang, nicht den Stripe-Schlüssel beim
Anbieter oder frühere Buchungen. Der Zugang wird nicht exportiert.

### Einrichtung der Freigabe durch den Betreiber

Die Schaltfläche „Mit Stripe verbinden“ setzt eine für den Live-Modus
eingerichtete [Stripe App mit OAuth](https://docs.stripe.com/stripe-apps/api-authentication/oauth)
voraus. In der Stripe CLI eine App erstellen und im Manifest die folgenden
Felder mit der tatsächlichen HTTPS-Adresse des Betriebs setzen:

```json
{
  "stripe_api_access_type": "oauth",
  "distribution_type": "public",
  "allowed_redirect_uris": ["https://kleinunternehmerzentrale.de/buchhaltung/stripe/freigabe"],
  "permissions": [
    { "permission": "balance_read", "purpose": "Zahlungen und Gebühren zur Prüfung für die Buchhaltung lesen." }
  ]
}
```

Nach dem Hochladen bei Stripe zuerst den externen Test einrichten und den
Zugriff auf Saldenbewegungen prüfen. Öffentliche Installationslinks funktionieren
erst nach Veröffentlichung durch Stripe. Eine Kontoverbindung wird nur
für Live-Freigaben gespeichert. Die Rails-Umgebung benötigt:

- `STRIPE_APP_CLIENT_ID`: Client-ID aus dem passenden Installationslink.
- `STRIPE_APP_REDIRECT_URI`: exakt die registrierte Rücksprungadresse einschließlich
  Pfad und ggf. Port. Nur bei Übereinstimmung mit der aktuellen HTTPS-Adresse
  erscheint der Freigabelink.
- `STRIPE_APP_OAUTH_KEY`: eingeschränkter Live-Schlüssel des App-Betreibers
  ausschließlich für den Tokenaustausch (Stripe „Connect OAuth“: Schreiben).
  Nicht mit dem Leseschlüssel eines Nutzers verwechseln. Nur als Secret setzen.

Keine Query-Strings der Rücksprungadresse in Proxy-Logs übernehmen. Rails
filtert Code und Statuswert. Die Rückkehr ist an die jeweilige Anmeldung und
den Workspace gebunden. Der Server erneuert den Zugang bei Bedarf und speichert
die rotierten Zugangsdaten verschlüsselt. Bei Stripe widerruft der Nutzer
den Zugriff durch Deinstallation; die lokale Trennung löscht nur die lokale Freigabe.

## Stripe-Saldenbericht

Der Browser liest den [Einzelbericht über Saldoänderungen](https://docs.stripe.com/reports/balance)
als UTF-8-CSV mit englischen Spaltennamen (Komma oder Semikolon, maximal
200 Zeilen und 5 MB). Als Zeitzone beim Export Berlin wählen. Die Datei selbst
wird nicht hochgeladen. Erst „Zahlungen zuordnen“ übermittelt die ausgewählten
Spalten und erkannte Hinweise zum Zahlungsgrund oder zu Radar, keine Freitexte aus dem Bericht.
Erstellungsdatum und Freigabe belegen allein noch keinen Zufluss. Bei
unterschiedlichen Jahren bleibt der Zahlungstag bewusst offen.

`StripeReport` prüft die EUR-Beträge und kennzeichnet nicht unterstützte Zeilen.
Direktabruf und CSV nutzen dieselben Suchmuster für Vorschläge. Ohne eindeutigen
Hinweis oder Rechnungskandidaten bleibt die Beschreibung neutral. Bei einem
Rechnungshinweis, gleich hohen offenen Euro-Rechnungen oder widersprüchlichen
Hinweisen bleibt die Wahl offen. Ein Betrag allein verknüpft keine Rechnung.
Erkannte Gebühren erscheinen als Ausgaben in der Vorschau und lassen sich
überspringen. Die Bestätigung gilt für alle angezeigten Buchungen zusammen.
`StripeImport` erstellt nach Zuordnung und Bestätigung der signierten Vorschau
eine Einnahme und ggf. eine Gebühr bzw. eine separate Gebührenbuchung.
Nur passende offene Euro-Rechnungen können zugeordnet werden. Die Stripe-ID
bleibt als `stripe_transaction_id` auch bei Änderung der Belegnummer erhalten,
wird mit den Buchungen exportiert und gelöscht. Solange eine Buchung mit dieser
ID besteht, wird die ganze Zeile nicht erneut importiert. Andere manuell
vergebene Referenzen müssen selbst abgeglichen werden. Auszahlungen werden
nicht gebucht, Erstattungen werden beim ursprünglichen Vorgang erfasst.

## Unterstützung für Softwareprojekte

Die [Stripe-Hilfe](../app/views/pages/_stripe_guidance.html.erb) erklärt am
Beispiel eines betrieblichen Softwareprojekts, wie Einzelzahlungen, einbehaltene
Gebühren und Bankauszahlungen zusammenhängen. Sie ist bei normalen Einnahmen
und sonstigen laufenden Kosten verlinkt. Die Ausgabensuche schlägt für Stripe
eine Zuordnung vor, entscheidet aber weder über die Art der Leistung noch über
die Umsatzsteuer. Es gibt keinen automatischen Kontenabgleich.

## Bar erhaltene Kundenzahlungen

„Bargeld erhalten“ erfasst die eigene Leistung und auf Wunsch ein zusätzliches
Trinkgeld am selben Tag. `CashReceipt` speichert beide Einträge in einer
Transaktion. Nur der Leistungsbetrag kann eine offene Euro-Rechnung begleichen.
„Nur Trinkgeld“ erfasst ausschließlich den Zusatzbetrag. Die Zuordnung zum
Betrieb oder zur direkten privaten Übernahme erfolgt je Betrag. Spätere Änderungen
und Rückzahlungen betreffen jeweils den einzelnen Eintrag.

Die Tagesübersicht verwendet die tatsächlichen Zahlungstage und berücksichtigt
bare Rückzahlungen mit negativem Vorzeichen. Sie verändert die EÜR nicht.
Grundlagen: [tägliche Aufzeichnungen](https://www.gesetze-im-internet.de/ao_1977/__146.html),
[§ 3 Nr. 51 EStG für Arbeitnehmer](https://www.gesetze-im-internet.de/estg/__3.html)
und [UStAE 10.1 Abs. 5 zum Trinkgeld an Unternehmer](https://usth.bundesfinanzministerium.de/usth/2024/A-Umsatzsteuergesetz/III-Bemessungsgrundlagen/Paragraf-10/inhalt.html).

Die Zahlungsart unterscheidet Geschäftskonto, Privatkonto und Bargeld.
Bei Bargeld wird die Betriebskasse als betrieblicher Bargeldbestand erklärt.
Der Nutzer wählt bewusst, ob das Geld dort bleibt oder unmittelbar vollständig
bzw. teilweise privat übernommen wird. Die gesamte Zahlung bleibt eine
Betriebseinnahme. Nur der private Anteil erzeugt eine automatische Privatentnahme;
eine spätere Übernahme aus der Betriebskasse wird separat gebucht.

`BookkeepingEntry.payment_account = cash` speichert diese Zahlungsart;
`cash_usage` unterscheidet `business`, `private` und `split`.
`cash_private_amount` enthält den privaten Eurobetrag, bei `business` null Euro,
bei `private` den Gesamtbetrag. Bei `split` ist eine positive Teilmenge erforderlich.
Die Einlagen-/Entnahmenauswertung verwendet das tatsächliche Zahlungsjahr,
auch bei abweichendem Steuerjahr der Einnahme. Bei Rückzahlungen gibt die Auswahl
an, aus welchem Bereich das Bargeld zurückgezahlt wird. Bestehende Einträge mit
`business` oder `private` bleiben unverändert. Beide neuen Angaben sind in den
CSV-Exporten enthalten und werden mit dem Workspace gelöscht.

Die Auswahl ist in der Zahlungserfassung, bei Einnahmen in der Buchhaltung und
bei deren Rückzahlungen verfügbar. Sie führt kein Kassenbuch und berechnet keinen
laufenden Kassenbestand. Die Option „Bereits vollständig bezahlt“ bei der
Rechnungserstellung behält ihren bisherigen Ablauf; die neue Aufteilung kann
anschließend an der zugehörigen Buchung bearbeitet werden.

Fachliche Grundlage für Geldentnahmen aus der Kasse:
[ELSTER-Anleitung zur Anlage EÜR 2025, Entnahmen und Einlagen](https://www.elster.de/elsterweb/helpGlobal?themaGlobal=help_euer_ufa_77_2025).

## Grenzen und offene Prüfung

Berufspauschalen anderer Tätigkeiten, Kindertagespflege und landwirtschaftliche
Sonderfälle gehören nicht zum aktuellen Entwicklungsziel. Vorhandene Funktionen
werden nicht ungeprüft gelöscht: Zuerst Abhängigkeiten und gespeicherte Nutzung
prüfen, danach Oberfläche und gegebenenfalls Code gezielt reduzieren.

Ein Auslandsanbieter wird anhand der konkreten Rechnung beurteilt, nicht allein
anhand seines Markennamens. Steuerliche Ansässigkeit, Betriebsstätte und Arbeiten
im Ausland kann die Anwendung nicht aus einer deutschen Gewerbeadresse ableiten.
Diese Fragen müssen vor passenden steuerlichen Voreinstellungen geklärt werden;
sie verhindern nicht die technische Vereinfachung der Anwendung.

Bereits abgegebene Steuererklärungen und übernommene Buchhaltung werden nicht
automatisch korrigiert. Auffällige Einlagen, Entnahmen oder Anlagenwerte sind
anhand der ursprünglichen Vorgänge zu prüfen.

## Vorhandene technische Zuständigkeiten

- `BookkeepingEntry`: Zahlungen, Kontozuordnung und betriebliche Anteile.
- `BookkeepingReport`: Jahressummen und automatische Geldbewegungen.
- `BusinessAsset`, `AssetDepreciation`, `AssetPrivateUse`, `EuerAssetReport`:
  Geräte, Kostenverteilung und private Nutzung.
- `BookkeepingImport`, `SevdeskEuerImport`, `EuerTotalsImport`: geprüfte
  Summenübernahme ohne vollständige Einzelbuchungshistorie.
- `EuerFields`, `EuerForm`, `EuerFormLabels`: gemeinsame Zuordnung zur EÜR.
- `EuerExpensePolicy` und Pauschalen-Services: vorhandene Sonderberechnungen;
  kein Anlass, für den IT-Alltag weitere Pauschalen einzuführen.

Die Vereinfachung verwendet diese Zuständigkeiten weiter. Keine zweite
Berechnungslogik und kein zusätzliches Frontend-System einführen.
