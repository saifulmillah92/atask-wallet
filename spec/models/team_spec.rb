require "rails_helper"

RSpec.describe Team do
  subject { build(:team) }

  it_behaves_like "an owner of a wallet"

  describe "associations" do
    it { is_expected.to have_many(:team_memberships).dependent(:destroy) }
    it { is_expected.to have_many(:users).through(:team_memberships) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:name).case_insensitive }
  end

  it "collapses extra spaces in the name" do
    expect(create(:team, name: "  Core   Platform ").name).to eq("Core Platform")
  end

  it "lists its members through memberships" do
    team = create(:team)
    manager = create(:team_membership, :manager, team: team).user
    member = create(:team_membership, team: team).user

    expect(team.users).to contain_exactly(manager, member)
  end
end
