require "test_helper"

class CashReceiptsTest < ActionDispatch::IntegrationTest
  def cash_params
    { bookkeeping_entry: { paid_on: Date.current, amount: "50,00", description: "IT-Hilfe", cash_usage: "business" },
      include_tip: "1", tip: { amount: "5,50", cash_usage: "private" } }
  end

  test "Trinkgeld allein braucht keine Rechnung und zählt trotz Privatübernahme vollständig" do
    assert_difference "BookkeepingEntry.count", 1 do
      post cash_bookkeeping_entries_path, params: { tip_only: "1", bookkeeping_entry: {
        amount: "3,50", paid_on: Date.current, cash_usage: "private", payment_account: "business" } }
    end
    payment = BookkeepingEntry.order(:id).last
    assert_equal "Trinkgeld", payment.description
    assert_equal "cash", payment.payment_account
    report = BookkeepingReport.new(payment.workspace.bookkeeping_entries, Date.current.year)
    assert_equal BigDecimal("3.50"), report.income
    assert_equal report.income, report.withdrawals
    assert_nil payment.invoice_id
  end

  test "ungültige Beträge, fehlende Verwendung oder künftiger Tag speichern nichts" do
    assert_no_difference [ "BookkeepingEntry.count", "BookingEvent.count" ] do
      [ { amount: "2,123" }, { cash_usage: "" }, { cash_usage: "split", cash_private_amount: "5,50" } ].each do |change|
        post cash_bookkeeping_entries_path, params: cash_params.deep_merge(tip: change)
        assert_response :unprocessable_entity
        assert_select "[role=alert]", /Trinkgeld/
      end
      post cash_bookkeeping_entries_path, params: cash_params.deep_merge(bookkeeping_entry: { paid_on: Date.tomorrow })
      assert_response :unprocessable_entity
    end
  end

  test "Rechnung bleibt vom Trinkgeld getrennt und kann nicht zweimal bezahlt werden" do
    post cash_bookkeeping_entries_path, params: cash_params.merge(include_tip: "0")
    workspace = BookkeepingEntry.order(:id).last.workspace
    invoice = workspace.invoices.new(invoices(:one).attributes.except("id", "workspace_id", "invoice_number", "created_at", "updated_at", "customer_id"))
    invoice.invoice_lines.build(description: "IT-Hilfe", quantity: 1, unit_price: 50, unit_code: "C62")
    invoice.save!
    values = cash_params.deep_merge(bookkeeping_entry: { invoice_id: invoice.id })
    other = open_session
    other.post cash_bookkeeping_entries_path, params: values
    other.assert_response :not_found
    assert_difference [ "BookkeepingEntry.count", "BookingEvent.count" ], 2 do
      post cash_bookkeeping_entries_path, params: values
    end
    assert_equal 50, invoice.reload.payment_entry.amount
    tip = workspace.bookkeeping_entries.find_by!(reference: invoice.invoice_number, invoice_id: nil)
    assert_equal BigDecimal("5.50"), tip.amount
    assert_equal "private", tip.cash_usage
    assert_no_difference "BookkeepingEntry.count" do
      post cash_bookkeeping_entries_path, params: values
      assert_redirected_to cash_bookkeeping_entries_path
    end
  end
end
