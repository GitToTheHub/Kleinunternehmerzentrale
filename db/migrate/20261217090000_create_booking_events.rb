class CreateBookingEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :booking_events do |t|
      t.references :workspace, null: false, foreign_key: true, index: false
      # Die Zuordnung bleibt auch nach dem Löschen der Buchung nachvollziehbar.
      t.integer :entry_id, null: false
      t.string :operation, null: false
      t.string :kind, null: false
      t.date :paid_on, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.decimal :previous_amount, precision: 12, scale: 2
      t.json :fields, default: [], null: false
      t.datetime :created_at, null: false
      t.index [ :workspace_id, :id ]
    end
  end
end
