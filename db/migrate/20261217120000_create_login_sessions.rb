class CreateLoginSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :login_sessions do |t|
      t.references :workspace, null: false, foreign_key: true
      t.string :token_digest, null: false, index: { unique: true }
      t.string :browser, null: false
      t.datetime :last_seen_at, null: false
      t.datetime :rotated_at, null: false
      t.datetime :expires_at, null: false, index: true
      t.timestamps
    end
  end
end
