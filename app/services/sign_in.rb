# Signs a user in with email and password.
#
#   session, token = SignIn.call(email: "alice@example.com", password: "password",
#                                ip_address: request.remote_ip, user_agent: request.user_agent)
#
# Returns the new session and its bearer token (the only time the token is
# available). Raises ApiError::Unauthenticated with one message for both a
# wrong email and a wrong password, so the response doesn't reveal which
# emails exist.
class SignIn
  def self.call(...)
    new(...).call
  end

  def initialize(email:, password:, ip_address:, user_agent:)
    @email = email
    @password = password
    @ip_address = ip_address
    @user_agent = user_agent
  end

  def call
    user = User.find_by(email: email)
    raise ApiError::Unauthenticated, "Invalid email or password" unless user&.authenticate(password)

    Session.start!(user, ip_address: ip_address, user_agent: user_agent)
  end

  private
    attr_reader :email, :password, :ip_address, :user_agent
end
