# The invoice amount and the owner's tip are independent income entries.
# Only the former can settle an invoice.
class CashReceipt
  attr_reader :payment, :tip

  def initialize(workspace, attributes, tip: nil)
    @workspace = workspace
    defaults = { kind: "income", category: "income_small", payment_account: "cash" }
    @payment = workspace.bookkeeping_entries.build(attributes.merge(defaults))
    if tip
      @tip = workspace.bookkeeping_entries.build(tip.merge(defaults).merge(
        paid_on: payment.paid_on, reference: payment.reference, description: "Trinkgeld: #{payment.description}"))
    end
  end

  def total = payment.amount + tip&.amount.to_d

  def save
    @workspace.with_lock do
      payment.valid?
      if payment.invoice_id.nil? && payment.paid_on && payment.paid_on > Date.current
        payment.errors.add(:paid_on, "darf bei einer Barzahlung nicht in der Zukunft liegen")
      end
      if tip && !tip.valid?
        tip.errors.each { |error| payment.errors.add(:base, "Trinkgeld: #{error.full_message}") }
      end
      next false if payment.errors.any?

      payment.save!
      tip&.save!
      true
    end
  rescue ActiveRecord::RecordNotUnique
    payment.errors.add(:base, "Diese Rechnung hat schon eine Zahlung. Erfasse nur das Trinkgeld.")
    false
  end
end
