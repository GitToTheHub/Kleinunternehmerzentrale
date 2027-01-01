class BookingEvent < ApplicationRecord
  belongs_to :workspace

  OPERATIONS = { "create" => "Erfasst", "update" => "Geändert", "destroy" => "Gelöscht" }.freeze
  FIELDS = {
    "paid_on" => "Zahlungsdatum", "kind" => "Buchungsart", "description" => "Beschreibung",
    "reference" => "Belegnummer", "amount" => "Betrag", "category" => "Kategorie", "tax_year" => "Steuerjahr",
    "vat_amount" => "Steueranteil", "deductible_percent" => "Abziehbarer Anteil", "payment_account" => "Zahlungsart", "payment_service" => "Zahlungsdienst",
    "reversal" => "Rückzahlung", "invoice_id" => "Rechnung", "original_entry_id" => "Ursprungsbuchung",
    "business_percent" => "Betrieblicher Anteil", "usage_notes" => "Begründung",
    "cash_usage" => "Bargeldverwendung", "cash_private_amount" => "Privat übernommenes Bargeld"
  }.freeze

  def self.record!(entry, operation)
    fields = operation == "update" ? entry.saved_changes.keys & FIELDS.keys : []
    return if operation == "update" && fields.empty?

    previous = entry.reversal_before_last_save ? -entry.amount_before_last_save : entry.amount_before_last_save if operation == "update"
    create!(workspace: entry.workspace, entry_id: entry.id, operation: operation, fields: fields,
      kind: entry.kind, paid_on: entry.paid_on, amount: entry.signed_amount,
      previous_amount: (previous if previous != entry.signed_amount))
  end
end
