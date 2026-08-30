class CreatePhoneVerifications < ActiveRecord::Migration[8.1]
  def change
    create_table :phone_verifications do |t|
      t.string   :phone,       null: false
      # Never the code itself: a leaked database should not hand out logins.
      t.string   :code_digest, null: false
      t.integer  :channel,     null: false, default: 0
      t.datetime :expires_at,  null: false
      t.datetime :consumed_at
      t.integer  :attempts,    null: false, default: 0
      t.string   :request_ip

      t.timestamps
    end

    add_index :phone_verifications, [ :phone, :created_at ]
    add_index :phone_verifications, :expires_at
  end
end
