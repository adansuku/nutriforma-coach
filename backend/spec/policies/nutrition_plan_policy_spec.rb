# frozen_string_literal: true

require "rails_helper"

RSpec.describe NutritionPlanPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:plan) { create(:nutrition_plan, user: owner) }

  describe "as the owner" do
    it { expect(described_class.new(owner, plan).show?).to be true }
    it { expect(described_class.new(owner, owner).index?).to be true }
    it { expect(described_class.new(owner, owner).generate?).to be true }
  end

  describe "as another user" do
    it { expect(described_class.new(other, plan).show?).to be false }
    it { expect(described_class.new(other, owner).index?).to be false }
    it { expect(described_class.new(other, owner).generate?).to be false }
  end
end
