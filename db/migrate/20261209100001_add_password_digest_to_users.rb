class AddPasswordDigestToUsers < ActiveRecord::Migration[8.1]
  def change
    # "pbkdf2_sha256$<iterations>$<salt>$<hash>", see Password. Nullable: a
    # user without one simply can't sign in.
    add_column :users, :password_digest, :string
  end
end
