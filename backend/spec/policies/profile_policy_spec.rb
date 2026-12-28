# frozen_string_literal: true

require "rails_helper"

RSpec.describe ProfilePolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:profile) { create(:profile, user: owner) }

  describe "as the owner" do
    subject(:policy) { described_class.new(owner, profile) }

    it { expect(policy.show?).to be true }
    it { expect(policy.create?).to be true }
    it { expect(policy.update?).to be true }
  end

  describe "as another user" do
    subject(:policy) { described_class.new(other, profile) }

    it { expect(policy.show?).to be false }
    it { expect(policy.create?).to be false }
    it { expect(policy.update?).to be false }
  end
end
