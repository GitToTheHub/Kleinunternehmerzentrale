require "application_system_test_case"

class FormHandlingTest < ApplicationSystemTestCase
  test "Bestätigungen sperren den Hintergrund, Escape erhält den Entwurf und gibt den Fokus zurück" do
    each_layout do |width, scheme|
      visit new_invoice_path
      fill_in "invoice_seller_name", with: "Testfirma"
      find_button("Verwerfen").send_keys(:enter)
      assert_selector "html.modal-open dialog.confirm-dialog[open] [data-dialog-safe-action]:focus"
      assert find("dialog[open]").evaluate_script("this.scrollWidth <= this.clientWidth")
      page.save_screenshot Rails.root.join("tmp/screenshots/entscheidung-#{width}-#{scheme}.png")
      page.driver.browser.action.send_keys(:escape).perform
      assert_no_selector "html.modal-open"
      assert_selector "[data-invoice-draft-target=discardButton]:focus"
      assert_field "invoice_seller_name", with: "Testfirma"
      assert_selector "a[data-invoice-draft-target=leave] svg path[d='#{InvoicesHelper::ACTION_ICON_PATHS.fetch(:save)}']"
    end
  end

  test "Datum bestätigt mit Enter und Tab schließt den Kalender ohne Tagesbuttons zu durchlaufen" do
    visit new_invoice_path
    field = find_field("invoice_issued_on_display")
    field.set("1.11.2026")
    field.send_keys(:enter)
    assert_field "invoice_issued_on_display", with: "01.11.2026", focused: true
    assert_no_selector "#issued_on-calendar"
    field.click
    assert_selector "#issued_on-calendar"
    field.send_keys(:tab)
    assert_no_selector "#issued_on-calendar"
    assert_selector "#invoice_service_on_display:focus"
  end

  test "Feldfehler stehen am Feld und verschwinden nach der Korrektur" do
    visit new_invoice_path
    click_button "Festschreiben"
    assert_selector "#invoice_seller_name[aria-invalid=true]:focus"
    assert_selector ".field-invalid .field-error", text: "ausgefüllt"
    fill_in "invoice_seller_name", with: "Testbetrieb"
    assert_no_selector "#invoice_seller_name[aria-invalid=true]"
    assert_no_selector ".field-error"
  end

  test "ungespeicherte Eingaben bleiben beim abgebrochenen Seitenwechsel erhalten" do
    visit new_sales_document_path
    fill_in "invoice_seller_name", with: "Testbetrieb"
    dismiss_confirm("Ungespeicherte Änderungen verwerfen?") { click_link "Abbrechen" }
    assert_field "invoice_seller_name", with: "Testbetrieb"
    accept_confirm("Ungespeicherte Änderungen verwerfen?") { click_link "Abbrechen" }
    assert_current_path sales_documents_path
  end

  test "bei Serverfehlern bleiben Seite und andere Eingaben erhalten" do
    visit new_euer_adjustment_path(year: 2026, field_key: "income_small")
    page.execute_script("document.querySelector('main').dataset.testContext = 'kept'")
    fill_in "Zusätzlicher Betrag", with: "0"
    fill_in "Begründung", with: "Testkorrektur"
    click_button "Ergänzung speichern"
    assert_selector "main[data-test-context=kept] #euer_adjustment_amount[aria-invalid=true]:focus"
    assert_no_selector "[data-form-error-summary]"
    assert_selector ".field-error", count: 1
    assert_field "Begründung", with: "Testkorrektur"
    fill_in "Zusätzlicher Betrag", with: "10"
    click_centered_button "Ergänzung speichern"
    assert_text "Steuerliche Ergänzung gespeichert."
    click_button "Meldung schließen"
    assert_no_text "Steuerliche Ergänzung gespeichert."
    assert_selector "main h1:focus"
  end

  test "Kopfzeile und Dialoge berücksichtigen die sicheren Bildschirmränder" do
    [ [ 390, 844 ], [ 844, 390 ] ].each do |width, height|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: true)
      visit new_invoice_path
      simulate_insets
      assert_safe_bounds find(".site-header__inner"), vertical: false
      assert_equal "24px", evaluate_script('getComputedStyle(document.querySelector(".site-header")).paddingTop')
      first("button[aria-label='Positionseinheiten ändern']").click
      assert_safe_bounds find("#billing-units")
      find("#billing-units button[aria-label='Schließen']").click
      fill_in "invoice_seller_name", with: "Testfirma"
      click_button "Verwerfen"
      assert_safe_bounds find("dialog.confirm-dialog[open]")
      click_button "Abbrechen"
      assert_no_horizontal_overflow
    end
  end
end
