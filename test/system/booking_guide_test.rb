require "application_system_test_case"

class BookingGuideSystemTest < ApplicationSystemTestCase
  test "vom ersten Hosting-Beleg zur privat bezahlten Ausgabe und zur EÜR" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 375, height: 900, deviceScaleFactor: 1, mobile: true)
    visit bookkeeping_entries_path
    assert_link "Geld ausgegeben", href: new_bookkeeping_entry_path(kind: "expense")
    assert_equal 2, all(".ledger-actions svg path").map { |path| path[:d] }.uniq.size
    assert_no_horizontal_overflow
    page.save_screenshot(Rails.root.join("tmp/screenshots/ledger-first.png"))
    click_link "Serverkosten & Hosting"
    assert_text "IONOS, STRATO oder Hetzner"
    assert_no_horizontal_overflow
    click_link "Webhosting"
    assert_selector "#payment-entry .guided-assignment"
    assert_current_path guide_bookkeeping_entries_path(topic: "hosting")
    assert_selector "a[aria-expanded=true]", text: "Webhosting"
    assert_field "Beschreibung", with: "Webhosting"
    assert_selector ".guided-assignment", text: "Laufende EDV-Kosten"
    assert_no_button "Ausgabenbereich ändern"
    fill_in "Gezahlter Betrag in Euro", with: "30"
    select "Privatkonto / privat bezahlt", from: "Bezahlt von"
    select "PayPal", from: "Zahlungsdienst oder Plattform"
    assert_text "30,00 € hast du für den Betrieb selbst bezahlt"
    assert_no_horizontal_overflow
    page.save_screenshot(Rails.root.join("tmp/screenshots/ledger-expense.png"))
    click_button "Speichern"
    assert_text "Vorgang gespeichert."
    assert_selector "#expense", text: "PayPal"
    find("#expense").execute_script("this.scrollIntoView({behavior: 'instant'})")
    page.save_screenshot(Rails.root.join("tmp/screenshots/ledger-list.png"))
    assert find("#expense .bookkeeping-entries-table").evaluate_script("this.scrollWidth <= this.clientWidth")
    assert_selector "#deposit", text: "30,00 €"
    assert_selector ".bookkeeping-result", text: "-30,00 €"
    assert_no_horizontal_overflow
    click_link "EÜR für ELSTER vorbereiten"
    assert_text "Eigenes Geld für den Betrieb"
    assert_selector ".bookkeeping-result", text: "-30,00 €"
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "Tarif mit privater Nutzung und bisher privater Computer sind unterschiedliche Wege" do
    visit new_bookkeeping_entry_path
    click_link "Handyvertrag"
    click_link "Auch privat"
    assert_checked_field "Diese Ausgabe ist teilweise privat"
    assert_field "Beschreibung", with: "Handyvertrag"
    assert_field "Wie viel Prozent nutzt du betrieblich?", with: ""
    visit bookkeeping_entries_path
    click_link "Computer/Laptop"
    click_link "Vorher privat genutzt"
    assert_field "Bezeichnung des Anlageguts", with: "Computer"
    assert_select "Zugang", selected: "Bisher privat genutzt"
    assert_no_field "Datum der Kaufzahlung"
    assert_text "begünstigte Computer und Notebooks"
  end

  test "Privates Konto und PayPal bleiben bei der Wahl der Ausgabe erhalten" do
    visit bookkeeping_entries_path
    click_link "Privat bezahlt"
    click_link "Eine betriebliche Rechnung bezahlt"
    click_link "Serverkosten & Hosting"
    click_link "Internetanschluss oder Telefon"
    assert_select "Bezahlt von", selected: "Privatkonto / privat bezahlt"
    assert_field "Beschreibung", with: "Internetanschluss oder Telefon"
    visit bookkeeping_entries_path
    find(".guide-topics").click_link "Zahlungsdienste"
    click_link "Ausgabe mit PayPal als Zahlungsdienst erfassen"
    click_link "Software-Abo"
    click_link "Nur für den Betrieb"
    assert_select "Zahlungsdienst oder Plattform", selected: "PayPal"
    assert_no_checked_field "Diese Ausgabe ist teilweise privat"
    fill_in "Gezahlter Betrag in Euro", with: "10"
    click_button "Zuordnung ändern"
    assert_selector "#expense-area-cards"
    assert_field "Gezahlter Betrag in Euro", with: "10,00"
    assert_select "Zahlungsdienst oder Plattform", selected: "PayPal"
  end
end
