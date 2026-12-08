require "rails_helper"

RSpec.describe Stock do
  subject { build(:stock) }

  it_behaves_like "an owner of a wallet"

  describe "validations" do
    it { is_expected.to validate_presence_of(:symbol) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:symbol).ignoring_case_sensitivity }
    it { is_expected.to validate_length_of(:symbol).is_at_most(20) }
  end

  it "stores the symbol upper-cased and trimmed" do
    expect(create(:stock, symbol: " tcs ").symbol).to eq("TCS")
  end
end
