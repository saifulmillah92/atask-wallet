require "rails_helper"

RSpec.describe Password do
  let(:stored) { described_class.digest("s3cret") }

  it "stores algorithm, iterations, salt and hash, never the password" do
    expect(stored).to match(/\Apbkdf2_sha256\$#{described_class::ITERATIONS}\$[A-Za-z0-9+\/=]+\$[A-Za-z0-9+\/=]+\z/)
    expect(stored).not_to include("s3cret")
  end

  it "uses a random salt, so the same password hashes differently each time" do
    expect(described_class.digest("s3cret")).not_to eq(stored)
  end

  it "matches the right password only" do
    expect(described_class.matches?("s3cret", stored)).to be(true)
    expect(described_class.matches?("wrong", stored)).to be(false)
  end

  it "still verifies a digest made with a different iteration count" do
    expect(described_class.matches?("s3cret", described_class.digest("s3cret", iterations: 2_000))).to be(true)
  end

  it "rejects anything that isn't one of its digests" do
    expect(described_class.matches?("s3cret", nil)).to be(false)
    expect(described_class.matches?("s3cret", "s3cret")).to be(false)
  end
end
