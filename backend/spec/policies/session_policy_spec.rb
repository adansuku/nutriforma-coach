# frozen_string_literal: true

require "rails_helper"

RSpec.describe SessionPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:session) { create(:session, training_plan: create(:training_plan, user: owner)) }

  describe "as the owner" do
    it { expect(described_class.new(owner, session).complete?).to be true }
    it { expect(described_class.new(owner, session).feedback?).to be true }
  end

  describe "as another user" do
    it { expect(described_class.new(other, session).complete?).to be false }
    it { expect(described_class.new(other, session).feedback?).to be false }
  end
end
