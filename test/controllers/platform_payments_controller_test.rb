require "test_helper"

class PlatformPaymentsControllerTest < ActionDispatch::IntegrationTest
  test "Zahlungswege zeigen eigene dekorative Symbole neben den lesbaren Namen" do
    get new_platform_payment_path
    assert_select ".payment-methods a[href=?] svg.button-icon[aria-hidden=true]", new_bookkeeping_entry_path(kind: "income")
    assert_select ".payment-methods a[href=?] svg.booking-category-icon[aria-hidden=true]", cash_bookkeeping_entries_path
    assert_select ".payment-routes a", count: 3
    assert_select "#payment-providers[hidden] .payment-methods a", count: 4
    assert_select ".payment-routes a[href=?][aria-expanded=false][aria-controls=payment-providers]", providers_platform_payments_path do
      assert_select "strong", "Zahlungsdienst"
      assert_select ".payment-logos svg.platform-icon", count: 4
      assert_select ".payment-logos a", count: 0
    end
    get providers_platform_payments_path
    assert_select ".payment-routes a[aria-expanded=true]", count: 1
    assert_select "#payment-providers:not([hidden])"
    PlatformPayment::PROVIDERS.each do |key, name|
      assert_select ".payment-methods a[aria-label=?] svg.platform-icon--#{key}[aria-hidden=true][focusable=false] path", name
    end
  end

  test "Stripe zeigt die Erfassungsarten unter den gewählten Karten" do
    get new_platform_payment_path
    assert_select "#stripe-methods[hidden]"
    get new_platform_payment_path(provider: "stripe")
    assert_select ".payment-routes a[aria-expanded=true]"
    assert_select "#payment-providers:not([hidden]) a[aria-expanded=true][aria-controls=stripe-methods]", count: 1
    assert_select "#stripe-methods:not([hidden]) .stripe-methods a", count: 3
  end

  def preview(provider = "stripe", **options)
    values = { reference: "PAY-123", paid_on: "2025-12-31", amount: "9,30" }
    values[:stripe_status] = "succeeded" if provider == "stripe"
    values.merge!(options)
    post preview_platform_payments_path(provider: provider), params: { platform_payment: values }
    css_select("input[name=token]").first&.[]("value")
  end

  test "Stripe akzeptiert weder ungeklärte noch erst künftige Zahlungseingänge" do
    assert_no_difference "BookkeepingEntry.count" do
      [ nil, "pending", "unclear", "unknown" ].each do |status|
        assert_nil preview("stripe", stripe_status: status)
        assert_response :unprocessable_entity
      end
      assert_nil preview("stripe", paid_on: Date.tomorrow)
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Verfügbarkeitsdatum/
    end
  end

  test "Stripe speichert die geprüften Einzelbeträge einmal und nur im eigenen Bereich" do
    token = nil
    assert_no_difference "BookkeepingEntry.count" do
      token = preview("stripe", fee: "1", fee_amount: "0,70", extra: "1", extra_amount: "0,10", extra_on: "2026-01-01")
      assert_response :success
      assert_select "main", /Nach Abzügen: 8,50/
      other = open_session
      other.post platform_payments_path, params: { token: token }
      other.assert_redirected_to new_platform_payment_path
    end
    assert_difference [ "BookkeepingEntry.count", "BookingEvent.count" ], 3 do
      post platform_payments_path, params: { token: token }
    end
    assert_redirected_to bookkeeping_entries_path(year: 2025)
    entries = BookkeepingEntry.where(reference: "PAY-123").order(:id)
    assert_equal [ 2025, 2025, 2026 ], entries.map(&:effective_year)
    assert_equal %w[income_small expense_other expense_other], entries.pluck(:category)
    assert_no_difference "BookkeepingEntry.count" do
      post platform_payments_path, params: { token: token }
      assert_response :unprocessable_entity
      assert_select "main", /schon gebucht/
    end
  end

  test "eBay bucht das Etikett als Transport und ignoriert nicht gewählte Gebühren" do
    token = preview("ebay", amount: "45,00", shipping: "1", shipping_amount: "5", shipping_on: "2026-01-03", fee: "0", fee_amount: "9")
    assert_select "main", /Nach Abzügen: 40,00/
    post platform_payments_path, params: { token: token }
    assert_equal %w[income_small expense_transport], BookkeepingEntry.where(reference: "PAY-123").order(:id).pluck(:category)
  end

  test "GitHub Sponsors ohne Abzug ergibt nur eine Einnahme" do
    token = preview("github", workspace_id: workspaces(:one).id, payment_account: "private")
    assert_difference "BookkeepingEntry.count", 1 do
      post platform_payments_path, params: { token: token }
    end
    entry = BookkeepingEntry.order(:id).last
    assert_not_equal workspaces(:one), entry.workspace
    assert_equal "business", entry.payment_account
    assert_equal "GitHub Sponsors: PAY-123", entry.description
  end

  test "nachträglich übernommene Summen sperren auch eine einzelne Gebühr vor dem Speichern" do
    post bookkeeping_entries_path, params: { bookkeeping_entry: { kind: "income", paid_on: "2025-01-02", amount: "20", description: "Test" } }
    workspace = BookkeepingEntry.order(:id).last.workspace
    token = preview("stripe", extra: "1", extra_amount: "0,50", extra_on: "2026-01-02")
    assert_predicate token, :present?
    workspace.bookkeeping_imports.create!(year: 2026, covered_through: "2026-01-31", source: "Test", amounts: { "income_small" => "100" })
    assert_no_difference [ "BookkeepingEntry.count", "BookingEvent.count" ] do
      post platform_payments_path, params: { token: token }
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /bereits übernommenen/
    end
  end

  test "fehlerhafte Gebühren und fehlendes Versanddatum blockieren die gesamte Vorschau" do
    assert_no_difference "BookkeepingEntry.count" do
      assert_nil preview("stripe", fee: "1", fee_amount: "0,001")
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Transaktionsgebühr/
      assert_nil preview("ebay", shipping: "1", shipping_amount: "1,23")
      assert_response :unprocessable_entity
      assert_select "[role=alert]", /Versandetikett/
    end
  end
end
