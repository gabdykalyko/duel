class MakePhoneTheIdentity < ActiveRecord::Migration[8.1]
  # In Kazakhstan every SIM is registered to a named person, which makes a
  # verified number the closest thing to identity this product can get — email
  # takes ten seconds to invent and proves nothing. Phone becomes the account;
  # email becomes an optional way to reach someone later.
  def up
    add_column :users, :phone_verified_at, :datetime

    # Development rows predate the change and have no number. There are no
    # production users — this runs before the first deploy on purpose.
    User.reset_column_information
    User.where(phone: [ nil, "" ]).find_each do |user|
      user.update_columns(phone: format("+7700%07d", user.id))
    end
    User.find_each do |user|
      normalized = PhoneNumber.normalize(user.phone)
      user.update_columns(phone: normalized) if normalized && normalized != user.phone
    end

    change_column_null :users, :phone, false
    add_index :users, :phone, unique: true

    # Email is optional now, so many rows may have none. NULLs are distinct in a
    # unique index; empty strings are not, hence the default has to go too.
    change_column_default :users, :email, from: "", to: nil
    execute "UPDATE users SET email = NULL WHERE email = ''"
    change_column_null :users, :email, true
    remove_index :users, :email
    add_index :users, :email, unique: true, where: "email IS NOT NULL"

    # Nothing signs in with a password any more.
    remove_index :users, :reset_password_token
    remove_column :users, :encrypted_password
    remove_column :users, :reset_password_token
    remove_column :users, :reset_password_sent_at
    remove_column :users, :remember_created_at
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
