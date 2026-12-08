# Password hashing with PBKDF2-HMAC-SHA256 from Ruby's OpenSSL, so no bcrypt
# gem (and no has_secure_password, which needs it).
#
# Stored as "pbkdf2_sha256$<iterations>$<salt>$<hash>" with salt and hash in
# Base64. The iteration count is part of the string, so it can be raised
# later and old passwords still verify.
module Password
  ITERATIONS = Rails.env.test? ? 1_000 : 600_000 # slow on purpose, except in tests

  module_function

  def digest(password, iterations: ITERATIONS, salt: SecureRandom.random_bytes(16))
    hash = OpenSSL::KDF.pbkdf2_hmac(password.to_s, salt: salt, iterations: iterations, length: 32, hash: "SHA256")
    [ "pbkdf2_sha256", iterations, Base64.strict_encode64(salt), Base64.strict_encode64(hash) ].join("$")
  end

  def matches?(password, stored)
    algorithm, iterations, salt = stored.to_s.split("$")
    return false unless algorithm == "pbkdf2_sha256"

    candidate = digest(password, iterations: Integer(iterations), salt: Base64.strict_decode64(salt))
    ActiveSupport::SecurityUtils.secure_compare(candidate, stored) # constant time, no timing leak
  end
end
