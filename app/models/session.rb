# A signed-in session. The client holds a random bearer token; the database
# holds only its SHA-256 digest. A session ends when it expires (12 hours)
# or is revoked by signing out.
class Session < ApplicationRecord
  LIFETIME = 12.hours

  belongs_to :user

  scope :active, -> { where(revoked_at: nil).where(expires_at: Time.current..) }

  # Returns the new session and its token. The token is only ever available here.
  def self.start!(user, ip_address:, user_agent:)
    token = SecureRandom.urlsafe_base64(32)
    session = create!(user: user, token_digest: digest(token), ip_address: ip_address, user_agent: user_agent,
      expires_at: LIFETIME.from_now)
    [ session, token ]
  end

  def self.find_active(token)
    active.find_by(token_digest: digest(token)) if token.present?
  end

  def self.digest(token)
    Digest::SHA256.hexdigest(token)
  end

  def revoke!
    update!(revoked_at: Time.current)
  end
end
