class AddStripeConnectionToWorkspaces < ActiveRecord::Migration[8.1]
  def change
    add_column :workspaces, :stripe_key_ciphertext, :text
  end
end
