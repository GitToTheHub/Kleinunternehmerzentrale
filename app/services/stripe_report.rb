# Shared normalization for the itemized CSV and the read-only Stripe API.
# Never infer the tax date from availability or a transaction's description.
class StripeReport
  class Invalid < StandardError; end

  # Same patterns in Ruby and the local CSV reader. Never pass on the free text.
  DESCRIPTION_RULES = {
    "support" => "buy[ -]?me[ -]?a[ -]?tokens|freiwillige unterstützung|spende|donation|github sponsors",
    "sale" => "warenverkauf|warenbestellung|product sale",
    "invoice" => "rechnung|invoice|(?:re|anz|abs|sr)-[0-9]{4}-[0-9]+"
  }.transform_values { |pattern| "(?:^|[^a-z0-9])(?:#{pattern})(?:$|[^a-z0-9])" }.freeze

  def self.description_hint(description)
    matches = DESCRIPTION_RULES.filter_map { |key, pattern| key if Regexp.new(pattern, Regexp::IGNORECASE).match?(description.to_s) }
    matches.many? ? "unclear" : matches.first
  end

  def self.read(json)
    raise Invalid unless json.is_a?(String) && json.bytesize <= 512.kilobytes

    normalize_records(JSON.parse(json))
  rescue JSON::ParserError
    raise Invalid
  end

  def self.normalize_records(records)
    raise Invalid unless records.is_a?(Array) && records.size.between?(1, 200)

    counts = records.filter_map { |record| record["balance_transaction_id"] if record.is_a?(Hash) }.tally
    records.map.with_index(1) do |record, number|
      raise Invalid unless record.is_a?(Hash)
      row = new(record).normalize
      row["number"] = number
      if row["id"] && counts[row["id"]] > 1
        row = { "number" => number, "note" => "Doppelte Transaktions-ID im Bericht. Prüfe die Zeilen." }
      end
      row
    end
  end

  def initialize(record)
    @record = record
  end

  def normalize
    kind = @record["reporting_category"].to_s.downcase
    return skipped("Auszahlung – keine neue Einnahme.") if kind == "payout"
    return skipped("Erstattung – bei der ursprünglichen Zahlung erfassen.") if %w[refund payment_refund].include?(kind)
    return skipped("Andere Vorgangsart – bitte separat prüfen.") unless %w[charge payment fee stripe_fee].include?(kind)
    return skipped("Nicht in Euro abgerechnet – Umrechnung prüfen.") unless @record["currency"].to_s.casecmp?("eur")

    id = @record["balance_transaction_id"].to_s
    return skipped("Ungültige Transaktions-ID.") unless id.match?(/\Atxn_[a-zA-Z0-9]{1,120}\z/)

    gross, fee, net = %w[gross fee net].map { |key| amount(key) }
    created = date("created")
    available = date("available_on") if @record["available_on"].present?
    row = { "id" => id, "created" => created, "available" => available }
    if %w[charge payment].include?(kind)
      return skipped("Beträge stimmen nicht überein. Prüfe Brutto, Gebühr und Netto.") unless gross.positive? && gross - fee.abs == net

      hint = @record["hint"].to_s
      row["hint"] = hint if DESCRIPTION_RULES.key?(hint) || hint == "unclear"
      row.merge("kind" => "payment", "amount" => gross.to_s("F"), "fee" => fee.abs.to_s("F"),
        "balance_status" => available && @record["balance_status"].presence_in(%w[pending available]),
        "aliases" => @record.values_at("charge_id", "payment_intent_id").grep(/\A(?:ch|pi)_[a-zA-Z0-9]{1,120}\z/))
    else
      return skipped("Unklare Gebührenzeile – bitte separat prüfen.") unless net.negative? && gross <= 0 && gross - fee.abs == net

      row.merge("kind" => "fee", "amount" => (-net).to_s("F"), "radar" => @record["radar"] == true)
    end
  rescue ArgumentError
    skipped("Datum oder Betrag ungültig. Bitte Original prüfen.")
  end

  private

  def skipped(note) = { "note" => note }

  def amount(key)
    value = @record[key].to_s
    raise ArgumentError unless value.match?(/\A-?\d{1,10}(?:[.,]\d{1,2})?\z/)

    BigDecimal(value.tr(",", "."))
  end

  def date(key)
    value = @record[key].to_s
    match = value.match(/\A(\d{4}-\d{2}-\d{2}|\d{2}\.\d{2}\.\d{4})(?:[ T](?:[01]\d|2[0-3]):[0-5]\d(?::[0-5]\d(?:\.\d+)?)?)?\z/)
    raise ArgumentError unless match

    day = match[1]
    Date.strptime(day, day.include?(".") ? "%d.%m.%Y" : "%Y-%m-%d").iso8601
  end
end
