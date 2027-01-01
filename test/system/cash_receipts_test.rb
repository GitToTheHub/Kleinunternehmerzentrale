require "application_system_test_case"

class CashReceiptsSystemTest < ApplicationSystemTestCase
  test "mobil eine Barzahlung mit privatem Trinkgeld erfassen und wiederfinden" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 375, height: 900, deviceScaleFactor: 1, mobile: true)
    visit bookkeeping_entries_path
    click_link "Geld erhalten"
    click_link "Bargeld erhalten"
    assert_no_field "Trinkgeld in Euro"
    fill_in "Betrag ohne Trinkgeld in Euro", with: "50"
    fill_in "Wofür hast du das Geld bekommen?", with: "WLAN eingerichtet"
    choose "Bleibt in der Betriebskasse"
    check "Ich habe zusätzlich Trinkgeld bekommen"
    fill_in "Trinkgeld in Euro", with: "5,50"
    within_fieldset "Was machst du mit dem Trinkgeld?" do
      choose "Vollständig privat übernommen"
    end
    assert_text "Insgesamt bar erhalten: 55,50 €"
    assert_no_horizontal_overflow
    click_button "Bargeld speichern"
    assert_text "Bar erhalten: 55,50 €"
    assert_selector "#income tr", text: "Trinkgeld: WLAN eingerichtet"
    assert_selector "#withdrawal", text: "5,50 €"
    assert_selector ".bookkeeping-result", text: "55,50 €"
    find("summary", text: "Bareinnahmen nach Tag prüfen").click
    assert_selector ".bookkeeping-overview details[open] dd", text: "55,50 €"
    find(".list-filter summary").click
    select "Bargeld", from: "Zahlungsart"
    assert_text "2 von 2 Treffern"
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "nur Trinkgeld aus der Buchungsart heraus buchen" do
    visit new_bookkeeping_entry_path
    click_link "Bargeld erhalten"
    click_link "Nur Trinkgeld erfassen"
    assert_no_field "Betrag ohne Trinkgeld in Euro"
    fill_in "Trinkgeld in Euro", with: "4"
    choose "Teilweise privat übernommen"
    fill_in "Privat übernommener Betrag in Euro", with: "1,50"
    click_button "Bargeld speichern"
    assert_text "Bar erhalten: 4,00 €"
    assert_selector "#income", text: "Trinkgeld"
    assert_selector "#withdrawal", text: "1,50 €"
  end
end
