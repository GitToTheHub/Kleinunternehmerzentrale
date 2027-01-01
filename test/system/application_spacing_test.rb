require "application_system_test_case"

class ApplicationSpacingTest < ApplicationSystemTestCase
  test "Karten, Aktionen und Hinweise bleiben auch bei schmalem Bildschirm getrennt" do
    [ 1440, 390, 320 ].each do |width|
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: width, height: 900, deviceScaleFactor: 1, mobile: width < 600)
      visit root_path
      assert_no_horizontal_overflow
      assert_spacing ".guide-grid + p", width
      assert_spacing ".limit-card + p", width
      assert_spacing ".hero__content .button + .button", width

      visit beispielbetrieb_path
      find("summary").click
      assert_spacing "details[open] > summary + p", width

      {
        e_invoice_viewer_path => ".field + p",
        bookkeeping_entries_path => ".ledger-actions + .guide-topics",
        new_bookkeeping_import_path => ".form-grid + p",
        new_business_asset_path => "form > .form-grid + p",
        prepare_euer_bookkeeping_entries_path => ".bookkeeping-tax-preparation > section + p",
        edit_euer_statement_path(year: 2026) => "form + #betriebsangaben"
      }.each do |path, selector|
        visit path
        assert_no_horizontal_overflow
        assert_spacing selector, width
      end

      visit edit_euer_expense_policy_path(year: 2026)
      assert_spacing "form > .field + p", width
      assert_spacing ".form-stack + p", width
      select "Tagespauschale für Arbeit zuhause", from: "euer_expense_policy_home_office_method"
      assert_spacing ".form-stack > [data-euer-expense-policy-target=daysPanel]", width
      assert_spacing ".form-stack > .checkbox-label", width
      assert_no_horizontal_overflow
    end
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  private
    def assert_spacing(selector, width)
      all(selector, minimum: 1).each do |element|
        gap = element.evaluate_script(<<~JS)
          (() => {
            const previous = this.previousElementSibling.getBoundingClientRect()
            const current = this.getBoundingClientRect()
            return Math.max(current.top - previous.bottom, current.left - previous.right)
          })()
        JS
        assert_operator gap, :>=, 12, "#{current_path} bei #{width}px, #{selector}"
      end
    end
end
