# frozen_string_literal: true

require "rails_helper"

RSpec.describe SessionExercisePolicy do
  let(:owner) { create(:user) }
  let(:other) { create(:user) }
  let(:plan) { create(:training_plan, user: owner) }
  let(:session) { create(:session, training_plan: plan) }
  let(:session_exercise) { create(:session_exercise, session: session) }

  describe "as the owner" do
    it { expect(described_class.new(owner, session_exercise).substitute?).to be true }
    it { expect(described_class.new(owner, session_exercise).complete?).to be true }
  end

  describe "as another user" do
    it { expect(described_class.new(other, session_exercise).substitute?).to be false }
    it { expect(described_class.new(other, session_exercise).complete?).to be false }
  end
end
