# frozen_string_literal: true

require "rails_helper"

RSpec.describe InjuryPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:profile) { create(:profile, user: owner) }
  let(:injury) { create(:injury, profile: profile) }

  describe "as the owner" do
    subject(:policy) { described_class.new(owner, injury) }

    it { expect(policy.index?).to be true }
    it { expect(policy.create?).to be true }
    it { expect(policy.destroy?).to be true }
  end

  describe "as another user" do
    subject(:policy) { described_class.new(other, injury) }

    it { expect(policy.index?).to be false }
    it { expect(policy.create?).to be false }
    it { expect(policy.destroy?).to be false }
  end
end
