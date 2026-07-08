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
end
