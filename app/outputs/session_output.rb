# The signed-in user, their wallet and teams, and when the session expires.
# The controller passes the wallet with its balance and the user's team
# memberships (with their teams), so rendering runs no queries.
# Sign-in also passes the token, the only time it is ever returned.
class SessionOutput < ApplicationOutput
  def initialize(session, wallet:, balance:, memberships:, token: nil)
    super(session)
    @wallet = wallet
    @balance = balance
    @memberships = memberships
    @token = token
  end

  def format
    {
      token: @token,
      expires_at: object.expires_at,
      user: UserOutput.new(object.user).format,
      wallet: WalletOutput.new(@wallet, balance: @balance).format,
      teams: @memberships.map { |m| { id: m.team_id, name: m.team.name, role: m.role } }
    }.compact
  end
end
