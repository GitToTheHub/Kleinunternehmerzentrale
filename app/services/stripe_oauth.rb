require "net/http"

# Stripe Apps OAuth. The operator credential is only for token exchange,
# never for reading a user's transactions.
class StripeOauth
  class Error < StandardError; end
  AccessToken = Data.define(:value) do
    def inspect = "#<StripeOauth::AccessToken [FILTERED]>"
  end

  def self.enabled?(callback)
    callback.start_with?("https://") && callback == ENV["STRIPE_APP_REDIRECT_URI"] &&
      ENV["STRIPE_APP_CLIENT_ID"].present? && ENV["STRIPE_APP_OAUTH_KEY"].to_s.start_with?("rk_live_")
  end

  def self.install_url(state)
    query = URI.encode_www_form(client_id: ENV.fetch("STRIPE_APP_CLIENT_ID"),
      redirect_uri: ENV.fetch("STRIPE_APP_REDIRECT_URI"), state: state)
    "https://marketplace.stripe.com/oauth/v2/authorize?#{query}"
  end

  def self.exchange(code)
    raise Error unless code.is_a?(String) && code.present? && code.bytesize <= 1024

    new.request(grant_type: "authorization_code", code: code)
  end

  def self.refresh(credentials)
    renewed = new.request(grant_type: "refresh_token", refresh_token: credentials.fetch("refresh_token"))
    raise Error unless renewed["account"] == credentials["account"]

    renewed
  end

  def request(parameters)
    key = ENV["STRIPE_APP_OAUTH_KEY"]
    raise Error unless key&.start_with?("rk_live_")

    post = Net::HTTP::Post.new("/v1/oauth/token")
    post.basic_auth(key, "")
    post.set_form_data(parameters)
    body = +""
    client.request(post) do |response|
      raise Error unless response.code == "200"

      response.read_body do |chunk|
        body << chunk
        raise Error if body.bytesize > 32.kilobytes
      end
    end
    credentials(JSON.parse(body))
  rescue JSON::ParserError, Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError, Net::ProtocolError, Net::HTTPBadResponse
    raise Error
  end

  private

  def client
    http = Net::HTTP.new("api.stripe.com", 443, nil)
    http.use_ssl = true
    http.open_timeout = 4
    http.read_timeout = 10
    http.write_timeout = 5
    http.max_retries = 0
    http
  end

  def credentials(result)
    raise Error unless result.is_a?(Hash) && result["scope"] == "stripe_apps" && result["livemode"] == true &&
      result["token_type"].to_s.downcase == "bearer" && result["stripe_user_id"].to_s.match?(/\Aacct_[a-zA-Z0-9]+\z/) &&
      %w[access_token refresh_token].all? { |key| result[key].is_a?(String) && result[key].match?(/\A[!-~]+\z/) }

    result.slice("access_token", "refresh_token").merge("account" => result["stripe_user_id"], "expires_at" => 55.minutes.from_now.to_i)
  end
end
