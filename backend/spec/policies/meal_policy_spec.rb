# frozen_string_literal: true

require "rails_helper"

RSpec.describe MealPolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:nutrition_plan) { create(:nutrition_plan, user: owner) }
  let(:meal) { create(:meal, nutrition_plan: nutrition_plan) }

  describe "as the owner" do
    it { expect(described_class.new(owner, meal).substitute?).to be true }
    it { expect(described_class.new(owner, meal).complete?).to be true }
  end

  describe "as another user" do
    it { expect(described_class.new(other, meal).substitute?).to be false }
    it { expect(described_class.new(other, meal).complete?).to be false }
  end
end
