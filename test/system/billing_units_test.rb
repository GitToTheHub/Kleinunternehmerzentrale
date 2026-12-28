require "application_system_test_case"

class BillingUnitsTest < ApplicationSystemTestCase
  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.current_window.resize_to(1400, 1100)
  end

  test "eigene Einheiten stehen mobil in allen Dokumenten und neuen Positionen bereit" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    visit new_invoice_path
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      popup = find_field("Einheit suchen").find(:xpath, "ancestor::div[@id='billing-units']")
      bounds = "const r = this.getBoundingClientRect(); return [r.top, r.height, this.scrollHeight, this.querySelector('#new-unit-name').getBoundingClientRect().top]"
      initial = popup.evaluate_script("(() => { #{bounds} })()")
      fill_in "Einheit suchen", with: "Qua"
      assert_button "Quadratmeter (m²)"
      assert_equal initial, popup.evaluate_script("(() => { #{bounds} })()")
      assert find("#unit-menu").evaluate_script(<<~JS)
        this.getBoundingClientRect().top >= document.getElementById("new-unit-name").getBoundingClientRect().bottom &&
        this.getBoundingClientRect().bottom > document.getElementById("billing-units").getBoundingClientRect().bottom &&
        this.getBoundingClientRect().bottom <= window.innerHeight
      JS
      assert_no_text "MTK"
      page.save_screenshot Rails.root.join("tmp/screenshots/unit-search.png")
      fill_in "Einheit suchen", with: "Lizenz"
      assert_button "Als eigene Einheit hinzufügen"
      assert_field "Mehrzahl"
      assert_equal initial, popup.evaluate_script("(() => { #{bounds} })()")
      find_field("Einheit suchen").send_keys(:escape)
      assert_no_selector ".unit-suggestions"
      fill_in "Einheit suchen", with: "m2"
      assert_button "Quadratmeter (m²)"
      find_field("Einheit suchen").send_keys(:arrow_down)
      page.driver.browser.action.send_keys(:enter).perform
      assert_button "m² entfernen"
      fill_in "Einheit suchen", with: "Lizenz"
      fill_in "Mehrzahl", with: "Lizenzen"
      find_field("Mehrzahl").send_keys(:enter)
      assert_button "Lizenz entfernen"
      close_units
    end
    assert_no_selector "#billing-units"
    select "Lizenz", from: "Einheit"
    assert_field "Preis pro Lizenz"
    click_button "Position hinzufügen"
    within all(".invoice-line").last do
      assert_select "Einheit", selected: "Lizenz"
    end
    assert_no_horizontal_overflow
    [ new_sales_document_path, new_sales_document_path(kind: "order") ].each do |path|
      visit path
      assert_select "Einheit", with_options: [ "Lizenz", "m²" ]
    end
  end

  test "Suche trennt Teiltreffer, mehrdeutige Kürzel und eindeutige Einheiten" do
    visit new_invoice_path
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      fill_in "Einheit suchen", with: "Qua"
      assert_button "Quadratmeter (m²)"
      find_field("Einheit suchen").send_keys(:enter)
      assert_text "Wähle einen Vorschlag"
      fill_in "Einheit suchen", with: "Stk"
      assert_button "Stück (bereits hinzugefügt)", disabled: true
      assert_button "stick, cigarette"
      fill_in "Einheit suchen", with: "Woche"
      assert_button "Woche"
      assert_no_text "ZZ"
      find_field("Einheit suchen").send_keys(:enter)
      assert_button "Woche entfernen"
      close_units
    end
    assert_no_selector "#billing-units"
    select "Woche", from: "Einheit"
    assert_field "Wochen"
    assert_field "Preis pro Woche"
    assert_equal "WEE", find_field("Einheit").value
    assert_empty Workspace.order(:id).last.custom_units
  end

  test "entfernte eigene Einheit lässt sich nach dem Speichern wieder hinzufügen" do
    visit new_invoice_path
    open_units = -> { first("button[aria-label='Positionseinheiten ändern']").click }
    open_units.call
    fill_in "Einheit suchen", with: "Lizenz"
    fill_in "Mehrzahl", with: "Lizenzen"
    click_button "Als eigene Einheit hinzufügen"
    assert_button "Lizenz entfernen"
    close_units
    assert_no_selector "#billing-units"
    select "Lizenz", from: "Einheit"
    code = find_field("Einheit").value
    open_units.call
    click_button "Lizenz entfernen"
    assert_no_button "Lizenz entfernen"
    close_units
    assert_no_selector "#billing-units"
    assert_no_selector "select option", text: "Lizenz", visible: :all
    page.refresh
    open_units.call
    assert_no_button "Lizenz entfernen"
    fill_in "Einheit suchen", with: "Lizenzen"
    click_button "Lizenz", exact: true
    assert_button "Lizenz entfernen"
    close_units
    assert_no_selector "#billing-units"
    select "Lizenz", from: "Einheit"
    assert_equal code, find_field("Einheit").value
  end

  test "failed saving keeps the popover open and shows an error" do
    visit new_invoice_path
    assert_equal InvoicesHelper::FIELD_ICON_PATHS.fetch(:settings), first(".unit-settings svg path")[:d]
    page.execute_script <<~JS
      const originalFetch = window.fetch;
      window.fetch = (url, options) => String(url) === #{workflow_path.to_json}
        ? Promise.resolve(new Response(JSON.stringify({ error: "Fehler" }), { status: 503 }))
        : originalFetch(url, options);
    JS
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      click_button "Jahr entfernen"
      assert_text "Die Einheit konnte nicht gespeichert werden. Bitte versuche es erneut."
      assert_button "Jahr entfernen", disabled: false
    end
    find_button("Jahr entfernen").send_keys(:escape)
    assert_no_selector "#billing-units", visible: true
  end

  test "an old hourly draft only offers the currently enabled units" do
    visit new_invoice_path
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      click_button "Stück entfernen"
      click_button "Stunde entfernen"
      click_button "Tag entfernen"
      assert_no_button "Tag entfernen", disabled: :all
      close_units
    end
    draft = Workspace.order(:id).last.invoice_drafts.create!(data: {
      "invoice_lines_attributes" => { "0" => { "description" => "Alter Entwurf", "quantity" => "3", "unit_price" => "85", "unit_code" => "HUR", "tax_rate" => "0" } }
    })
    visit edit_draft_invoices_path(draft_id: draft.id)
    within "[data-invoice-lines-target='row']" do
      assert_select "Einheit", selected: "Monat", options: [ "Monat", "Jahr", "Pauschal" ]
      assert_field "Monate", with: "3,0"
      assert_field "Preis pro Monat", with: "85,00"
    end
    click_button "Position hinzufügen"
    within all("[data-invoice-lines-target='row']").last do
      assert_select "Einheit", selected: "Monat", options: [ "Monat", "Jahr", "Pauschal" ]
    end
  end

  test "units update immediately in the draft on mobile and persist" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    visit new_invoice_path
    within "[data-invoice-lines-target='row']" do
      fill_in "Titel", with: "Meine Leistung"
      fill_in "Stunden", with: "3"
      fill_in "Preis pro Stunde", with: "85"
    end
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      InvoiceLine::UNIT_CODES.each_value { |label| assert_button "#{label} entfernen" }
      click_button "Stunde entfernen"
      click_button "Tag entfernen"
      click_button "Monat entfernen"
      click_button "Jahr entfernen"
      click_button "Pauschal entfernen"
      assert_no_button "Pauschal entfernen", disabled: :all
      close_units
    end
    assert_no_selector "#billing-units", visible: true
    within "[data-invoice-lines-target='row']" do
      assert_field "Titel", with: "Meine Leistung"
      assert_field "Menge", with: "3"
      assert_field "Preis pro Stück", with: "85,00"
      assert_select "Einheit", selected: "Stück", options: [ "Stück" ]
    end
    click_button "Position hinzufügen"
    within all("[data-invoice-lines-target='row']").last do
      assert_select "Einheit", selected: "Stück", options: [ "Stück" ]
    end
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      click_button "Stück entfernen"
      assert_text "Füge zuerst eine andere Einheit hinzu."
      assert_button "Stück entfernen"
      fill_in "Einheit suchen", with: "Tag"
      click_button "Tag", exact: true
      assert_button "Tag entfernen"
      click_button "Stück entfernen"
      assert_no_button "Stück entfernen", disabled: :all
      close_units
    end
    all("[data-invoice-lines-target='row']").each do |row|
      within row do
        assert_select "Einheit", selected: "Tag", options: [ "Tag" ]
        assert_field "Preis pro Tag"
      end
    end
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      assert_button "Tag entfernen"
      assert_no_button "Einheiten speichern"
      page.save_screenshot(Rails.root.join("tmp/screenshots/billing-units.png"))
      find("button[aria-label='Schließen']").click
    end
    assert_no_selector "#billing-units", visible: true
    page.refresh
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      assert_button "Tag entfernen"
      assert_no_button "Stück entfernen"
      assert_no_button "Stunde entfernen"
    end
  end

  test "disabling piece hour and day switches hours to month and supports flat rate" do
    visit new_invoice_path
    within "[data-invoice-lines-target='row']" do
      fill_in "Stunden", with: "3"
      fill_in "Preis pro Stunde", with: "85"
    end
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      click_button "Stück entfernen"
      click_button "Stunde entfernen"
      click_button "Tag entfernen"
      assert_no_button "Tag entfernen", disabled: :all
      close_units
    end
    within "[data-invoice-lines-target='row']" do
      assert_select "Einheit", selected: "Monat", options: [ "Monat", "Jahr", "Pauschal" ]
      assert_field "Monate", with: "3"
      assert_field "Preis pro Monat", with: "85,00"
    end
    first("button[aria-label='Positionseinheiten ändern']").click
    within "#billing-units" do
      click_button "Monat entfernen"
      click_button "Jahr entfernen"
      assert_no_button "Jahr entfernen", disabled: :all
      close_units
    end
    within "[data-invoice-lines-target='row']" do
      assert_select "Einheit", selected: "Pauschal", options: [ "Pauschal" ]
      assert_no_field "Monate"
      assert_field "Pauschalpreis", with: "85,00"
    end
    assert_selector "[data-invoice-lines-target='total']", text: "85,00"
  end

  private
    def close_units
      page.document.find("#billing-units button[aria-label='Schließen']").click
    end
end
