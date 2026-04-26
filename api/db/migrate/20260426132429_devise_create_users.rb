# frozen_string_literal: true

class DeviseCreateUsers < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      ## Database authenticatable
      t.string :email,              null: false, default: ""
      t.string :encrypted_password, null: false, default: ""

      ## Recoverable
      t.string   :reset_password_token
      t.datetime :reset_password_sent_at

      ## Rememberable
      t.datetime :remember_created_at

      ## Profile
      t.string  :first_name
      t.string  :last_name
      t.string  :locale,   null: false, default: "ru"
      t.string  :city
      t.string  :district
      t.integer :gender   # enum: 0 male, 1 female, 2 other, 3 prefer_not_to_say
      t.date    :dob
      t.text    :bio
      t.string  :phone

      ## Authorization
      t.boolean :admin, null: false, default: false

      t.timestamps null: false
    end

    add_index :users, :email,                unique: true
    add_index :users, :reset_password_token, unique: true
  end
end
