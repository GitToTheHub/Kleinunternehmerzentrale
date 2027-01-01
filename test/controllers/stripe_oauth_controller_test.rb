require "test_helper"

class StripeOauthControllerTest < ActionDispatch::IntegrationTest
  setup do
    https!
    @settings = {
      "STRIPE_APP_REDIRECT_URI" => stripe_oauth_callback_url,
      "STRIPE_APP_CLIENT_ID" => "ca_example",
      "STRIPE_APP_OAUTH_KEY" => "rk_live_test_operator_only"
    }
    @previous = ENV.to_h.slice(*@settings.keys)
    ENV.update(@settings)
    @workspace = Workspace.create!(email: "oauth@example.invalid", password: "EinTestpasswort!", email_confirmed_at: Time.current)
    @original = StripeOauth.method(:exchange)
    credentials = { "access_token" => "test-access", "refresh_token" => "test-refresh", "account" => "acct_demo",
      "expires_at" => 55.minutes.from_now.to_i }
    calls = @calls = []
    StripeOauth.define_singleton_method(:exchange) do |code|
      calls << code
      credentials
    end
  end

  teardown do
    @settings.each_key { |name| ENV[name] = @previous[name] }
    StripeOauth.define_singleton_method(:exchange, @original)
  end

  def authorize
    post session_path, params: { email: @workspace.email, password: "EinTestpasswort!" }
    get new_platform_payment_path(provider: "stripe", mode: "direct")
    assert_response :success
    assert_select "input[name=stripe_key]", count: 0
    link = css_select("a[href^='https://marketplace.stripe.com/oauth/v2/authorize?']").first
    assert link
    query = URI.decode_www_form(URI(link["href"]).query).to_h
    assert_equal stripe_oauth_callback_url, query.fetch("redirect_uri")
    assert_equal "ca_example", query.fetch("client_id")
    assert_not_includes response.body, @settings["STRIPE_APP_OAUTH_KEY"]
    query.fetch("state")
  end

  test "bestätigtes Konto kann Stripe ohne Schlüssel verbinden und wieder trennen" do
    state = authorize
    get stripe_oauth_callback_path, params: { state: state, code: "ac_example" }
    assert_redirected_to new_platform_payment_path(provider: "stripe", mode: "direct")
    assert_equal [ "ac_example" ], @calls
    connection = StripeConnection.new(@workspace.reload)
    assert_predicate connection, :oauth?
    assert_equal "test-access", connection.read.value
    assert_not_includes @workspace.stripe_key_ciphertext, "test-refresh"
    follow_redirect!
    assert_select "h2", "Stripe ist verbunden"
    assert_not_includes response.body, "test-access"
    delete disconnect_stripe_imports_path
    get stripe_oauth_callback_path, params: { state: state, code: "ac_replay" }
    assert_nil @workspace.reload.stripe_key_ciphertext
    assert_equal [ "ac_example" ], @calls
  end

  test "falscher, abgebrochener oder abgelaufener Rücksprung verbindet nichts" do
    state = authorize
    get stripe_oauth_callback_path, params: { state: state + "x", code: "ac_bad" }
    state = authorize
    get stripe_oauth_callback_path, params: { state: state, error: "access_denied" }
    state = authorize
    travel 16.minutes do
      get stripe_oauth_callback_path, params: { state: state, code: "ac_expired" }
    end
    assert_empty @calls
    assert_nil @workspace.reload.stripe_key_ciphertext
  end

  test "ohne OAuth führt die Anleitung über die Endpoint-Suche zum einzelnen Leserecht" do
    ENV.delete("STRIPE_APP_CLIENT_ID")
    post session_path, params: { email: @workspace.email, password: "EinTestpasswort!" }
    get new_platform_payment_path(provider: "stripe", mode: "direct")
    assert_select ".stripe-steps > li", count: 4
    assert_select ".stripe-steps li:first-child strong", text: "„+ Geheimschlüssel erstellen“"
    assert_select ".stripe-steps li:nth-child(2)" do
      assert_select "strong", text: "„Mit einem Drittanbieter-Service teilen“"
      assert_select "p", /Anbietername: Kleinunternehmerzentrale\s*Website: https:\/\/kleinunternehmerzentrale\.de\z/
      assert_select "strong", text: "„Benutzerdefinierte Berechtigungen“"
    end
    assert_select ".stripe-steps li:nth-child(3)", "Gebe im Suchfeld ein: /v1/balance_transactions, wähle für Balance Lesen aus und klicke auf Weiter."
    assert_equal %w[/v1/balance_transactions Balance Lesen Weiter], css_select(".stripe-steps li:nth-child(3) code").map(&:text)
    assert_select "details .stripe-steps", count: 0
    assert_select "a[href^='https://marketplace.stripe.com']", count: 0
    assert_select "input[type=password][name=stripe_key]"
  end

  test "anderer Browser darf einen fremden Freigabecode nicht einlösen" do
    state = authorize
    other = open_session
    other.https!
    other.post session_path, params: { email: @workspace.email, password: "EinTestpasswort!" }
    other.get stripe_oauth_callback_path, params: { state: state, code: "ac_other" }
    assert_empty @calls
    assert_nil @workspace.reload.stripe_key_ciphertext
  end
end
