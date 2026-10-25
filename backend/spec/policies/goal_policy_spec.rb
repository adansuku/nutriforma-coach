# frozen_string_literal: true

require "rails_helper"

RSpec.describe GoalPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:profile) { create(:profile, user: owner) }
  let(:goal) { create(:goal, profile: profile) }

  describe "as the owner" do
    subject(:policy) { described_class.new(owner, goal) }

    it { expect(policy.show?).to be true }
    it { expect(policy.update?).to be true }
    it { expect(policy.destroy?).to be true }
  end

  describe "as another user" do
    subject(:policy) { described_class.new(other, goal) }

    it { expect(policy.show?).to be false }
    it { expect(policy.update?).to be false }
    it { expect(policy.destroy?).to be false }
  end
end
