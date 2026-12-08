# Who may move money into and out of which wallet:
#
#   Wallet owner        Deposit into it         Withdraw or transfer out of it
#   The user            yes                     yes
#   A team              any team member         team managers only
#   A stock             admins only             admins only
#   Any other user      no (transfers only)     no
#
# Admins may do both on every wallet. Anyone may be the *target* of a
# transfer: receiving money needs no permission. (System wallets are
# rejected by WalletTransaction's own validation, not here.)
class WalletPolicy
  def initialize(user)
    @user = user
  end

  # A Credit into this wallet.
  def deposit?(wallet)
    return true if user.admin?

    case wallet.owner
    when User then wallet.owner == user
    when Team then member_of?(wallet.owner)
    else false
    end
  end

  # Seeing the wallet, its history and its movements: the same people who
  # may deposit into it.
  def view?(wallet)
    deposit?(wallet)
  end

  def view!(wallet)
    raise ApiError::Forbidden, "You are not allowed to see this wallet" unless view?(wallet)
  end

  # A movement is visible to anyone who may see its source or target wallet.
  def view_transaction!(movement)
    visible = [ movement.source_wallet, movement.target_wallet ].compact.any? { |wallet| view?(wallet) }
    raise ApiError::Forbidden, "You are not allowed to see this transaction" unless visible
  end

  # A Debit out of this wallet, or a Transfer that takes money from it.
  def withdraw?(wallet)
    return true if user.admin?

    case wallet.owner
    when User then wallet.owner == user
    when Team then member_of?(wallet.owner, role: :manager)
    else false
    end
  end

  private
    attr_reader :user

    def member_of?(team, role: nil)
      memberships = team.team_memberships.where(user: user)
      memberships = memberships.where(role: role) if role
      memberships.exists?
    end
end
