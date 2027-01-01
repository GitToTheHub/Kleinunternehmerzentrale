require "application_system_test_case"

class PersonalWorkflowTest < ApplicationSystemTestCase
  test "a freelancer enables mixed costs and records an expense" do
    visit new_bookkeeping_entry_path(kind: "expense")
    select_expense("expense_phone")
    fill_in "Gezahlter Betrag in Euro", with: "20"
    fill_in "Beschreibung", with: "congstar gemischt"
    check "Diese Ausgabe ist teilweise privat"
    fill_in "Wie viel Prozent nutzt du betrieblich?", with: "60"
    fill_in "Wie hast du den Anteil ermittelt?", with: "Telefonate ausgewertet, Januar bis März"
    select "Privatkonto / privat bezahlt", from: "Bezahlt von"
    click_button "Speichern"
    assert_text "Vorgang gespeichert."
    within "#expense" do
      assert_text "congstar gemischt"
      assert_text "12,00"
    end
    assert_selector "#deposit"
    assert_no_selector "#withdrawal"
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: "dark" } ])
    within ".bookkeeping-overview" do
      assert_selector ".bookkeeping-result dd", exact_text: "-12,00 €"
      find(".profit-breakdown summary").send_keys(:enter)
      assert_selector ".profit-breakdown dt", text: "Telefon und Internet", count: 1
      assert_selector ".profit-breakdown dd", exact_text: "-12,00 €", count: 1
      assert_no_text "20,00 €"
    end
    assert_no_horizontal_overflow
    page.execute_script("arguments[0].scrollIntoView({ behavior: 'instant' })", find(".bookkeeping-overview"))
    page.save_screenshot(Rails.root.join("tmp/screenshots/profit-breakdown-mobile.png"))
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [])
    visit new_invoice_path
    assert_select "Einheit", options: InvoiceLine::UNIT_CODES.values
    assert_select "Währung"
    assert_select "invoice_buyer_country"
    page.save_screenshot(Rails.root.join("tmp/screenshots/personal-workflow-invoice.png"))
    within "[data-invoice-lines-target='row']" do
      select "Pauschal", from: "Einheit"
      assert_no_field "Stunden"
      assert_field "Pauschalpreis"
    end
  end
end
