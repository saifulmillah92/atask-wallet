# Shared by every model that includes HasWallet.
RSpec.shared_examples "an owner of a wallet" do
  it { is_expected.to have_one(:wallet).dependent(:restrict_with_exception) }

  it "gets exactly one IDR wallet when it is created" do
    owner = create(described_class.model_name.singular)

    expect(owner.wallet).to be_persisted
    expect(owner.wallet).to have_attributes(owner: owner, currency: "IDR", code: nil)
    expect(Wallet.where(owner: owner).count).to eq(1)
  end

  it "is not saved when its wallet cannot be saved" do
    owner = build(described_class.model_name.singular)
    allow(owner).to receive(:create_wallet!).and_raise(ActiveRecord::RecordInvalid)

    expect(owner.save).to be(false)
    expect(described_class.count).to eq(0)
    expect(Wallet.count).to eq(0)
  end

  it "cannot be destroyed while it has a wallet" do
    owner = create(described_class.model_name.singular)

    expect { owner.destroy }.to raise_error(ActiveRecord::DeleteRestrictionError)
    expect(owner.class.exists?(owner.id)).to be(true)
  end
end
