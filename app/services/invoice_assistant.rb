require "net/http"

class InvoiceAssistant
  class Unavailable < StandardError; end

  MAX_PROMPT_LENGTH = 2_000
  ENDPOINT = URI("http://127.0.0.1:11434/api/chat")
  STRING = { type: "string" }.freeze
  EURO_PRICE = /(?<![[:alnum:].,+\-−])(?<amount>\d+(?:[.,]\d+)*)(?=\s*(?:€|\bEUR\b|\bEuro\b))/i
  DATE_RANGE = /
    \b(?:vom|von)\s+\d{1,4}[.-][^\n]{0,40}\bbis\s+(?:zum\s+)?\d |
    \bzwischen\s+\d{1,4}[.-][^\n]{0,40}\bund\s+\d |
    \b\d{1,2}\.(?:\d{1,2}\.(?:\d{4})?)?\s*(?:bis\b|[–—-])\s*\d{1,2}\. |
    \b\d{4}-\d{2}-\d{2}\s*(?:bis\b|[–—-])\s*\d{4}-\d{2}-\d{2}\b
  /ix
  SERVICE_DATE = /
    \b(?:heute|gestern|vorgestern|morgen|übermorgen)\b |
    \b\d{4}-\d{2}-\d{2}\b |
    \b\d{1,2}\.\s*(?:0?[1-9]|1[0-2])\. |
    \b\d{1,2}\.\s*(?:Januar|Februar|März|April|Mai|Juni|Juli|August|September|Oktober|November|Dezember)\b |
    \b(?:am|letzten|nächsten|diesen)\s+(?:Montag|Dienstag|Mittwoch|Donnerstag|Freitag|Samstag|Sonntag)\b
  /ix

  def self.entered_prices(prompt)
    prompt.scan(EURO_PRICE).filter_map { |(amount)| decimal_price(amount) }.tally
  end

  def self.prices_match?(lines, entered_prices)
    return false unless lines.is_a?(Array) && lines.any?

    lines.map { |line| decimal_price(line["unit_price"]) if line.is_a?(Hash) }.tally == entered_prices
  end

  def self.decimal_price(value)
    return unless value.is_a?(String)

    normalized = InvoiceLine.new(unit_price: value).unit_price_before_type_cast
    BigDecimal(normalized, exception: false)
  end
  private_class_method :decimal_price

  def self.configured?
    Rails.env.local? && ENV["INVOICE_ASSISTANT_MODEL"].present?
  end

  def self.interpret(prompt, units:, customer_selected:)
    schema = {
      type: "object",
      properties: {
        clarification: { type: %w[null string] }, customer_name: STRING, title: STRING,
        service_on: STRING, service_until_on: { type: %w[null string] },
        lines: {
          type: "array", maxItems: 50, items: {
            type: "object", required: %w[description unit_code quantity unit_price],
            properties: {
              description: STRING, unit_code: { type: "string", enum: units.keys }, quantity: STRING, unit_price: STRING
            }
          }
        }
      },
      required: %w[clarification customer_name title service_on service_until_on lines]
    }
    instructions = <<~TEXT
      Extract a regular EUR invoice draft from the user's German text. Today is #{Date.current.iso8601}.
      Allowed units: #{units.to_json}. A flat rate (pauschal) has unit LS and quantity 1.
      Use only line items, prices and dates specified by the user. Return prices as decimal strings.
      For a single service day, set service_on to the date and service_until_on to null.
      For a service period, use the first day as service_on and the last day as service_until_on. Write both as YYYY-MM-DD.
      #{customer_selected ? "The customer is already selected. Set customer_name to an empty string." : "Copy the customer's name exactly."}
      Set title to an empty string unless the user specifies an invoice title.
      Set clarification to null if the required fields are available.
      Ask a short question in German in clarification if inputs are missing or ambiguous.
      Explain in clarification if the user requests a different invoice type or currency.
    TEXT

    request = Net::HTTP::Post.new(ENDPOINT, "Content-Type" => "application/json")
    request.body = {
      model: ENV.fetch("INVOICE_ASSISTANT_MODEL"), format: schema, stream: false,
      options: { temperature: 0, num_predict: 2_048 },
      messages: [ { role: "system", content: instructions }, { role: "user", content: prompt } ]
    }.to_json

    http = Net::HTTP.new(ENDPOINT.host, ENDPOINT.port, nil)
    http.open_timeout = 2
    http.read_timeout = 45
    http.write_timeout = 5
    response = http.request(request)
    raise Unavailable unless response.is_a?(Net::HTTPSuccess)

    envelope = JSON.parse(response.body)
    content = envelope.dig("message", "content") if envelope.is_a?(Hash)
    raise Unavailable unless content.is_a?(String)

    result = JSON.parse(content)
    raise Unavailable unless result.is_a?(Hash) && result.key?("clarification") &&
      (result["clarification"].nil? || result["clarification"].is_a?(String))

    result
  rescue IOError, SystemCallError, Timeout::Error, Net::HTTPBadResponse, JSON::ParserError, TypeError
    raise Unavailable
  end
end
