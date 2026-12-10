require "application_system_test_case"

class InvoiceAssistantTest < ApplicationSystemTestCase
  test "assistant is accessible from the invoice list on a narrow screen" do
    previous_model = ENV["INVOICE_ASSISTANT_MODEL"]
    ENV["INVOICE_ASSISTANT_MODEL"] = "test-model"
    workspace = Workspace.create!(email: "assistant@example.test", password: "sicheres-testpasswort")
    workspace.customers.create!(name: "Musterfirma", city: "Bremen")
    page.current_window.resize_to(390, 844)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)

    visit new_session_path
    fill_in "E-Mail-Adresse", with: workspace.email
    fill_in "Passwort", with: "sicheres-testpasswort"
    click_button "Anmelden"
    click_link "KI-Rechnungsassistent"

    assert_current_path invoice_assistant_path
    select "Musterfirma · Bremen", from: "Gespeicherter Kunde (optional)"
    fill_in "Was soll auf die Rechnung?", with: "Heute IT-Support, pauschal 100 Euro"
    assert_button "Entwurf vorbereiten"
    assert page.evaluate_script("document.documentElement.scrollWidth <= innerWidth")
    click_link "Zurück zu den Rechnungen"
    assert_current_path invoices_path
  ensure
    ENV["INVOICE_ASSISTANT_MODEL"] = previous_model
  end
end
