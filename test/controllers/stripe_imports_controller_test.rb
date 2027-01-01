require "test_helper"

class StripeImportsControllerTest < ActionDispatch::IntegrationTest
  def charge(**values)
    { balance_transaction_id: "txn_sale", currency: "eur", reporting_category: "charge", created: "2025-12-31 23:59:15",
      available_on: "2026-01-07", gross: "9,30", fee: "0.70", net: "8.60", charge_id: "ch_example" }.merge(values)
  end

  def review(*rows)
    post review_stripe_imports_path, params: { stripe_rows: rows.to_json }
    assert_response :success
    css_select("input[name=token]").first&.[]("value")
  end

  def preview(token, **choices)
    post preview_stripe_imports_path, params: { token: token, choices: choices }
    css_select("input[name=token]").first&.[]("value")
  end

  test "eindeutige Gebühr benötigt keine Auswahl und unbeschriftete Zahlung keinen erfundenen Zweck" do
    token = review(charge, charge(balance_transaction_id: "txn_fee", reporting_category: "fee", gross: "-0.10", net: "-0.10", fee: "0", radar: true))
    assert_select "select[name='choices[txn_sale][purpose]'] option[selected]", "Keine Rechnung verknüpfen"
    assert_select ".stripe-row details", count: 0
    assert_select ".stripe-row legend", "1. Zahlung 9,30 €"
    assert_select ".stripe-row p", /von 9,30 € direkt 0,70 € Gebühr abgezogen.*8,60 €.*übrig/m
    assert_select ".stripe-row p", /9,30 € als Einnahme und 0,70 € als Ausgabe/
    assert_select ".stripe-row p", /Laut Stripe-Bericht .*07.01.2026/
    assert_select ".stripe-row strong", text: /„Verfügbar“|„Ausstehend“/, count: 0
    assert_select ".stripe-row legend", "2. Radar-Gebühr 0,10 €"
    assert_select ".stripe-row p", /Betrugsrisiken/
    assert_select ".stripe-meta", /Erstellt: 31\.12\.2025\s+· Verfügbar: 07\.01\.2026\s+· Stripe-Transaktions-ID .*txn_fee/
    assert_select ".stripe-recognition strong", "Als Betriebseinnahme erkannt."
    assert_select ".stripe-recognition strong", "Als Betriebsausgabe erkannt."
    assert_select "select[name='choices[txn_fee][purpose]']", count: 0
    assert_no_difference "BookkeepingEntry.count" do
      preview(token, txn_sale: { paid_on: "2025-12-31" }, txn_fee: { paid_on: "2026-01-01" })
      assert_response :success
      assert_select "main", /Stripe: Radar/
      assert_select "main", /Stripe: Betriebseinnahme ohne Rechnungszuordnung/
    end
  end

  test "erkannter Zweck bleibt änderbar und fremde Texte werden nicht als Vorschlag übernommen" do
    review(charge(hint: "support"), charge(balance_transaction_id: "txn_other", hint: "invoice:42"))
    assert_select "select[name='choices[txn_sale][purpose]'] option[selected]", "Freiwillige Unterstützung"
    assert_select "select[name='choices[txn_other][purpose]'] option[selected]", "Keine Rechnung verknüpfen"
    review(charge(hint: "unclear"))
    assert_select ".stripe-row .field select[required]"
  end

  test "nur geprüfte Zeilen mit bestätigtem Datum und signierter Vorschau im eigenen Bereich buchen" do
    token = review(charge, charge(balance_transaction_id: "txn_fee", reporting_category: "fee", gross: "-0.10", net: "-0.10", fee: "0", created: "2026-01-01"))
    assert_select "input[name='choices[txn_sale][paid_on]'][value='2025-12-31']"
    other = open_session
    assert_no_difference "BookkeepingEntry.count" do
      preview(token, txn_sale: { purpose: "support", paid_on: "" }, txn_fee: { purpose: "skip" })
      assert_response :unprocessable_entity
      @confirmed = preview(token, txn_sale: { purpose: "support", paid_on: "2025-12-31" }, txn_fee: { purpose: "fee", paid_on: "2026-01-01" })
      assert_response :success
      assert_select "main", /8,60 €/
      post stripe_imports_path, params: { token: @confirmed }
      assert_response :unprocessable_entity
      other.post stripe_imports_path, params: { token: @confirmed, confirmed: "1" }
      other.assert_response :redirect
      post stripe_imports_path, params: { token: token, confirmed: "1" }
      assert_response :redirect
    end
    assert_difference [ "BookkeepingEntry.count", "BookingEvent.count" ], 3 do
      post stripe_imports_path, params: { token: @confirmed, confirmed: "1" }
    end
    workspace = BookkeepingEntry.order(:id).last.workspace
    assert_equal BigDecimal("8.60"), BookkeepingReport.new(workspace.bookkeeping_entries, 2025).surplus
    assert_equal BigDecimal("-0.10"), BookkeepingReport.new(workspace.bookkeeping_entries, 2026).surplus
    workspace.bookkeeping_entries.update_all(reference: "Nachtrag")
    assert_no_difference "BookkeepingEntry.count" do
      post stripe_imports_path, params: { token: @confirmed, confirmed: "1" }
      assert_response :unprocessable_entity
      assert_nil review(charge)
      assert_select "main", /Bereits erfasst/
    end
    get export_path
    Zip::File.open_buffer(response.body) { |zip| assert_includes zip.read("buchhaltung.csv"), "txn_sale" }
  end

  test "Auszahlungen, Fremdwährungen, falsche Beträge und Erstattungen werden nicht als Einnahme angeboten" do
    assert_nil review(charge(reporting_category: "payout"), charge(currency: "usd"), charge(gross: "1,234"), charge(net: "1"), charge(reporting_category: "refund"))
    assert_select "main", /Auszahlung/
    assert_select "main", /Nicht in Euro/
    assert_select "main", /ungültig/
    assert_select "main", /stimmen nicht/
    assert_select "main", /Erstattung/
  end

  test "widersprüchliche doppelte IDs und bereits manuell gebuchte Zahlungen nicht anbieten" do
    assert_nil review(charge, charge(gross: "10.00", net: "9.30"))
    assert_select "li", text: /Doppelte Transaktions-ID/, count: 2
    post bookkeeping_entries_path, params: { bookkeeping_entry: { paid_on: "2025-12-31", amount: "9,30",
      description: "Test", kind: "income", reference: "ch_example" } }
    assert_nil review(charge)
    assert_select "main", /Bereits erfasst/
  end

  test "ein inzwischen importierter Zeitraum verhindert die gesamte Übernahme" do
    post bookkeeping_entries_path, params: { bookkeeping_entry: { paid_on: "2025-01-05", amount: "1", description: "Test", kind: "deposit" } }
    workspace = BookkeepingEntry.order(:id).last.workspace
    token = review(charge)
    confirmed = preview(token, txn_sale: { purpose: "support", paid_on: "2025-12-31", fee_on: "2026-01-01" })
    workspace.bookkeeping_imports.create!(year: 2026, covered_through: "2026-01-31", source: "Test", amounts: { "income_small" => "100" })
    assert_no_difference [ "BookkeepingEntry.count", "BookingEvent.count" ] do
      post stripe_imports_path, params: { token: confirmed, confirmed: "1" }
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /bereits übernommenen/
    end
  end

  test "derselbe Bericht darf in unabhängigen Bereichen geprüft werden" do
    token = review(charge)
    confirmed = preview(token, txn_sale: { purpose: "support", paid_on: "2025-12-31" })
    post stripe_imports_path, params: { token: confirmed, confirmed: "1" }
    other = open_session
    other.post review_stripe_imports_path, params: { stripe_rows: [ charge ].to_json }
    other.assert_select "input[name=token]"
    other.post stripe_imports_path, params: { token: confirmed, confirmed: "1" }
    other.assert_redirected_to new_platform_payment_path(provider: "stripe")
    assert_equal 2, BookkeepingEntry.where(stripe_transaction_id: "txn_sale").count
  end

  test "Rechnung nur einmal und nur im eigenen Bereich, Gebühr am eigenen Tag" do
    post bookkeeping_entries_path, params: { bookkeeping_entry: { paid_on: "2025-01-05", amount: "1", description: "Test", kind: "deposit" } }
    workspace = BookkeepingEntry.order(:id).last.workspace
    invoice = workspace.invoices.new(invoices(:one).attributes.except("id", "workspace_id", "invoice_number", "created_at", "updated_at", "customer_id"))
    invoice.invoice_lines.build(description: "IT-Hilfe", quantity: 1, unit_price: "9,30", unit_code: "C62")
    invoice.save!
    token = review(charge)
    assert_select ".stripe-row .field", /Der Betrag passt zu Rechnung/
    assert_select "option[value=?]", "invoice:#{invoice.id}"
    assert_select "option[selected][value=?]", "invoice:#{invoice.id}", count: 0
    preview(token, txn_sale: { paid_on: "2025-12-31" })
    assert_response :unprocessable_entity
    preview(token, txn_sale: { purpose: "invoice:#{invoices(:one).id}", paid_on: "2025-12-31" })
    assert_response :unprocessable_entity
    confirmed = preview(token, txn_sale: { purpose: "invoice:#{invoice.id}", paid_on: "2025-12-31", fee_on: "2026-01-01" })
    assert_response :success
    post stripe_imports_path, params: { token: confirmed, confirmed: "1" }
    assert_equal BigDecimal("9.30"), invoice.reload.payment_entry.amount
    assert_equal Date.new(2026, 1, 1), workspace.bookkeeping_entries.find_by!(kind: "expense").paid_on
  end
end
