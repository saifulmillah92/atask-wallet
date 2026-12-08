require "rails_helper"

RSpec.describe Session do
  let(:user) { create(:user) }

  it "returns a token once and stores only its SHA-256 digest" do
    session, token = described_class.start!(user, ip_address: "1.2.3.4", user_agent: "curl")

    expect(token.length).to be >= 43
    expect(session.token_digest).to eq(Digest::SHA256.hexdigest(token))
    expect(described_class.where(token_digest: token)).to be_empty
    expect(session).to have_attributes(ip_address: "1.2.3.4", user_agent: "curl")
    expect(session.expires_at).to be_within(1.minute).of(12.hours.from_now)
  end

  describe ".find_active" do
    let!(:started) { described_class.start!(user, ip_address: nil, user_agent: nil) }
    let(:session) { started.first }
    let(:token) { started.last }

    it "finds a live session by its token" do
      expect(described_class.find_active(token)).to eq(session)
    end

    it "ignores an unknown, blank, expired or revoked token" do
      expect(described_class.find_active("nope")).to be_nil
      expect(described_class.find_active(nil)).to be_nil

      travel 13.hours do
        expect(described_class.find_active(token)).to be_nil
      end

      session.revoke!
      expect(described_class.find_active(token)).to be_nil
    end
  end
end
