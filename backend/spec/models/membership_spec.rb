# frozen_string_literal: true

require "rails_helper"

RSpec.describe Membership, type: :model do
  subject { build(:membership) }

  it "has a valid factory" do
    expect(build(:membership)).to be_valid
  end

  it { is_expected.to belong_to(:organization) }
  it { is_expected.to belong_to(:user) }
  it { is_expected.to validate_inclusion_of(:role).in_array(described_class::ROLES) }
  it { is_expected.to validate_uniqueness_of(:user_id).scoped_to(:organization_id).case_insensitive }

  it "only knows owner, coach and assistant" do
    expect(described_class::ROLES).to eq(%w[owner coach assistant])
  end

  describe "#last_owner?" do
    let(:organization) { create(:organization) }
    let!(:owner) { create(:membership, :owner, organization: organization) }

    it "is true for the only owner" do
      expect(owner.last_owner?).to be(true)
    end

    it "is false when another owner exists" do
      create(:membership, :owner, organization: organization)

      expect(owner.last_owner?).to be(false)
    end

    it "is false for a non-owner" do
      coach = create(:membership, organization: organization, role: "coach")

      expect(coach.last_owner?).to be(false)
    end
  end
end
