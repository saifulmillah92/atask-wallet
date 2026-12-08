require "rails_helper"

RSpec.describe User do
  subject { build(:user) }

  it_behaves_like "an owner of a wallet"

  describe "associations" do
    it { is_expected.to have_many(:team_memberships).dependent(:destroy) }
    it { is_expected.to have_many(:teams).through(:team_memberships) }
    it { is_expected.to have_many(:sessions).dependent(:destroy) }
  end

  describe "password" do
    it "is stored only as a digest and checked by #authenticate" do
      user = create(:user, password: "correct horse")

      expect(user.password_digest).to start_with("pbkdf2_sha256$")
      expect(user.authenticate("correct horse")).to be(true)
      expect(user.authenticate("wrong")).to be(false)
    end

    it "can't be used to sign in when none was set" do
      expect(build(:user, password_digest: nil).authenticate("")).to be(false)
    end
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_uniqueness_of(:email).case_insensitive }
    it { is_expected.to allow_value("someone@example.com").for(:email) }
    it { is_expected.not_to allow_value("not-an-email", "a@").for(:email) }
  end

  describe "role" do
    it { is_expected.to define_enum_for(:role).with_values(member: "member", admin: "admin").backed_by_column_of_type(:string).validating }

    it "defaults to member" do
      expect(described_class.new.role).to eq("member")
    end
  end

  describe "normalization" do
    it "stores the email lower-cased and trimmed" do
      user = create(:user, email: "  Ada@Example.COM ")

      expect(user.email).to eq("ada@example.com")
    end

    it "finds a user by email in any case" do
      user = create(:user, email: "ada@example.com")

      expect(described_class.find_by(email: "ADA@example.com")).to eq(user)
    end

    it "collapses extra spaces in the name" do
      expect(create(:user, name: "  Ada   Lovelace ").name).to eq("Ada Lovelace")
    end
  end
end
