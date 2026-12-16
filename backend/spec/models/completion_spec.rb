# frozen_string_literal: true

require "rails_helper"

RSpec.describe Completion, type: :model do
  subject { build(:completion) }

  it { is_expected.to be_valid }
  it { is_expected.to belong_to(:user) }
  it { is_expected.to validate_inclusion_of(:kind).in_array(described_class::KINDS) }
  it { is_expected.to validate_inclusion_of(:source).in_array(described_class::SOURCES) }
  it { is_expected.to validate_presence_of(:entity_id) }
  it { is_expected.to validate_presence_of(:plan_id) }
  it { is_expected.to validate_presence_of(:completed_at) }

  it "defaults source to user" do
    expect(described_class.new.source).to eq("user")
  end

  it "enforces one row per user, kind and entity at the database level" do
    existing = create(:completion)
    duplicate = build(:completion, user: existing.user, kind: existing.kind, entity_id: existing.entity_id)

    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "is removed with its user" do
    completion = create(:completion)
    completion.user.destroy!

    expect(described_class.exists?(completion.id)).to be false
  end

  describe ".for_plan and .by_entity" do
    it "indexes the user's completions of one plan by entity id" do
      plan = create(:training_plan)
      mine = create(:completion, user: plan.user, plan_id: plan.id)
      create(:completion, user: plan.user)                  # other plan
      create(:completion, plan_id: plan.id)                 # other user

      expect(described_class.for_plan(plan).by_entity).to eq(mine.entity_id => mine)
    end
  end

  describe ".workout_days" do
    let(:plan) { create(:training_plan) }

    it "counts distinct days with a completed session of the plan" do
      create(:completion, user: plan.user, plan_id: plan.id, kind: "session", day: 1)
      create(:completion, user: plan.user, plan_id: plan.id, kind: "session", day: 1)
      create(:completion, user: plan.user, plan_id: plan.id, kind: "session", day: 3)
      create(:completion, user: plan.user, plan_id: plan.id, kind: "exercise", day: 5)

      expect(described_class.workout_days(plan)).to eq(2)
    end

    it "returns 0 without a plan" do
      expect(described_class.workout_days(nil)).to eq(0)
    end
  end
end
