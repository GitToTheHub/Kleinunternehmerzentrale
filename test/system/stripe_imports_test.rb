require "application_system_test_case"

class StripeImportsSystemTest < ApplicationSystemTestCase
  test "Stripe verbinden, Zahlung prüfen, erneut abrufen und Zugang trennen" do
    original = StripeBalanceTransactions.method(:call)
    calls = []
    StripeBalanceTransactions.define_singleton_method(:call) do |key:, from:, to:|
      calls << [ key, from, to ]
      [ { "number" => 1, "id" => "txn_direct", "created" => Date.current.iso8601,
        "kind" => "payment", "amount" => "20", "fee" => "0.5" } ]
    end
    account = Workspace.create!(email: "stripe-ui@example.invalid", password: "EinTestpasswort!", email_confirmed_at: Time.current)
    visit new_session_path
    fill_in "E-Mail-Adresse", with: account.email
    fill_in "Passwort", with: "EinTestpasswort!"
    click_button "Anmelden"
    assert_current_path invoices_path
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 375, height: 900, deviceScaleFactor: 1, mobile: true)
    visit new_platform_payment_path(provider: "stripe")
    assert_no_horizontal_overflow
    assert_no_selector "input[type=password], input[type=file]", visible: :all
    click_link "Stripe verbinden"
    assert_selector "input[type=password][name=stripe_key]"
    assert_no_checked_field "Schlüssel verschlüsselt speichern"
    fill_in "Schlüssel von Stripe einfügen", with: "rk_live_nurEinTest123"
    check "Schlüssel verschlüsselt speichern"
    click_button "Zahlungen abrufen"
    assert_text "Stripe-Verbindung gespeichert"
    page.refresh
    assert_text "Stripe: Zahlungen zuordnen"
    assert_equal 2, calls.size
    assert_equal calls.first, calls.second
    assert_equal [ "rk_live_nurEinTest123", Date.current - 29, Date.current ], calls.first
    assert_empty account.bookkeeping_entries.reload
    assert_select "Zuordnung", selected: "Keine Rechnung verknüpfen"
    assert_no_select "Wofür hast du das Geld erhalten?"
    click_button "Buchungen prüfen"
    assert_text "Nach Abzügen: 19,50 €"
    check "Ich habe Beträge"
    click_button "Buchungen übernehmen"
    assert_text "2 Buchungen übernommen"
    visit new_platform_payment_path(provider: "stripe")
    click_link "Zahlungen abrufen"
    assert_no_field "Schlüssel von Stripe einfügen"
    click_button "Zahlungen abrufen"
    assert_selector "main li", text: "Bereits erfasst – gleiche Stripe-ID oder Belegnummer."
    assert_equal 3, calls.size
    assert_equal calls.first, calls.last
    click_link "Zurück zu Stripe-Zahlungen"
    click_link "Zahlungen abrufen"
    accept_decision { click_button "Verbindung trennen" }
    assert_field "Schlüssel von Stripe einfügen", with: ""
    assert_nil account.reload.stripe_key_ciphertext
    assert_equal 2, account.bookkeeping_entries.count
  ensure
    StripeBalanceTransactions.define_singleton_method(:call, original)
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "Stripe-Bericht auf dem Handy lokal lesen und erst nach Abgleich buchen" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 375, height: 900, deviceScaleFactor: 1, mobile: true)
    visit bookkeeping_entries_path
    click_link "Geld erhalten"
    assert_text "Zufluss"
    click_link "Zahlungsdienst"
    assert_no_selector ".stripe-methods"
    click_link "Stripe"
    assert_current_path new_platform_payment_path
    assert_selector ".payment-routes a[aria-expanded=true]", text: "Zahlungsdienst"
    assert_selector "#payment-providers a[aria-expanded=true]", text: "Stripe"
    assert_link "PayPal"
    assert_text "Wie möchtest du deine Zahlungen erfassen?"
    assert_no_horizontal_overflow
    assert_selector ".stripe-methods a", count: 3
    assert_no_text "Du möchtest nichts verbinden?"
    click_link "Bericht einlesen"
    assert_no_selector "input[name=stripe_key]", visible: :all
    assert_current_path new_platform_payment_path
    click_link "Zahlung selbst eintragen"
    assert_selector "#stripe-year"
    click_link "Bericht einlesen"
    assert_no_difference "BookkeepingEntry.count" do
      attach_file "CSV-Datei auswählen", Rails.root.join("test/fixtures/files/stripe-example.csv")
      assert_text "Lokal gelesen: 4 Vorgänge"
      assert_no_selector "input[type=file][name]", visible: :all
      assert_not_includes find("input[name=stripe_rows]", visible: :all).value, "tester@"
      click_button "Zahlungen zuordnen"
      assert_text "Vorschlag: EÜR 2025"
      assert_text "Stripe nimmt Zahlungen in deinem Auftrag entgegen."
      page.save_screenshot(Rails.root.join("tmp/screenshots/stripe-review.png"))
      assert_text "Auszahlung – keine neue Einnahme"
      assert_no_horizontal_overflow
      assert_text "Als Betriebsausgabe erkannt"
      assert_no_select "Wie möchtest du die Gebühr behandeln?", visible: :all
      check "Diese Gebühr überspringen"
      assert_no_field "Tag des Gebührenabzugs"
      uncheck "Diese Gebühr überspringen"
      assert_field "Tag des Gebührenabzugs", with: "2026-01-01"
      assert_select "Zuordnung", selected: "Warenverkauf"
      select "Überspringen", from: "Zuordnung"
      assert_no_field "Zahlungseingang"
      assert_no_text "Als Betriebseinnahme erkannt."
      select "Freiwillige Unterstützung", from: "Zuordnung"
      assert_field "Zahlungseingang", with: "2025-12-31"
      fill_in "Zahlungseingang", with: Date.new(2026, 1, 1)
      assert_text "Deine Auswahl: EÜR 2026"
      fill_in "Zahlungseingang", with: Date.new(2025, 12, 31)
      assert_text "Vorschlag: EÜR 2025"
      click_button "Buchungen prüfen"
      assert_text "Buchungen für 2025"
      assert_text "Buchungen für 2026"
      assert_text "Nach Abzügen über alle Jahre: 8,50 €"
      assert_text "Radar"
      assert_no_horizontal_overflow
      click_button "Zuordnung ändern"
      assert_select "Zuordnung", selected: "Freiwillige Unterstützung"
      click_button "Buchungen prüfen"
      check "Ich habe Beträge"
    end
    click_button "Buchungen übernehmen"
    assert_text "3 Buchungen übernommen"
    assert_selector ".bookkeeping-result", text: "-0,10 €"
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end
end
