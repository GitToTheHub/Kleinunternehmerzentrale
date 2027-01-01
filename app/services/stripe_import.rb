class StripeImport
  include ActiveModel::Model

  PURPOSES = {
    "support" => "Freiwillige Unterstützung", "sale" => "Warenverkauf",
    "other" => "Betriebseinnahme ohne Rechnungszuordnung"
  }.freeze

  attr_accessor :workspace, :rows, :choices
  attr_reader :entries

  validate :build_entries

  def matching_invoices(row)
    @open_invoices ||= workspace.invoices.includes(:invoice_lines, :cancellation, :payment_entry)
      .where(currency: "EUR").select { |invoice| invoice.payment_recordable? && !invoice.payment_entry }
      .group_by(&:payment_total)
    @open_invoices.fetch(row.fetch("amount").to_d, [])
  end

  def suggested_purpose(row)
    return "fee" if row["kind"] == "fee"
    return if matching_invoices(row).any? || %w[invoice unclear].include?(row["hint"])

    row["hint"].presence || "other"
  end

  def flag_duplicates
    references = rows.flat_map { |row| [ row["id"], *row["aliases"] ] }.compact
    scope = workspace.bookkeeping_entries
    booked = scope.where(stripe_transaction_id: references).or(scope.where(reference: references))
      .pluck(:stripe_transaction_id, :reference).flatten.compact.to_set
    rows.each do |row|
      next if row["note"]
      if booked.intersect?([ row["id"], *row["aliases"] ].to_set)
        row["note"] = "Bereits erfasst – gleiche Stripe-ID oder Belegnummer."
      end
    end
  end

  def save
    workspace.with_lock do
      next false unless valid?

      entries.each(&:save!)
      true
    end
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    errors.add(:base, "Eine Zahlung wurde inzwischen geändert oder erfasst. Es wurde nichts übernommen.")
    false
  end

  def totals
    @totals ||= entries.group_by(&:effective_year).sort.to_h.transform_values do |group|
      income, costs = group.partition { |entry| entry.kind == "income" }
      [ income.sum(&:amount), costs.sum(&:amount) ]
    end
  end

  private

  def build_entries
    @totals = nil
    @entries = []
    @invoice_ids = Set.new
    selected = rows.reject { |row| row["note"] }
    flag_duplicates
    selected.each do |row|
      choice = choices.fetch(row["id"], {})
      next if choice["purpose"] == "skip"
      if row["note"]
        errors.add(:base, "Vorgang #{row['number']} ist inzwischen gebucht. Prüfe die Auswahl erneut.")
        next
      end

      build_row(row, choice)
    end
    errors.add(:base, "Wähle mindestens einen Vorgang aus.") if entries.empty? && errors.empty?
  end

  def build_row(row, choice)
    purpose = choice.fetch("purpose") { suggested_purpose(row) }.to_s
    day = checked_date(choice["paid_on"])
    if row["kind"] == "fee"
      raise ArgumentError unless purpose == "fee"
      add_entry(row, day, "expense", row["amount"], row["radar"] ? "Radar" : "Gebühr")
    else
      invoice = nil
      if purpose.match?(/\Ainvoice:\d+\z/)
        invoice = workspace.invoices.find_by(id: purpose.split(":").last)
        unless invoice && !invoice.foreign_currency? && invoice.payment_recordable? && !invoice.payment_entry && @invoice_ids.add?(invoice.id)
          errors.add(:base, "Vorgang #{row['number']}: Wähle eine noch offene Euro-Rechnung nur einmal.")
          return
        end
      elsif !PURPOSES.key?(purpose)
        raise ArgumentError
      end
      add_entry(row, day, "income", row["amount"], invoice&.payment_description || PURPOSES.fetch(purpose), invoice)
      if row["fee"].to_d.positive?
        fee_day = choice["fee_on"].present? ? checked_date(choice["fee_on"]) : day
        add_entry(row, fee_day, "expense", row["fee"], "Transaktionsgebühr")
      end
    end
  rescue ArgumentError
    errors.add(:base, "Vorgang #{row['number']}: Prüfe Auswahl und Datum. Verwende nur tatsächlich erfolgte Zahlungen.")
  end

  def checked_date(value)
    raise ArgumentError unless value.to_s.match?(/\A\d{4}-\d{2}-\d{2}\z/)

    date = Date.iso8601(value)
    raise ArgumentError if date.future? || date.year < 1900
    date
  end

  def add_entry(row, day, kind, amount, description, invoice = nil)
    entry = workspace.bookkeeping_entries.build(kind: kind, paid_on: day, amount: amount,
      reference: row["id"], stripe_transaction_id: row["id"], payment_service: "stripe", payment_account: "business",
      category: kind == "income" ? "income_small" : "expense_other", description: "Stripe: #{description}", invoice: invoice)
    entries << entry
    unless entry.valid?
      errors.add(:base, "Vorgang #{row['number']}: #{entry.errors.full_messages.to_sentence}")
    end
  end
end
