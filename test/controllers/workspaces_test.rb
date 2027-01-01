require "test_helper"

class WorkspacesTest < ActionDispatch::IntegrationTest
  def invoice_params(name = "Kundin GmbH")
    {
      invoice: {
        issued_on: "2026-10-05", service_on: "2026-10-05", seller_name: "Muster", seller_email: "muster@example.test", seller_phone: "+49 30 12345678", seller_street: "Weg 1",
        seller_postal_code: "20095", seller_city: "Hamburg", seller_country: "DE", seller_tax_identifier: "12/345/67890",
        buyer_name: name, buyer_street: "Straße 2", buyer_postal_code: "10115", buyer_city: "Berlin", buyer_country: "DE",
        invoice_lines_attributes: { "0" => { description: "Arbeit", quantity: "1", unit_price: "10", unit_code: "HUR" } }
      }
    }
  end

  test "Besucher ohne Eingabe bekommen keinen Bereich" do
    assert_no_difference "Workspace.count" do
      get new_invoice_url
      get invoices_url
    end
  end

  test "die erste Rechnung legt einen Gast-Bereich an und der Hinweis erscheint" do
    get new_invoice_url
    assert_select ".guest-notice", /Du arbeitest ohne Konto/
    assert_difference "Workspace.count", 1 do
      post invoices_url, params: invoice_params
    end
    follow_redirect!
    assert_select ".guest-notice", /3 Monate/
    get invoices_url
    assert_select ".guest-notice", /3 Monate/
    assert_equal Workspace.last, Invoice.last.workspace
    get new_invoice_url
    assert_select ".guest-notice", /3 Monate/
    get root_url
    assert_select ".guest-notice", count: 0
  end

  test "Rechnungen anderer Bereiche sind nicht erreichbar" do
    other = invoices(:one)
    get invoice_url(other)
    assert_response :not_found

    post invoices_url, params: invoice_params
    get invoice_url(other)
    assert_response :not_found
    get invoices_url
    assert_select ".invoice-list__item", 1
  end

  test "Rechnungsnummern zählen je Bereich" do
    post invoices_url, params: invoice_params
    assert_equal "RE-2026-0001", Invoice.last.invoice_number
  end

  test "Formular Entwurf Vorschau und Speicherung verwenden dieselbe eigene Rechnungsnummer" do
    travel_to Time.zone.local(2026, 10, 5) do
      Invoice.where(id: invoices(:one).id).update_all(invoice_number: "RE-2026-0008")

      2.times { post invoices_url, params: invoice_params }
      get new_invoice_url
      assert_select "#invoice-number-preview[readonly][value='RE-2026-0003']"

      patch draft_invoices_url, params: invoice_params, as: :json
      id = response.parsed_body.fetch("draft_id")
      get edit_draft_invoices_url(draft_id: id)
      assert_select "#invoice-number-preview[readonly][value='RE-2026-0003']"

      post preview_invoices_url, params: invoice_params.merge(draft_id: id)
      assert_response :see_other
      follow_redirect!
      assert_response :success
      assert_select ".print-invoice h1", "RE-2026-0003"

      post invoices_url, params: invoice_params
      assert_response :redirect
      invoice = Invoice.order(:id).last
      assert_equal "RE-2026-0003", invoice.invoice_number
      follow_redirect!
      assert_select ".print-invoice h1", "RE-2026-0003"
    end
  end

  test "Formular ohne eigenen Bereich beginnt unabhängig von fremden Rechnungen bei eins" do
    travel_to Time.zone.local(2026, 10, 7) do
      Invoice.where(id: invoices(:one).id).update_all(invoice_number: "RE-2026-0008")

      assert_no_difference "Workspace.count" do
        get new_invoice_url
      end
      assert_select "#invoice-number-preview[readonly][value='RE-2026-0001']"
    end
  end

  test "Konto anlegen übernimmt die bisherigen Daten und Anmelden auf anderem Gerät funktioniert" do
    post invoices_url, params: invoice_params
    workspace = Workspace.last

    post account_url, params: { email: "Ich@Example.de", password: "geheimes-passwort", password_confirmation: "geheimes-passwort" }
    assert_redirected_to invoices_url
    assert_equal workspace, Workspace.find_by(email: "ich@example.de")
    assert_equal 1, workspace.invoices.count

    delete session_url
    get invoices_url
    assert_select ".invoice-list__item", 0
    assert_select ".site-account", count: 0

    post session_url, params: { email: "ich@example.de", password: "falsch" }
    assert_response :unprocessable_entity
    post session_url, params: { email: "ich@example.de", password: "geheimes-passwort" }
    get invoices_url
    assert_select ".invoice-list__item", 1
    assert_select ".guest-notice", /bestätige deine E-Mail/
    assert_select ".site-account", text: "Angemeldet als ich@example.de"
  end

  test "Konto braucht ein ausreichend langes Passwort" do
    post invoices_url, params: invoice_params
    post account_url, params: { email: "a@example.de", password: "kurz", password_confirmation: "kurz" }
    assert_response :unprocessable_entity
    assert_nil Workspace.last.email
  end

  test "Gast-Bereiche werden nach drei Monaten ohne Nutzung gelöscht, Konten und aktive nicht" do
    old = Workspace.create!(last_active_at: 4.months.ago)
    account = Workspace.create!(last_active_at: 4.months.ago, email: "x@example.de", password: "geheimes-passwort", email_confirmed_at: Time.current)
    fresh = Workspace.create!(last_active_at: 2.months.ago)
    old.customers.create!(name: "Alt")

    Workspace.purge_expired_guests

    assert_not Workspace.exists?(old.id)
    assert_equal 0, Customer.where(workspace_id: old.id).count
    assert Workspace.exists?(account.id)
    assert Workspace.exists?(fresh.id)
  end

  test "Kontolöschung verlangt das aktuelle Passwort" do
    post account_url, params: { email: "loeschen@example.test", password: "passwort-test", password_confirmation: "passwort-test" }
    account = Workspace.find_by!(email: "loeschen@example.test")
    [ nil, "falsch" ].each do |password|
      delete account_url, params: { password: password }
      assert Workspace.exists?(account.id)
      assert_match(/Passwort/, flash[:alert])
    end
    delete account_url, params: { password: "passwort-test" }
    assert_not Workspace.exists?(account.id)
  end

  test "Protokollfilter verbirgt Rechnungen und Buchungen" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    data = { "invoice" => { "seller_tax_identifier" => "TEST", "iban" => "TEST", "buyer_name" => "TEST" },
      "bookkeeping_entry" => { "description" => "TEST", "amount" => "TEST" } }
    assert_not_includes filter.filter(data).to_s, "TEST"
  end

  test "Alle Daten löschen entfernt den Bereich" do
    post invoices_url, params: invoice_params
    assert_difference "Workspace.count", -1 do
      delete account_url
    end
    assert_equal 0, Invoice.where(buyer_name: "Kundin GmbH").count
  end

  test "gespeicherte Rechnungen lassen sich nicht mehr ändern" do
    post invoices_url, params: invoice_params
    invoice = Invoice.last
    assert_raises(ActiveRecord::ReadOnlyRecord) { invoice.update!(buyer_name: "Anders") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { invoice.invoice_lines.first.update!(unit_price: 1) }
  end

  test "Startseite zeigt immer nur den nächsten Schritt und merkt sich erledigte" do
    get root_url
    assert_select ".start-guide h2", "Tätigkeit anmelden"
    assert_select ".start-guide", /Schritt 1 von 5/

    patch start_step_url("anmelden")
    follow_redirect!
    assert_select ".start-guide h2", "Fragebogen vom Finanzamt ausfüllen"

    patch start_step_url("unbekannt")
    patch start_step_url("finanzamt")
    get root_url
    assert_select ".start-guide h2", "Erste Rechnung schreiben"

    post invoices_url, params: invoice_params
    get root_url
    assert_select ".start-guide h2", "Einnahmen und Ausgaben aufschreiben"
  end

  test "nach der ersten Rechnung gibt es einen Hinweis, nach der zweiten nicht" do
    post invoices_url, params: invoice_params
    follow_redirect!
    assert_select ".first-invoice-tip", /8 Jahre/

    post invoices_url, params: invoice_params("Zweite AG")
    follow_redirect!
    assert_select ".first-invoice-tip", 0
  end

  test "Rechnung stornieren: Stornorechnung mit negativen Beträgen, Verweis in der XRechnung, Vorlage für die Korrektur" do
    post invoices_url, params: invoice_params.deep_merge(invoice: { seller_email: "a@example.de", buyer_email: "b@example.de" })
    original = Invoice.last

    assert_difference "Invoice.count", 1 do
      post cancel_invoice_url(original)
    end
    assert_redirected_to new_invoice_url(copy_from: original.id)
    storno = original.reload.cancellation
    assert storno.cancellation?
    assert_equal(-10, storno.total)
    assert_equal original.net_total, -storno.net_total

    get invoice_url(storno)
    assert_select ".eyebrow", "Stornorechnung"
    assert_select ".invoice-cancellation-note", /#{original.invoice_number}/

    get xrechnung_invoice_url(storno)
    assert_includes response.body, "<ram:TypeCode>384</ram:TypeCode>"
    assert_match %r{<ram:InvoiceReferencedDocument>\s*<ram:IssuerAssignedID>#{original.invoice_number}</ram:IssuerAssignedID>}, response.body

    get invoice_url(original)
    assert_select ".invoice-status", /storniert durch #{storno.invoice_number}/

    get new_invoice_url(copy_from: original.id)
    assert_select "input[name='invoice[buyer_name]'][value='Kundin GmbH']"
    assert_select "input[name='invoice[invoice_lines_attributes][0][unit_price]'][value='10,00']"

    assert_no_difference "Invoice.count" do
      post cancel_invoice_url(original)
      post cancel_invoice_url(storno)
    end
  end

  test "fremde Rechnungen lassen sich nicht stornieren" do
    assert_no_difference "Invoice.count" do
      post cancel_invoice_url(invoices(:one))
    end
    assert_response :not_found
  end

  test "Storno zählt beim Umsatz mit und hebt ihn auf" do
    travel_to Time.zone.local(2026, 11, 10)
    post invoices_url, params: invoice_params
    original = Invoice.last
    post cancel_invoice_url(original)
    assert_equal 0, RevenueLimits.new(original.workspace).current_revenue
  end

  test "Datenexport liefert ZIP mit CSV und XRechnung nur für den eigenen Bereich" do
    get export_url
    assert_redirected_to invoices_url

    post invoices_url, params: invoice_params.deep_merge(invoice: { seller_email: "a@example.de", buyer_email: "b@example.de", buyer_name: "=Evil" })
    number = Invoice.last.invoice_number
    draft = Invoice.last.workspace.invoice_drafts.create!(data: { "buyer_name" => "Entwurfskunde" }, resume_section: "invoice-step-dates")
    second = Invoice.last.workspace.invoice_drafts.create!(data: { "buyer_name" => "Zweiter Entwurf" })
    Invoice.last.workspace.invoice_drafts.create!(data: {}, status: :discarded, resume_section: "invoice-step-lines")
    workspaces(:one).invoice_drafts.create!(data: { "buyer_name" => "Fremder Entwurf" }, resume_section: "invoice-step-buyer")

    get export_url
    assert_response :success
    entries = {}
    Zip::InputStream.open(StringIO.new(response.body)) do |zip|
      while (entry = zip.get_next_entry)
        entries[entry.name] = zip.read.force_encoding("UTF-8")
      end
    end
    assert_equal [ "absender.csv", "angebote-und-auftraege.json", "rechnungs-auftragsbezug.json", "einstellungen.json", "kunden.csv", "positionen.csv", "rechnungen.csv", "entwuerfe/#{draft.id}.json", "entwuerfe/#{second.id}.json", "entwuerfe/bearbeitungsbereiche.json", "xrechnung/#{number}.xml" ].sort, entries.keys.sort
    assert_includes entries["rechnungen.csv"], number
    assert_includes entries["rechnungen.csv"], "'=Evil"
    assert_not_includes entries["rechnungen.csv"], invoices(:one).invoice_number
    assert_includes entries["entwuerfe/#{draft.id}.json"], "Entwurfskunde"
    assert_equal({ draft.id.to_s => "invoice-step-dates", second.id.to_s => nil }, JSON.parse(entries.fetch("entwuerfe/bearbeitungsbereiche.json")))
  end

  test "Spendenseite zeigt Privatkonto, PayPal und GitHub Sponsors mit Symbolen" do
    get spenden_url
    assert_response :success
    assert_select ".donation-methods h3 svg[aria-hidden=true]", count: 3
    assert_select ".donation-methods p", /Privatkonto bei der Stadtsparkasse Cuxhaven/
    assert_select ".donation-address", "DE80 2415 0001 0025 3347 31"
    assert_select ".donation-address", "manuelbeck87@outlook.de"
    assert_select "a[href='https://github.com/sponsors/GitToTheHub']"
  end
end
