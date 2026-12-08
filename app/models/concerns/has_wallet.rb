# Gives any model its own wallet. Include it and the model gets
# `has_one :wallet`, created in the same database transaction as the record
# itself: if the wallet can't be saved, the owner isn't saved either.
#
#   class Stock < ApplicationRecord
#     include HasWallet
#   end
#
# Wallets hold financial history, so an owner that has one can't be
# destroyed (`restrict_with_exception`).
module HasWallet
  extend ActiveSupport::Concern

  included do
    has_one :wallet, as: :owner, inverse_of: :owner, dependent: :restrict_with_exception

    after_create :create_wallet!
  end
end
