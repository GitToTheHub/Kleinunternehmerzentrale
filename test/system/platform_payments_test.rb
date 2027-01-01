require "application_system_test_case"

class PlatformPaymentsSystemTest < ApplicationSystemTestCase
  test "Zahlungsdienst scrollt auch bei bereits sichtbarer Überschrift zu allen Anbietern" do
    page.current_window.resize_to(1280, 850)
    visit new_platform_payment_path
    click_link "Zahlungsdienst"
    assert_selector "#payment-providers" do |panel|
      panel.evaluate_script("this.getBoundingClientRect().top >= 0 && this.getBoundingClientRect().bottom <= innerHeight")
    end
    assert_operator page.evaluate_script("window.scrollY"), :>, 0
  end

  test "eBay zeigt Versand statt Zusatzgebühr und abgewählte Beträge zählen nicht" do
    visit new_platform_payment_path(provider: "ebay")
    assert_no_text "Separat berechnete Gebühr"
    fill_in "Bestellnummer", with: "TEST-EBAY"
    fill_in "Datum des Zahlungseingangs", with: "15.03.2026"
    fill_in "Einnahme vor Abzügen in Euro", with: "45"
    check "Transaktionsgebühr"
    assert_field "Einnahme vor Abzügen in Euro", with: "45,00"
    fill_in "Transaktionsgebühr in Euro", with: "3"
    uncheck "Transaktionsgebühr"
    check "Versandetikett"
    fill_in "Datum: Versandetikett", with: "16.03.2026"
    fill_in "Versandetikett in Euro", with: "5"
    click_button "Buchungen prüfen"
    assert_text "Nach Abzügen: 40,00 €"
    assert_no_text "Transaktionsgebühr"
  end

  test "Stripe mobil mit zwei Gebühren prüfen, ändern und gemeinsam buchen" do
    page.current_window.resize_to(390, 844)
    visit bookkeeping_entries_path
    click_link "Geld erhalten"
    assert_link "Überweisung"
    assert_link "Bargeld erhalten"
    assert_selector ".payment-logos .platform-icon", count: 4
    assert_selector ".payment-methods a", count: 3
    assert_no_horizontal_overflow
    assert_no_selector "#payment-providers", visible: true
    click_link "Zahlungsdienst"
    assert_current_path new_platform_payment_path
    assert_selector ".payment-routes a[aria-expanded=true]", text: "Zahlungsdienst"
    assert_link "Überweisung"
    assert_link "Bargeld erhalten"
    assert_selector "#payment-providers a", count: 4
    assert_selector "#payment-providers h2" do |heading|
      heading.evaluate_script("this.getBoundingClientRect().top >= 0 && this.getBoundingClientRect().top < 40")
    end
    assert_no_horizontal_overflow
    find(".payment-routes a[aria-expanded=true]").send_keys(:tab)
    assert_selector "#payment-providers a:focus"
    assert_link "GitHub Sponsors"
    assert_link "eBay"
    click_link "Stripe"
    click_link "Zahlung selbst eintragen"
    assert_selector "#payment-entry #stripe-year"
    assert_current_path new_platform_payment_path
    assert_selector ".stripe-methods a[aria-expanded=true]", text: "Zahlung selbst eintragen"
    assert_no_field "Datum des Zahlungseingangs"
    select "Nur autorisiert oder noch in Bearbeitung", from: "Was zeigt Stripe an?"
    assert_text "Eine Reservierung ist noch keine abgeschlossene Zahlung"
    assert_no_button "Buchungen prüfen"
    select "Zahlung erfolgreich", from: "Was zeigt Stripe an?"
    fill_in "Datum des Zahlungseingangs", with: Date.tomorrow.strftime("%d.%m.%Y")
    assert_text "Das Datum liegt in der Zukunft"
    assert_no_field "Transaktionsgebühr in Euro"
    fill_in "Zahlungs-ID oder eindeutige Belegnummer", with: "TEST-123"
    fill_in "Datum des Zahlungseingangs", with: "31.12.2025"
    assert_text "Einnahme für die EÜR 2025"
    select "Ich bin unsicher oder das Geld ist gesperrt", from: "Was zeigt Stripe an?"
    assert_no_button "Buchungen prüfen"
    select "Ich habe den tatsächlichen Eingang bei Stripe geprüft", from: "Was zeigt Stripe an?"
    fill_in "Datum des Zahlungseingangs", with: "01.01.2026"
    assert_text "Einnahme für die EÜR 2026"
    fill_in "Datum des Zahlungseingangs", with: "31.12.2025"
    fill_in "Einnahme vor Abzügen in Euro", with: "9,30"
    check "Transaktionsgebühr"
    fill_in "Transaktionsgebühr in Euro", with: "0,70"
    check "Separat berechnete Gebühr"
    fill_in "Separat berechnete Gebühr in Euro", with: "0,10"
    fill_in "Datum: Separat berechnete Gebühr", with: "01.01.2026"
    find_field("Datum: Separat berechnete Gebühr").send_keys(:escape)
    assert_no_horizontal_overflow
    click_button "Buchungen prüfen"
    assert_text "Buchungen für 2025"
    assert_text "Buchungen für 2026"
    assert_text "Nach Abzügen: 8,50 €"
    assert_no_horizontal_overflow
    click_button "Angaben ändern"
    assert_select "Was zeigt Stripe an?", selected: "Ich habe den tatsächlichen Eingang bei Stripe geprüft"
    assert_field "Datum des Zahlungseingangs", with: "31.12.2025"
    assert_field "Separat berechnete Gebühr in Euro", with: "0,10"
    click_button "Buchungen prüfen"
    click_button "Buchungen speichern"
    assert_text "Stripe: Zahlung gespeichert"
    assert_selector ".bookkeeping-result", text: "8,60 €"
    select "2026", from: "Kalenderjahr"
    assert_selector ".bookkeeping-result", text: "-0,10 €"
  ensure
    page.current_window.resize_to(1400, 1100)
  end

  test "Überweisung auf das Privatkonto ohne erneute Frage nach dem Zahlungsweg buchen" do
    visit new_platform_payment_path
    click_link "Überweisung"
    select "Privatkonto", from: "Auf welchem Konto ist das Geld eingegangen?"
    assert_text "Die App berücksichtigt die Zahlung zusätzlich als Privatentnahme"
    fill_in "Erhaltener Betrag in Euro", with: "42"
    fill_in "Beschreibung", with: "Testüberweisung"
    click_link "Überweisung"
    assert_field "Beschreibung", with: "Testüberweisung"
    click_button "Speichern"
    assert_text "Vorgang gespeichert."
    assert_selector "#income", text: "Testüberweisung"
    assert_selector "#withdrawal", text: "42,00 €"
  end

  test "Zahlungsweg wechseln ohne die Seite zu verlassen oder Eingaben unbemerkt zu verlieren" do
    visit new_platform_payment_path
    click_link "Überweisung"
    assert_select "Auf welchem Konto ist das Geld eingegangen?", options: %w[Geschäftskonto Privatkonto]
    assert_no_select "Zahlungsdienst oder Plattform"
    click_link "Zahlungsdienst"
    assert_no_selector "#payment-form"
    click_link "Stripe"
    click_link "eBay"
    assert_no_selector "#stripe-methods"
    fill_in "Bestellnummer", with: "TEST-123"
    dismiss_confirm { click_link "PayPal" }
    assert_field "Bestellnummer", with: "TEST-123"
    accept_confirm { click_link "PayPal" }
    assert_text "PayPal: Zahlung erfassen"
    click_link "Bargeld erhalten"
    assert_no_selector "#payment-providers"
    assert_field "Betrag ohne Trinkgeld in Euro"
    click_link "Nur Trinkgeld erfassen"
    assert_field "Trinkgeld in Euro"
    assert_current_path new_platform_payment_path
  end
end
