# frozen_string_literal: true

require "rails_helper"

RSpec.describe User, type: :model do
  it "has a valid factory" do
    expect(build(:user)).to be_valid
  end

  it { is_expected.to have_one(:profile).dependent(:destroy) }
  it { is_expected.to validate_inclusion_of(:subscription).in_array(described_class::SUBSCRIPTIONS) }

  it "defaults subscription to free" do
    expect(create(:user).subscription).to eq("free")
  end

  describe "role (NUTRI-043)" do
    it { is_expected.to validate_inclusion_of(:role).in_array(described_class::ROLES) }
    it { is_expected.to have_many(:memberships).dependent(:destroy) }
    it { is_expected.to have_many(:organizations).through(:memberships) }

    it "defaults to athlete" do
      expect(create(:user).role).to eq("athlete")
      expect(create(:user)).not_to be_coach
    end

    it "is coach with the :coach trait" do
      expect(create(:user, :coach)).to be_coach
    end
  end
end
