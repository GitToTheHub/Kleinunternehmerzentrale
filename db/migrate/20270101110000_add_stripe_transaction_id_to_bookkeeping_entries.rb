class AddStripeTransactionIdToBookkeepingEntries < ActiveRecord::Migration[8.1]
  def change
    add_column :bookkeeping_entries, :stripe_transaction_id, :string
    add_index :bookkeeping_entries, [ :workspace_id, :stripe_transaction_id, :kind ],
      unique: true, where: "stripe_transaction_id IS NOT NULL", name: "index_stripe_entries_per_workspace"
  end
end
