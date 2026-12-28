require "application_system_test_case"

class SiteNavigationTest < ApplicationSystemTestCase
  test "Adressvorschläge gelten für beide Adressen und alle drei Dokumentarten" do
    viewport(390)
    page.visit new_sales_document_path
    assert_selector "dialog[open]", text: "Möchtest du Adressvorschläge nutzen?"
    assert_text "OpenStreetMap"
    assert_link "Datenschutz", href: datenschutz_path(anchor: "adressvorschlaege")
    assert_no_horizontal_overflow
    click_button "Vorschläge aktivieren"
    assert_selector "[data-address-autocomplete-enabled-value=true]", count: 2

    page.visit new_sales_document_path(kind: "order")
    assert_selector "[data-address-autocomplete-enabled-value=true]", count: 2
    assert_no_selector "dialog[open]"
    page.execute_script <<~JS
      const fetchOriginal = window.fetch
      window.fetch = (url, options) => String(url).startsWith("https://photon.")
        ? Promise.resolve(new Response(JSON.stringify({features: []})))
        : fetchOriginal(url, options)
    JS
    %w[seller buyer].each do |prefix|
      within "[data-address-autocomplete-prefix-value=#{prefix}]" do
        fill_in "invoice_#{prefix}_street", with: "Musterweg"
        assert_text "Keine passende Adresse gefunden"
      end
    end
    find(".invoice-seller-details > summary").click
    assert_no_selector ".invoice-seller-details[open]"
    assert_checked_field "Adressvorschläge von Photon"
    uncheck "Adressvorschläge von Photon"
    assert_no_selector "dialog[open]"
    assert_selector "[data-address-autocomplete-enabled-value=false]", count: 2, visible: :all
    assert_no_text "Keine passende Adresse gefunden"

    page.visit new_invoice_path
    assert_selector "[data-address-autocomplete-enabled-value=false]", count: 2
    assert_no_selector "dialog[open]"
    assert_selector '.invoice-form > .checkbox-field:has(input[aria-describedby="address-suggestions-help"]) + section[aria-labelledby="invoice-step-seller"]'
    assert_selector "#address-suggestions-help", text: /IP-Adresse.*PLZ und Ort.*Kundenadressen/
    assert_unchecked_field "Adressvorschläge von Photon"
    check "Adressvorschläge von Photon"
    assert_selector "[data-address-autocomplete-enabled-value=true]", count: 2
    assert_no_horizontal_overflow
  end

  test "Tastaturreihenfolge gilt appweit und berücksichtigt nachgeladene Elemente" do
    visit new_invoice_path
    assert_selector ".site-nav a[href='#{invoices_path}'][tabindex='0']", visible: :all
    assert_selector "#invoice_issued_on_display[tabindex='0']"
    assert_selector "#invoice_issued_on_calendar_button[tabindex='-1']"
    assert_selector ".invoice-seller-details > summary[tabindex='0']"

    page.execute_script <<~JS
      document.querySelector("main").insertAdjacentHTML("afterbegin",
        '<a id="late-link" href="#invoice-step-seller">Zum Absender</a>' +
        '<button type="button" id="late-button">Öffnen</button>' +
        '<label>Notiz <textarea id="late-text"></textarea></label>' +
        '<button type="button" id="skip-button" tabindex="-1">Intern</button>');
    JS
    assert_selector "#late-link[tabindex='0']"
    assert_selector "#late-button[tabindex='0']"
    assert_selector "#late-text[tabindex='0']"
    assert_selector "#skip-button[tabindex='-1']"
    find("#late-link").send_keys(:tab)
    assert_selector "#late-button:focus-visible"
    find("#late-button").send_keys(:tab)
    assert_selector "#late-text:focus-visible"
    find("#late-text").send_keys([ :shift, :tab ])
    assert_selector "#late-button:focus-visible"

    page.execute_script("document.getElementById('late-link').removeAttribute('href')")
    assert_selector "#late-link:not([tabindex])"
    page.execute_script("document.getElementById('late-link').setAttribute('href', '#invoice-step-seller')")
    assert_selector "#late-link[tabindex='0']"
  end

  test "Desktopnavigation bleibt ausgerichtet und Rechnungen stehen vor Angeboten" do
    workspace = Workspace.create!(email: "navigation@example.test", password: "Navigation12345!", email_confirmed_at: Time.current)
    visit new_session_path
    fill_in "E-Mail-Adresse", with: workspace.email
    fill_in "Passwort", with: "Navigation12345!"
    click_button "Anmelden"
    assert_current_path invoices_path
    [ 1440, 1400, 1399, 1280, 1156, 1024 ].each do |width|
      viewport(width)
      visit root_path
      assert_no_selector ".site-nav-toggle", visible: true
      links = all(".site-nav a").map(&:text)
      assert_operator links.index("Rechnungen"), :<, links.index("Angebote & Aufträge")
      centers = page.evaluate_script("Array.from(document.querySelectorAll('.site-nav > a, .site-nav__button')).map(node => { const rect = node.getBoundingClientRect(); return rect.top + rect.height / 2; })")
      assert_operator centers.max - centers.min, :<=, 1
      assert_no_overflow
    end
    page.save_screenshot(Rails.root.join("tmp/screenshots/navigation-desktop.png"))
  end

  test "Smartphonemenue laesst sich oeffnen schliessen und mit Tastatur bedienen" do
    [ 320, 390, 760 ].each do |width|
      viewport(width)
      visit root_path
      assert_no_selector ".site-nav", visible: true
      assert_selector ".site-nav-toggle[aria-label='Menü öffnen']"
      find(".site-nav-toggle").click
      assert_selector ".site-nav", visible: true
      assert_selector "button[aria-expanded=true][aria-controls=site-navigation]"
      assert_no_overflow
      find(".site-nav a", text: "Angebote & Aufträge").send_keys(:escape)
      assert_no_selector ".site-nav", visible: true
      assert_selector ".site-nav-toggle:focus"
      find(".site-nav-toggle[aria-label='Menü öffnen']").click
      find("main h1").click
      assert_no_selector ".site-nav", visible: true
      find(".site-nav-toggle[aria-label='Menü öffnen']").click
      click_link "Angebote & Aufträge"
      assert_current_path sales_documents_path
      assert_no_selector ".site-nav", visible: true
    end
    viewport(390)
    find(".site-nav-toggle[aria-label='Menü öffnen']").click
    page.save_screenshot(Rails.root.join("tmp/screenshots/navigation-mobile.png"))
  end

  private

  def viewport(width)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: width <= 760)
  end

  def assert_no_overflow
    assert page.evaluate_script("document.documentElement.scrollWidth <= innerWidth"),
      page.evaluate_script("JSON.stringify({ viewport: innerWidth, width: document.documentElement.scrollWidth })")
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end
end
