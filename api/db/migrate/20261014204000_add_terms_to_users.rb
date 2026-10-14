# Proof of consent: when a player accepted the terms and the privacy policy,
# and which version (Legal::VERSION). Asked at every sign-in, and again in the
# app when the version changes. Existing players have none until they accept.
class AddTermsToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :terms_accepted_at, :datetime
    add_column :users, :terms_version, :string
  end
end
