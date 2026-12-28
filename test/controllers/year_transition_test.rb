require "test_helper"

class YearTransitionTest < ActionDispatch::IntegrationTest
  test "neues Jahr erlaubt Zahlungen und kennzeichnet vorläufige Werte" do
    travel_to Time.zone.local(2027, 1, 2) do
      post bookkeeping_entries_url, params: { bookkeeping_entry: { paid_on: "2027-01-02", kind: "income", description: "Testzahlung", amount: "123,45" } }
      assert_redirected_to bookkeeping_entries_path(year: 2027)
      follow_redirect!
      assert_select ".bookkeeping-overview", /123,45/
      unless EuerFields.supported?(2027) && EuerTaxRules.checked?(2027)
        assert_select ".bookkeeping-overview strong", text: "Vorläufige Übersicht.", count: 1
      end
      unless EuerTaxRules.checked?(2027)
        assert_select "main", /noch nicht jahresbezogen geprüft/
      end
      get prepare_euer_bookkeeping_entries_url(year: 2027)
      assert_response :success
      unless EuerFields.supported?(2027)
        assert_select "main", /keine amtlich geprüften Formulardaten/
        assert_select "a[href*='/euer/edit']", count: 0
        get bookkeeping_entries_url(year: 2027, format: :csv)
        assert_includes response.body, "keine amtlich geprüfte Feldzuordnung"
      end
      unless Steuerwerte::STAND.include?("2027")
        get vorteile_url
        assert_select "main [role=status]", /Prüfe vor der Verwendung, was für 2027 gilt/
      end
      get bookkeeping_entries_url(year: 2026)
      assert_select ".bookkeeping-overview", text: /123,45/, count: 0
    end
  end
end
