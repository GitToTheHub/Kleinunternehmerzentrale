require "test_helper"

class StripeOauthTest < ActiveSupport::TestCase
  test "Freigabecode wird nur per POST am Stripe-Tokenendpunkt eingelöst" do
    previous = ENV["STRIPE_APP_OAUTH_KEY"]
    ENV["STRIPE_APP_OAUTH_KEY"] = "rk_live_operator_example"
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.define_singleton_method(:read_body) do |&block|
      block.call({ access_token: "access", refresh_token: "refresh", livemode: true,
        scope: "stripe_apps", token_type: "bearer", stripe_user_id: "acct_demo" }.to_json)
    end
    requests = []
    oauth = StripeOauth.new
    client = oauth.send(:client)
    assert_equal "api.stripe.com", client.address
    assert_predicate client, :use_ssl?
    client.define_singleton_method(:request) do |request, &block|
      requests << request
      block.call(response)
    end
    oauth.define_singleton_method(:client) { client }
    credentials = oauth.request(grant_type: "authorization_code", code: "ac_example")
    assert_equal "acct_demo", credentials["account"]
    assert_equal "POST", requests.first.method
    assert_equal "/v1/oauth/token", requests.first.path
    assert_equal({ "grant_type" => "authorization_code", "code" => "ac_example" }, URI.decode_www_form(requests.first.body).to_h)
  ensure
    ENV["STRIPE_APP_OAUTH_KEY"] = previous
  end

  test "Tokenwechsel akzeptiert ausschließlich Live-Freigaben für Stripe Apps" do
    result = { "access_token" => "access", "refresh_token" => "refresh", "livemode" => true,
      "scope" => "stripe_apps", "token_type" => "bearer", "stripe_user_id" => "acct_example" }
    oauth = StripeOauth.new
    assert_equal "acct_example", oauth.send(:credentials, result)["account"]
    [ { "refresh_token" => nil }, { "livemode" => false }, { "scope" => "read_write" }, { "access_token" => "a\nb" } ].each do |change|
      assert_raises(StripeOauth::Error) { oauth.send(:credentials, result.merge(change)) }
    end
  end

  test "erneuerte Zugangsdaten ersetzen die alten, aber keine inzwischen getrennte Verbindung" do
    workspace = Workspace.create!(email: "refresh@example.invalid", password: "EinTestpasswort!", email_confirmed_at: Time.current)
    connection = StripeConnection.new(workspace)
    old = { "access_token" => "old", "refresh_token" => "refresh", "expires_at" => 0, "account" => "acct_example" }
    connection.connect!(old)
    original = StripeOauth.method(:refresh)
    StripeOauth.define_singleton_method(:refresh) do |credentials|
      credentials.merge("access_token" => "new", "refresh_token" => "new_refresh", "expires_at" => 1.hour.from_now.to_i)
    end
    assert_equal "new", connection.read.value
    assert_equal "new", StripeConnection.new(workspace.reload).read.value
    StripeOauth.define_singleton_method(:refresh) do |credentials|
      StripeConnection.new(Workspace.find(workspace.id)).disconnect!
      credentials.merge("access_token" => "obsolete")
    end
    travel 2.hours do
      assert_raises(StripeConnection::Invalid) { connection.read }
      assert_nil workspace.reload.stripe_key_ciphertext
    end
  ensure
    StripeOauth.define_singleton_method(:refresh, original) if original
  end
end
