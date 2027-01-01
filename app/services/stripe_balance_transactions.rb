require "net/http"

class StripeBalanceTransactions
  class Error < StandardError; end

  ENDPOINT = URI("https://api.stripe.com/v1/balance_transactions").freeze
  VERSION = "2026-12-16.endive"
  INVALID = "Die Antwort von Stripe war unvollständig. Es wurde nichts übernommen."
  TOO_MANY = "Mehr als 200 Vorgänge. Wähle bitte einen kürzeren Zeitraum. Es wurde nichts übernommen."

  def self.call(key:, from:, to:)
    new.call(key: key, from: from, to: to)
  end

  def call(key:, from:, to:)
    if key.is_a?(StripeOauth::AccessToken)
      key = key.value
    elsif !key.is_a?(String) || !key.match?(/\Ark_(?:live|test)_[a-zA-Z0-9_]{12,240}\z/)
      raise Error, "Verwende einen eingeschränkten Stripe-Schlüssel (rk_live_ oder rk_test_), keinen geheimen Vollzugriffsschlüssel."
    end
    unless from && to && from <= to && to <= Date.current && from.year >= 1900
      raise Error, "Prüfe den Zeitraum. Das Ende darf nicht vor dem Beginn oder in der Zukunft liegen."
    end

    # Berlin midnight to the next local midnight, including DST changes.
    query = { "created[gte]" => from.in_time_zone.to_i, "created[lt]" => to.tomorrow.in_time_zone.to_i, "limit" => 100 }
    records = []
    cursors = Set.new
    loop do
      page = request(key, query)
      unless page.is_a?(Hash) && page["data"].is_a?(Array) && [ true, false ].include?(page["has_more"])
        raise Error, INVALID
      end
      records.concat(page["data"].map { |transaction| report_row(transaction) })
      raise Error, TOO_MANY if records.size > 200
      break unless page["has_more"]
      raise Error, TOO_MANY if records.size == 200
      raise Error, INVALID if page["data"].empty? || !cursors.add?(records.last["balance_transaction_id"])

      query["starting_after"] = records.last.fetch("balance_transaction_id")
    end

    records.empty? ? [] : StripeReport.normalize_records(records)
  rescue JSON::ParserError, KeyError, TypeError, RangeError, StripeReport::Invalid
    raise Error, INVALID
  rescue Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError, Net::ProtocolError, Net::HTTPBadResponse
    raise Error, "Stripe ist gerade nicht erreichbar. Bitte versuche es später erneut."
  end

  private

  def client
    http = Net::HTTP.new(ENDPOINT.host, ENDPOINT.port, nil)
    http.use_ssl = true
    http.open_timeout = 4
    http.read_timeout = 10
    http.write_timeout = 5
    http.max_retries = 0
    http
  end

  def request(key, query)
    get = Net::HTTP::Get.new("#{ENDPOINT.path}?#{URI.encode_www_form(query)}")
    get["Authorization"] = "Bearer #{key}"
    get["Stripe-Version"] = VERSION
    body = +""
    client.request(get) do |response|
      case response.code
      when "200"
        response.read_body do |chunk|
          body << chunk
          raise Error, INVALID if body.bytesize > 4.megabytes
        end
      when "401" then raise Error, "Stripe hat den Schlüssel nicht akzeptiert. Prüfe, ob er gültig ist."
      when "403" then raise Error, "Stripe verweigert den Zugriff. Suche in den Berechtigungen nach #{ENDPOINT.path} und prüfe „Lesen“ sowie mögliche IP-Beschränkungen."
      when "429" then raise Error, "Zu viele Anfragen an Stripe. Bitte warte kurz."
      else raise Error, "Stripe konnte die Saldenbewegungen nicht liefern. Bitte versuche es später erneut."
      end
    end
    JSON.parse(body)
  end

  def report_row(item)
    raise Error, INVALID unless item.is_a?(Hash) && item["object"] == "balance_transaction" &&
      item["id"].to_s.match?(/\Atxn_[a-zA-Z0-9]{1,120}\z/)

    type = item.fetch("type")
    row = { "balance_transaction_id" => item["id"], "reporting_category" => type, "currency" => item.fetch("currency") }
    return row unless %w[charge payment stripe_fee].include?(type) && item["currency"] == "eur"

    row.merge!(
      "created" => local_date(item.fetch("created")), "available_on" => local_date(item.fetch("available_on")),
      "gross" => euros(item.fetch("amount")), "fee" => euros(item.fetch("fee")), "net" => euros(item.fetch("net")),
      "charge_id" => item["source"], "radar" => item["description"].to_s.match?(/\ARadar\b/i),
      "hint" => StripeReport.description_hint(item["description"]),
      "balance_status" => item["status"]
    )
  end

  def local_date(timestamp)
    raise Error, INVALID unless timestamp.is_a?(Integer)

    Time.zone.at(timestamp).to_date.iso8601
  end

  def euros(cents)
    raise Error, INVALID unless cents.is_a?(Integer)

    (cents.to_d / 100).to_s("F")
  end
end
