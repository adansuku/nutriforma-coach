# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::TrainingPlanBuilder do
  ExerciseCandidate = Struct.new(:id, :type, :sport, :level, :equipment, :muscle_group)

  def athlete(overrides = {})
    Rules::Athlete.new(
      weight: 80.0, height: 178.0, age: 34, sex: "male", body_fat_pct: nil,
      goal: "lose_fat", sport: "strength", level: "intermediate",
      days_per_week: 3, session_minutes: 45, equipment: "gym",
      weekly_exercise_kcal: 1500, **overrides
    )
  end

  def exercises(count = 5, level: "intermediate", equipment: "gym")
    count.times.map { |i| ExerciseCandidate.new(i, "strength", "strength", level, equipment, "legs") }
  end

  describe "volume_delta_pct" do
    it "keeps the template's max sets when there is no adjustment" do
      draft = described_class.new(athlete, exercises).call
      sets = draft.sessions.first.exercises.first.sets

      expect(sets).to eq(4) # intermediate template: sets [3, 4]
    end

    it "scales sets down for a negative delta (deload), clamped to the template minimum" do
      draft = described_class.new(athlete, exercises, volume_delta_pct: -0.5).call
      sets = draft.sessions.first.exercises.first.sets

      expect(sets).to eq(3) # 4 * 0.5 = 2, clamped up to the template min (3)
    end

    it "never exceeds the template's max sets even with a positive delta" do
      draft = described_class.new(athlete, exercises, volume_delta_pct: 0.5).call
      sets = draft.sessions.first.exercises.first.sets

      expect(sets).to eq(4) # 4 * 1.5 = 6, clamped down to the template max (4)
    end
  end

  # NUTRI-027
  describe "strength variety" do
    let(:groups) { %w[arms back chest core legs shoulders] }
    let(:candidates) do
      groups.flat_map do |group|
        %w[a b].map { |v| ExerciseCandidate.new("#{group}-#{v}", "strength", "strength", "intermediate", "gym", group) }
      end
    end
    let(:sessions) { described_class.new(athlete, candidates).call.sessions.map { |s| s.exercises.map(&:exercise_id) } }

    it "trains every muscle group during the week, five different ones per session" do
      trained = sessions.map { |ids| ids.map { |id| id.split("-").first } }

      expect(trained.map { |g| g.uniq.size }).to all(eq(5))
      expect(trained.flatten.uniq).to match_array(groups)
    end

    it "shares no exercise between consecutive sessions" do
      sessions.each_cons(2) { |a, b| expect(a & b).to be_empty }
    end
  end
end
