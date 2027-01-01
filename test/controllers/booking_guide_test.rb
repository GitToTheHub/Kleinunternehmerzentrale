require "test_helper"

class BookingGuideTest < ActionDispatch::IntegrationTest
  test "Einstiege und Beschreibungen sind unabhängig vom Anbieter" do
    get bookkeeping_entries_path
    assert_select ".guide-topics" do
      assert_select "a", "Smartphone"
      assert_select "a", "Computer/Laptop"
      assert_select "a", "Serverkosten & Hosting"
      assert_select "a", text: /IONOS|STRATO|Hetzner|iPhone|Mac|PayPal/i, count: 0
    end
    get guide_bookkeeping_entries_path(topic: "ionos")
    assert_select "a", text: /Servermiete/
    { "hosting" => "Webhosting", "server" => "Servermiete", "domain" => "Laufende Domainkosten" }.each do |key, description|
      get new_bookkeeping_entry_path(kind: "expense", example: key)
      assert_select "#bookkeeping_entry_description", description
      assert_select "#bookkeeping_entry_category option[selected][value='expense_it']"
    end
  end

  test "Wegweiser erklärt konkrete Fälle ohne Buchungen oder Gastkonto anzulegen" do
    assert_no_difference [ "Workspace.count", "BookkeepingEntry.count", "BusinessAsset.count" ] do
      BookingGuide::TOPICS.each_key do |topic|
        get guide_bookkeeping_entries_path(topic: topic)
        assert_response :success
        assert_select "main h1", count: 1
      end
      get guide_bookkeeping_entries_path(topic: "advance")
      assert_select "main", /durchlaufender Posten/
      get guide_bookkeeping_entries_path(topic: "unbekannt")
      assert_response :not_found
      get new_bookkeeping_entry_path(kind: "expense", example: "expense_other")
      assert_select "#bookkeeping_entry_category option[selected][value='expense_other']", count: 0
      get new_bookkeeping_entry_path(kind: "expense", example: "internet")
      assert_select "#bookkeeping_entry_category option[selected][value='expense_phone']"
      get new_business_asset_path(device: "phone", origin: "purchase")
      assert_select "#business_asset_name[value=Smartphone]"
    end
  end

  test "Zahlungsdienst ist getrennt vom Geldkonto und bleibt in beiden Exporten nachvollziehbar" do
    values = { kind: "expense", category: "expense_it", paid_on: "2026-03-01", amount: "20", description: "Hosting",
      payment_account: "private", payment_service: "paypal" }
    post bookkeeping_entries_path, params: { bookkeeping_entry: values }
    entry = BookkeepingEntry.order(:id).last
    assert_equal "paypal", entry.payment_service
    report = BookkeepingReport.new(entry.workspace.bookkeeping_entries, 2026)
    assert_equal 20, report.deposits
    assert_equal 20, report.expenses
    assert_includes report.csv, "PayPal"
    get export_path
    Zip::File.open_buffer(response.body) do |zip|
      assert_includes zip.read("buchhaltung.csv"), "PayPal"
    end
    patch bookkeeping_entry_path(entry), params: { bookkeeping_entry: { payment_service: "stripe" } }
    assert_includes entry.workspace.booking_events.order(:id).last.fields, "payment_service"
    patch bookkeeping_entry_path(entry), params: { bookkeeping_entry: { payment_service: "unbekannt" } }
    assert_response :unprocessable_entity
    assert_equal "stripe", entry.reload.payment_service
    patch bookkeeping_entry_path(entry), params: { bookkeeping_entry: { kind: "deposit", category: "" } }
    assert_nil entry.reload.payment_service
  end

  test "PayPal verbucht den vollen Eingang und nur die gewählte Gebühr" do
    post preview_platform_payments_path(provider: "paypal"), params: { platform_payment: {
      reference: "PAY-TEST", amount: "25,00", paid_on: "2026-10-01", fee: "1", fee_amount: "1,20" } }
    assert_select "main", /Nach Abzügen: 23,80/
    assert_difference "BookkeepingEntry.count", 2 do
      post platform_payments_path, params: { token: css_select("input[name=token]").first["value"] }
    end
    entries = BookkeepingEntry.where(reference: "PAY-TEST")
    assert_equal [ "paypal" ], entries.distinct.pluck(:payment_service)
    assert_equal BigDecimal("23.80"), BookkeepingReport.new(entries, 2026).surplus
  end
end
