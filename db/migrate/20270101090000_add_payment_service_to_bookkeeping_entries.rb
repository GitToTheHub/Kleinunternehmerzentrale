class AddPaymentServiceToBookkeepingEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :bookkeeping_entries, :payment_service, :string
  end
end
