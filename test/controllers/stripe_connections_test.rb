require "test_helper"

class StripeConnectionsTest < ActionDispatch::IntegrationTest
  KEY = "rk_live_nurEinTest123"

  def login
    @workspace = Workspace.create!(email: "stripe-test@example.invalid", password: "EinTestpasswort!", email_confirmed_at: Time.current)
    post session_path, params: { email: @workspace.email, password: "EinTestpasswort!" }
  end

  def with_stripe(rows)
    original = StripeBalanceTransactions.method(:call)
    requests = @requests = []
    StripeBalanceTransactions.define_singleton_method(:call) do |**options|
      requests << options
      rows.deep_dup
    end
    yield
  ensure
    StripeBalanceTransactions.define_singleton_method(:call, original)
  end

  def retrieve(**params)
    post retrieve_stripe_imports_path, params: { from: "2025-12-01", to: "2025-12-31" }.merge(params)
  end

  test "Verbindung nach Zustimmung speichern, nutzen und ohne Löschung von Buchungen trennen" do
    login
    rows = [ { "number" => 1, "kind" => "payment", "id" => "txn_example", "amount" => "10.0", "fee" => "0.4",
      "created" => "2025-12-31", "available" => "2026-01-07", "balance_status" => "pending" } ]
    with_stripe(rows) do
      assert_no_difference "BookkeepingEntry.count" do
        retrieve(stripe_key: KEY, remember: "1")
        assert_response :see_other
        live_url = response.location
        follow_redirect!
        assert_equal 1, @requests.size
        assert_response :success
        assert_select ".stripe-year", /Vorschlag: EÜR 2025/
        assert_select ".stripe-year", /Stripe nimmt Zahlungen in deinem Auftrag entgegen/
        assert_select ".stripe-year", /am 31\.12\.2025 erfasst/
        assert_select ".stripe-row strong", "„Ausstehend“"
        assert_select ".stripe-row p", /voraussichtlich am 07.01.2026/
        assert_select "input[name='choices[txn_example][paid_on]'][value='2025-12-31']"
        assert_select "main", text: /Reservierung/, count: 0
        assert_not_includes response.body, KEY
        assert_not_includes live_url, KEY
        rows.first["balance_status"] = "available"
        travel 31.minutes do
          get live_url
          assert_select ".stripe-row strong", "„Verfügbar“"
          assert_equal 2, @requests.size
          assert_equal @requests.first, @requests.last
        end
        other = open_session
        other.get live_url
        other.assert_redirected_to new_platform_payment_path(provider: "stripe")
        assert_equal 2, @requests.size
      end
      ciphertext = @workspace.reload.stripe_key_ciphertext
      assert_predicate ciphertext, :present?
      assert_not_includes ciphertext, KEY
      assert_equal KEY, StripeConnection.new(@workspace).read
      get new_platform_payment_path(provider: "stripe", mode: "direct")
      assert_select "input[name=stripe_key]", count: 0
      assert_not_includes response.body, KEY
      retrieve
      follow_redirect!
      assert_select ".stripe-row strong", "„Verfügbar“"
      assert_select ".stripe-row p", /seit dem 07.01.2026/
      assert_equal KEY, @requests.last[:key]
      post preview_stripe_imports_path, params: { token: css_select("input[name=token]").first["value"],
        choices: { txn_example: { purpose: "support", paid_on: "2025-12-31" } } }
      assert_difference "BookkeepingEntry.count", 2 do
        post stripe_imports_path, params: { token: css_select("input[name=token]").first["value"], confirmed: "1" }
      end
      get export_path
      Zip::File.open_buffer(response.body) do |zip|
        zip.each do |file|
          data = zip.read(file.name)
          assert_not_includes data, KEY
          assert_not_includes data, ciphertext
        end
      end
      other = open_session
      other.delete disconnect_stripe_imports_path
      assert_equal ciphertext, @workspace.reload.stripe_key_ciphertext
      assert_no_difference "BookkeepingEntry.count" do
        delete disconnect_stripe_imports_path
        assert_nil @workspace.reload.stripe_key_ciphertext
      end
    end
  end

  test "Neuladen ohne gespeicherten Schlüssel wiederholt keinen Abruf und die Zuordnung ist an Sitzung und Laufzeit gebunden" do
    with_stripe([ { "number" => 1, "id" => "txn_demo", "kind" => "payment", "amount" => "12", "created" => "2025-12-31" } ]) do
      get retrieve_stripe_imports_path
      assert_redirected_to new_platform_payment_path(provider: "stripe", mode: "direct")
      retrieve(stripe_key: KEY)
      assert_response :see_other
      location = response.location
      assert_not_includes location, KEY
      assert_not_includes location, "txn_demo"
      2.times do
        get location
        assert_response :success
        assert_select ".stripe-meta", /txn_demo/
        assert_select "main", /Einmaliger Abruf/
        assert_includes response.headers["Cache-Control"], "no-store"
      end
      other = open_session
      other.get location
      other.assert_redirected_to new_platform_payment_path(provider: "stripe")
      travel 31.minutes do
        get location
        assert_redirected_to new_platform_payment_path(provider: "stripe")
      end
      assert_equal 1, @requests.size
    end
  end

  test "einmaliger Abruf, Testschlüssel und ungültige Zugänge hinterlassen keine Verbindung" do
    login
    with_stripe([]) do
      retrieve(stripe_key: KEY)
      assert_nil @workspace.reload.stripe_key_ciphertext
      retrieve(stripe_key: "rk_test_nurEinTest123", remember: "1")
      assert_nil @workspace.reload.stripe_key_ciphertext
      assert_redirected_to new_platform_payment_path(provider: "stripe", mode: "direct")
      follow_redirect!
      assert_select "main", text: /Stripe/
      assert_includes response.body, "Testverbindung erfolgreich"
    end
    retrieve(stripe_key: "sk_live_niemalsAbsenden", remember: "1")
    assert_redirected_to new_platform_payment_path(provider: "stripe", mode: "direct")
    assert_nil @workspace.reload.stripe_key_ciphertext
    assert_equal "[FILTERED]", ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter("stripe_key" => KEY)["stripe_key"]
  end

  test "verschlüsselte Verbindung kann in keinem anderen Bereich genutzt werden" do
    login
    StripeConnection.new(@workspace).remember!(KEY)
    other = Workspace.create!(email: "anderer@example.invalid", password: "EinTestpasswort!", email_confirmed_at: Time.current)
    other.update!(stripe_key_ciphertext: @workspace.stripe_key_ciphertext)
    assert_raises(StripeConnection::Invalid) { StripeConnection.new(other).read }
    assert_raises(StripeConnection::Invalid) { StripeConnection.new(Workspace.create!).remember!(KEY) }
  end
end
