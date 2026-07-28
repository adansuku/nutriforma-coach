# frozen_string_literal: true

require "rails_helper"

RSpec.describe CheckinPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }

  describe "as the owner" do
    subject(:policy) { described_class.new(owner, owner) }

    it { expect(policy.index?).to be true }
    it { expect(policy.create?).to be true }
  end

  describe "as another user" do
    subject(:policy) { described_class.new(other, owner) }

    it { expect(policy.index?).to be false }
    it { expect(policy.create?).to be false }
  end
end
