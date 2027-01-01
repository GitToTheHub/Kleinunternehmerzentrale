require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "Seiten verwenden wechselnde Nonces für die Importmap" do
    get root_url
    policy = response.headers.fetch("Content-Security-Policy")
    nonce = policy[/script-src 'self' 'nonce-([^']+)'/, 1]
    assert_predicate nonce, :present?
    assert_select "script[type=importmap][nonce=?]", nonce
    assert_includes policy, "object-src 'none'"
    get kontakt_url
    assert_not_includes response.headers.fetch("Content-Security-Policy"), nonce
  end

  test "Hinweise und Fehlerseiten führen ohne externe Dienste zum Kontakt" do
    get nutzung_url
    assert_select "a[href=?]", kontakt_path
    %w[400 404 406-unsupported-browser 422 500].each do |code|
      html = Nokogiri::HTML5(Rails.root.join("public", "#{code}.html").read)
      assert_equal "de", html.at_css("html")["lang"]
      assert html.at_css("a[href='/kontakt']")
      assert_empty html.css("script")
    end
  end

  test "Startseite verlinkt das App-Manifest" do
    get root_url
    assert_select "link[rel=manifest][href=?]", pwa_manifest_path(format: :json)
    get pwa_manifest_url(format: :json)
    assert_response :success
    assert_equal "/", JSON.parse(response.body).fetch("start_url")
  end

  test "Beispielbetrieb simuliert eine Zahlung ohne Daten zu speichern" do
    assert_no_difference [ "Workspace.count", "BookkeepingEntry.count", "Invoice.count" ] do
      get beispielbetrieb_url
      assert_select "#ergebnis", /810,00/
      get beispielbetrieb_url(bezahlt: "1")
      assert_select "#ergebnis", /1.110,00/
    end
  end

  test "Kontakt warnt vor öffentlichen Kundendaten" do
    get kontakt_url
    assert_select "a[href^='mailto:']"
    assert_select "a[href='https://github.com/GitToTheHub/Kleinunternehmerzentrale/issues']"
    assert_select "main", /keine Rechnungen/
  end

  test "Datenschutzerklärung nennt den Adressdienst Photon" do
    get datenschutz_url
    assert_response :success
    assert_select "h1", "Datenschutzerklärung"
    assert_select "main", /Photon/
    assert_select "main", /IP-Adresse/
  end

  test "Infoseiten und Buchungsformular erklären die eigene Buchhaltung ohne Kanzleiverweise" do
    [ root_path, hilfe_path, spenden_path, vorteile_path, nutzung_path, gruendungskosten_path,
      gewerbeanmeldung_path, new_bookkeeping_entry_path(kind: "expense") ].each do |path|
      get path
      assert_response :success
      assert_no_match(/Steuerberat|Steuerkanzlei|Steuer- oder Rechtsberatung/i, response.body, path)
    end
  end

  test "Startseite wird angezeigt" do
    get root_url
    assert_response :success
    assert_select "h1", /Einnahmen und Ausgaben/
    assert_select "p", /Rechnungen schreiben, Zahlungen erfassen und deine EÜR vorbereiten/
    assert_select "p", /Für Selbstständige, die die Kleinunternehmerregelung nutzen/
    assert_select "h2", "Was du mit der App machen kannst"
    assert_select ".guide-card__title", "Rechnungen schreiben"
    assert_select ".guide-card__title", "Zahlungen erfassen"
    assert_select ".guide-card__title", "EÜR vorbereiten"
    assert_select "h2", "Buchhaltung braucht Einarbeitung"
    assert_select "h2", "Zahlungen erfassen, Belege getrennt aufbewahren"
    assert_select "main", /Belege kannst du derzeit nicht hochladen, auslesen oder als Belegdatei buchen und archivieren/
    assert_select "main", /Eine direkte Übermittlung gibt es nicht/
    assert_select "h3", "So prüfst du deine Buchungen selbst"
    assert_select "a[href=?]", e_invoice_viewer_path
    assert_select "a[href=?]", hilfe_path(anchor: "buchhaltung-im-alltag")
    assert_select "h2", "Was ist ein Einzelunternehmen?"
    assert_select "main", /Die Kleinunternehmerregelung betrifft die Umsatzsteuer; „Einzelunternehmen“ bedeutet/
    assert_select "main", /grundsätzlich auch mit deinem Privatvermögen/
    assert_select "h2", "Wir helfen auch beim Start"
    assert_select "h2", "Die Kleinunternehmerregelung – kurz erklärt"
    assert_select "p", /Du schreibst Rechnungen ohne Umsatzsteuer/
    assert_select "p", /Umsatzsteuer auf geschäftliche Einkäufe nicht zurück/
  end

  test "Gründungskosten-Seite wird angezeigt" do
    get gruendungskosten_url
    assert_response :success
    assert_select "h1", /Kleingewerbe/
    assert_select "td", /kostenlos/
  end

  test "Gewerbeanmeldung-Seite wird angezeigt" do
    get gewerbeanmeldung_url
    assert_response :success
    assert_select "h1", /Gewerbeanmeldung/
    assert_select "h2", "Gewerbe oder freier Beruf?"
    assert_select "h2", "Was bedeutet Einzelunternehmen?"
    assert_select "h2", "Einfache Buchführung oder doppelte Buchführung?"
    assert_select "main", /Kontenrahmen wie SKR03 an/
    assert_select "main", /Eine solche Sortierung allein heißt noch nicht, dass du doppelte Buchführung machen musst/
    assert_select "main", /entscheidet nicht darüber, ob du eine EÜR machen darfst/
    assert_select "main", /Sie kann trotzdem die Kleinunternehmerregelung nutzen/
    assert_select "h2", "Was müssen Freiberufler aufschreiben und abgeben?"
    assert_select "p", /Die Kleinunternehmerregelung ändert daran nichts/
    assert_select "main", /In diesem Fragebogen kannst du auch wählen/
    assert_select "main", /grundsätzlich mindestens fünf Jahre/
  end

  test "Vorteile-Seite wird angezeigt" do
    get vorteile_url
    assert_response :success
    assert_select "h1", "Vorteile der Kleinunternehmerregelung"
    assert_select "h2", "Was bedeutet die Regelung für dich?"
    assert_select "h2", "Was Selbstständige außerdem wissen sollten"
    assert_select "h3", "Du kannst bei der Gründung wählen"
    assert_select "main", /Wenn du die Voraussetzungen erfüllst, kannst du bei der Gründung/
    assert_select "h3", "Einkommensteuer: Es zählt vor allem dein Gewinn"
    assert_select "h3", "Krankenversicherung: Es gibt einen Mindestbeitrag"
    assert_select "h3", "GKV oder private Krankenversicherung?"
    assert_select "main", /Im normalen Alltag musst du keine regelmäßigen Meldungen zur Umsatzsteuer abgeben/
    assert_select "main", /Software-Abo oder Online-Werbung/
    assert_select "main", /selbst berechnen, melden und bezahlen/
    assert_select "main", /Er gilt für alle Menschen, nicht nur für Kleinunternehmer/
    assert_select "main", /Das ist kein Geld, das du wirklich verdient hast/
    assert_select "main", /Der Mindestbetrag kann sich jedes Jahr ändern/
    assert_select "strong", /Du schreibst deinen Kundinnen und Kunden Rechnungen ohne Umsatzsteuer/
    assert_select "strong", /Umsatzsteuer auf geschäftliche Einkäufe nicht zurück/
  end
end
