require "test_helper"

class StripeBalanceTransactionsTest < ActiveSupport::TestCase
  Response = Struct.new(:code, :body) do
    def read_body
      yield body
    end
  end

  setup do
    @requests = []
    @responses = []
    requests, responses = @requests, @responses
    client = Object.new
    client.define_singleton_method(:request) do |request, &block|
      requests << request
      block.call(responses.shift)
    end
    @api = StripeBalanceTransactions.new
    @api.define_singleton_method(:client) { client }
  end

  def transaction(**changes)
    { object: "balance_transaction", type: "charge", id: "txn_demo", amount: 930, fee: 70, net: 860,
      currency: "eur", source: "ch_dummy", created: Time.utc(2025, 12, 31, 22, 59).to_i,
      status: "pending", available_on: Time.utc(2026, 1, 7).to_i, description: "Nicht weitergeben" }.merge(changes)
  end

  def fetch_rows(key: "rk_live_fiktiv123456", from: Date.new(2025, 12, 31), to: Date.new(2026, 1, 1))
    @api.call(key: key, from: from, to: to)
  end

  def page(data, more: false)
    @responses << Response.new("200", { data: data, has_more: more }.to_json)
  end

  test "nur eindeutige Hinweise aus Beschreibungen weitergeben" do
    page([ transaction(description: "Buy Me a Tokens: Beispielprojekt"),
      transaction(id: "txn_two", description: "Warenverkauf"),
      transaction(id: "txn_three", description: "IT-Support"),
      transaction(id: "txn_four", description: "Spende Rechnung RE-2025-001") ])
    rows = fetch_rows
    assert_equal [ "support", "sale", nil, "unclear" ], rows.pluck("hint")
    assert_not_includes rows.to_json, "Beispielprojekt"
  end

  test "nur lesend mit Berliner Tagesgrenzen, Cursor, exakten Centbeträgen und ohne Freitexte" do
    page([ transaction ], more: true)
    page([ transaction(type: "stripe_fee", id: "txn_fee", amount: -10, fee: 0, net: -10, description: "Radar (Test)",
      created: Time.utc(2025, 12, 31, 23, 1).to_i), transaction(type: "payout", id: "txn_out") ])
    rows = fetch_rows
    assert_equal 2, @requests.size
    @requests.each do |request|
      assert_equal "GET", request.method
      assert_equal "Bearer rk_live_fiktiv123456", request["Authorization"]
      assert_not_includes request.path, "rk_live"
      assert_equal "/v1/balance_transactions", URI(request.path).path
    end
    query = URI.decode_www_form(URI(@requests.last.path).query).to_h
    assert_equal Time.utc(2025, 12, 30, 23).to_i.to_s, query["created[gte]"]
    assert_equal Time.utc(2026, 1, 1, 23).to_i.to_s, query["created[lt]"]
    assert_equal "txn_demo", query["starting_after"]
    assert_equal [ "9.3", "0.7", "2025-12-31", "2026-01-07", "pending" ], rows.first.values_at("amount", "fee", "created", "available", "balance_status")
    assert_equal [ "ch_dummy" ], rows.first["aliases"]
    assert_equal [ "0.1", "2026-01-01", true ], rows.second.values_at("amount", "created", "radar")
    assert_match(/Auszahlung/, rows.last["note"])
    assert_not_includes rows.to_json, "Nicht weitergeben"
  end

  test "Sommerzeitwechsel erfasst den ganzen lokalen Tag und liefert keine erfundenen Buchungen" do
    page([])
    assert_empty fetch_rows(from: Date.new(2025, 3, 30), to: Date.new(2025, 3, 30))
    query = URI.decode_www_form(URI(@requests.first.path).query).to_h
    assert_equal 23.hours.to_i, query["created[lt]"].to_i - query["created[gte]"].to_i
  end

  test "kein Vollzugriff, kein künftiges Datum und keine umgekehrten Intervalle" do
    assert_raises(StripeBalanceTransactions::Error) { fetch_rows(key: "sk_live_fiktiv123456") }
    assert_raises(StripeBalanceTransactions::Error) { fetch_rows(to: Date.tomorrow) }
    assert_raises(StripeBalanceTransactions::Error) { fetch_rows(to: Date.new(2025, 1, 1)) }
    assert_empty @requests
  end

  test "nur ein serverseitig eingelöster Zugang darf als OAuth-Token verwendet werden" do
    assert_raises(StripeBalanceTransactions::Error) { fetch_rows(key: "oauth_example") }
    page([])
    assert_empty fetch_rows(key: StripeOauth::AccessToken.new("oauth_example"))
    assert_equal "Bearer oauth_example", @requests.first["Authorization"]
  end

  test "Fehler, Weiterleitungen und ungültige Antworten liefern keine Teilergebnisse oder Geheimnisse" do
    %w[301 401 403 429 500 200].each do |code|
      page([ transaction ], more: true)
      @responses << Response.new(code, "vertraulicher Antworttext")
      error = assert_raises(StripeBalanceTransactions::Error) { fetch_rows }
      assert_not_includes error.message, "vertraulich"
      assert_not_includes error.message, "rk_live"
    end
    page([ transaction(amount: 9.301) ])
    assert_raises(StripeBalanceTransactions::Error) { fetch_rows }
    page(Array.new(100) { transaction }, more: true)
    page(Array.new(100) { transaction(id: "txn_next") }, more: true)
    assert_raises(StripeBalanceTransactions::Error) { fetch_rows }
  end
end
