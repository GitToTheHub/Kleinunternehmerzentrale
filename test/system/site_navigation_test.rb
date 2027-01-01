require "application_system_test_case"

class SiteNavigationTest < ApplicationSystemTestCase
  test "Hinweise und Fehlerseiten bleiben hell und dunkel ohne seitlichen Überlauf" do
    [ 320, 1400 ].each do |width|
      viewport(width)
      %w[light dark].each do |scheme|
        page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: [ { name: "prefers-color-scheme", value: scheme } ])
        [ nutzung_path, neuigkeiten_path, "/404.html", "/422.html", "/500.html" ].each do |path|
          visit path
          assert_selector "main h1", count: 1
          assert_selector "a[href='#{kontakt_path}']", minimum: 1
          assert_no_horizontal_overflow
        end
      end
    end
  end

  test "Einstieg zeigt Simulation und Kontakt mobil und am Desktop" do
    reduce_motion
    [ [ 320, 568 ], [ 1400, 900 ] ].each do |width, height|
      page.driver.browser.execute_cdp("Emulation.setTouchEmulationEnabled", enabled: width <= 760)
      viewport(width, height)
      visit root_path
      assert_no_horizontal_overflow
      open_centered_link "Beispielbetrieb ausprobieren"
      assert_current_path beispielbetrieb_path
      assert_selector "#ergebnis", text: "810,00"
      assert_no_horizontal_overflow
      open_centered_link "Zahlung von 300,00 € simulieren"
      assert_selector "#ergebnis", text: "1.110,00"
      open_centered_link "Kontakt & Fehler melden"
      assert_selector "h1", text: "Kontakt und Fehlermeldungen"
      assert_no_horizontal_overflow
    end
  end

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

  test "Spendenangaben passen auch auf schmale Smartphones" do
    visit spenden_path
    [ 320, 390, 1280 ].each do |width|
      viewport(width)
      assert_selector ".donation-address", count: 2
      assert_no_horizontal_overflow
    end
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

  test "Desktopnavigation bleibt ausgerichtet und zeigt Rechnungen ohne separaten Menüpunkt für Angebote" do
    workspace = Workspace.create!(email: "navigation@example.test", password: "Navigation12345!", email_confirmed_at: Time.current)
    visit new_session_path
    fill_in "E-Mail-Adresse", with: workspace.email
    fill_in "Passwort", with: "Navigation12345!"
    click_button "Anmelden"
    assert_current_path invoices_path
    [ 1440, 1280, 1024, 761 ].each do |width|
      viewport(width)
      visit root_path
      assert_no_selector ".site-nav-toggle", visible: true
      links = all(".site-nav a").map(&:text)
      assert_equal %w[Rechnungen Buchhaltung Hilfe], links
      assert_selector ".site-nav__button", text: "Abmelden"
      centers = page.evaluate_script("Array.from(document.querySelectorAll('.site-header .brand, .site-nav > a, .site-nav__button')).map(node => { const rect = node.getBoundingClientRect(); return rect.top + rect.height / 2; })")
      assert_operator centers.max - centers.min, :<=, 1
      assert_no_horizontal_overflow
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
      assert_equal %w[Rechnungen Buchhaltung Hilfe Anmelden], all(".site-nav a").map(&:text)
      assert_no_horizontal_overflow
      assert_no_selector ".site-nav a[href='#{sales_documents_path}']"
      find(".site-nav a", text: "Rechnungen").send_keys(:escape)
      assert_no_selector ".site-nav", visible: true
      assert_selector ".site-nav-toggle:focus"
      find(".site-nav-toggle[aria-label='Menü öffnen']").click
      find("main h1").click
      assert_no_selector ".site-nav", visible: true
      find(".site-nav-toggle[aria-label='Menü öffnen']").click
      find(".site-nav a", text: "Rechnungen").click
      assert_current_path invoices_path
      assert_no_horizontal_overflow
      within("main") { click_link "Angebote & Aufträge" }
      assert_current_path sales_documents_path
      assert_selector ".site-nav a[aria-current][href='#{invoices_path}']", visible: :all
      assert_selector "footer nav[aria-label='Gründung'] a", count: 3
      assert_no_selector ".site-nav", visible: true
    end
    viewport(390)
    find(".site-nav-toggle[aria-label='Menü öffnen']").click
    page.save_screenshot(Rails.root.join("tmp/screenshots/navigation-mobile.png"))
  end

  private

  def open_centered_link(label)
    link = find_link(label)
    link.execute_script("this.scrollIntoView({block: 'center', behavior: 'instant'})")
    link.assert_matches_selector("a", obscured: false)
    return link.click if page.evaluate_script("innerWidth > 760")

    # Auch das tatsächliche Ziel des Fingertipps prüfen, bevor das Linkziel geladen wird.
    point = page.evaluate_async_script(<<~JS, link)
      const [target, done] = arguments
      document.fonts.ready.then(() => requestAnimationFrame(() => requestAnimationFrame(() => {
        const {left, top, width, height} = target.getBoundingClientRect()
        window.lastTapPath = null
        document.addEventListener("touchstart", event => {
          window.lastTapPath = event.target.closest("a")?.pathname || event.target.tagName
        }, {capture: true, once: true})
        const {offsetLeft, offsetTop, scale} = window.visualViewport
        done({x: (left + width / 2 - offsetLeft) * scale, y: (top + height / 2 - offsetTop) * scale,
              offsetLeft, offsetTop, scale, scrollY: window.scrollY, width: innerWidth})
      })))
    JS
    browser = page.driver.browser
    browser.execute_cdp("Input.dispatchTouchEvent", type: "touchStart", touchPoints: [ point.slice("x", "y") ])
    begin
      assert_equal link.evaluate_script("this.pathname"), page.evaluate_script("window.lastTapPath"), "Fingertipp auf #{label} bei #{point}"
    ensure
      browser.execute_cdp("Input.dispatchTouchEvent", type: "touchEnd", touchPoints: [])
    end
  end

  def viewport(width, height = 900)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: height, deviceScaleFactor: 1, mobile: width <= 760)
  end

  teardown do
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end
end
