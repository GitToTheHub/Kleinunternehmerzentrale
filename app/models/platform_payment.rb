# A temporary form. Only the ordinary income and expense entries are persisted.
class PlatformPayment
  include ActiveModel::Model

  PROVIDERS = BookkeepingEntry::PAYMENT_SERVICES
  COSTS = {
    "fee" => [ "Transaktionsgebühr", "expense_other" ],
    "extra" => [ "Separat berechnete Gebühr", "expense_other" ],
    "shipping" => [ "Versandetikett", "expense_transport" ]
  }.freeze
  INPUTS = %w[reference description paid_on amount stripe_status] + COSTS.keys.flat_map { |key| [ key, "#{key}_amount", "#{key}_on" ] }

  attr_accessor :workspace, :provider, *INPUTS
  attr_reader :entries

  validates :reference, presence: { message: "Bitte gib eine eindeutige Belegnummer an." }
  validate :check_entries

  def name = PROVIDERS.fetch(provider)
  def stripe? = provider == "stripe"
  def ready? = !stripe? || %w[succeeded verified].include?(stripe_status)

  def costs
    case provider
    when "paypal" then COSTS.slice("fee")
    when "ebay" then COSTS.slice("fee", "shipping")
    else COSTS.slice("fee", "extra")
    end
  end
  def balance = entries.first.amount - entries.drop(1).sum(&:amount)

  def save
    workspace.with_lock do
      next false unless valid?

      entries.each(&:save!)
      true
    end
  end

  private

  def check_entries
    unless ready?
      errors.add(:base, "Prüfe zuerst, ob Stripe das Geld bereits für dich erhalten hat.")
      return
    end
    scope = workspace.bookkeeping_entries
    if reference.present? && scope.where(reference: reference.strip).or(scope.where(stripe_transaction_id: reference.strip)).exists?
      errors.add(:base, "Diese Belegnummer ist schon gebucht. Prüfe die vorhandenen Buchungen, bevor du die Zahlung erneut erfasst.")
    end

    @entries = []
    add_entry("Einnahme", "income", "income_small", amount, paid_on, description.presence || reference)
    if stripe? && entries.first.paid_on&.future?
      errors.add(:paid_on, "Der Zahlungseingang darf nicht in der Zukunft liegen. Prüfe, ob du das Verfügbarkeitsdatum erwischt hast.")
    end
    costs.each do |key, (label, category)|
      next unless public_send(key) == "1"

      date = public_send("#{key}_on")
      date = paid_on if key == "fee" && date.blank?
      add_entry(label, "expense", category, public_send("#{key}_amount"), date, label)
    end
  end

  def add_entry(label, kind, category, value, date, detail)
    entry = workspace.bookkeeping_entries.build(kind: kind, category: category, amount: value,
      paid_on: date, payment_account: "business", payment_service: provider, reference: reference.to_s.strip, description: "#{name}: #{detail}")
    entries << entry
    unless entry.valid?
      entry.errors.each do |error|
        field = { amount: "Betrag", paid_on: "Datum" }.fetch(error.attribute, error.attribute.to_s)
        errors.add(:base, "#{label}: #{field} #{error.message}")
      end
    end
  end
end
