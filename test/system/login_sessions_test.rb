require "application_system_test_case"

class LoginSessionsSystemTest < ApplicationSystemTestCase
  test "andere Geräte auf dem Smartphone abmelden" do
    reduce_motion
    account = Workspace.create!(email: "mobil@example.test", password: "passwort-12345")
    LoginSession.issue!(account, "Firefox/123")
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: 390, height: 844, deviceScaleFactor: 1, mobile: true)
    visit new_session_path
    fill_in "E-Mail-Adresse", with: account.email
    fill_in "Passwort", with: "passwort-12345"
    click_button "Anmelden"
    click_link "Angemeldete Geräte verwalten", exact_text: "Angemeldete Geräte verwalten"
    assert_text "Dieses Gerät"
    assert_text "Firefox"
    assert_no_horizontal_overflow
    click_centered_button "Andere Geräte abmelden"
    assert_text "Alle anderen Geräte wurden abgemeldet"
    assert_no_text "Firefox"
    assert_equal 1, account.login_sessions.count
    click_link "Was ist neu?"
    assert_selector "main h1", text: "Was ist neu?"
    assert_no_horizontal_overflow
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end
end
