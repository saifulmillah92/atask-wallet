require "rails_helper"

RSpec.describe TeamMembership do
  subject { build(:team_membership) }

  describe "associations" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:team) }
  end

  describe "validations" do
    it { is_expected.to validate_uniqueness_of(:user_id).scoped_to(:team_id).with_message("is already in this team") }
  end

  describe "role" do
    it { is_expected.to define_enum_for(:role).with_values(member: "member", manager: "manager").backed_by_column_of_type(:string).validating }

    it "defaults to member" do
      expect(described_class.new.role).to eq("member")
    end
  end

  it "lets one user belong to several teams" do
    user = create(:user)
    create(:team_membership, user: user)
    create(:team_membership, user: user)

    expect(user.teams.count).to eq(2)
  end
end
