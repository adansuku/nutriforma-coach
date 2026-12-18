# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Rules plan builders" do
  # Lightweight stand-ins for recipe/exercise candidates (plain data),
  # named distinctly to avoid clashing with the AR models Recipe/Exercise.
  RecipeStub = Data.define(:id, :kcal, :tags)
  ExerciseStub = Data.define(:id, :type, :sport, :level, :equipment, :muscle_group)

  def athlete(overrides = {})
    Rules::Athlete.new(
      weight: 80.0, height: 178.0, age: 34, sex: "male", body_fat_pct: nil,
      goal: "lose_fat", sport: "trail", level: "intermediate",
      days_per_week: 4, session_minutes: 45, equipment: "gym",
      weekly_exercise_kcal: 2100, **overrides
    )
  end

  describe Rules::NutritionPlanBuilder do
    let(:targets) { Rules::MacroTargets.new(kcal: 2000, protein_g: 160, carbs_g: 200, fat_g: 60) }
    let(:recipes) do
      [ RecipeStub.new(id: "a", kcal: 500, tags: []), RecipeStub.new(id: "b", kcal: 300, tags: []),
       RecipeStub.new(id: "c", kcal: 700, tags: []) ]
    end

    # NUTRI-027
    it "only offers a recipe in the slots its meal tags allow, untagged ones fit any" do
      lunch_only = RecipeStub.new(id: "lunch", kcal: 700, tags: %w[lunch])
      any = RecipeStub.new(id: "any", kcal: 100, tags: [])
      draft = described_class.new(targets, [ lunch_only, any ]).call

      breakfast_ids = draft.meals.select { |m| m.type == "breakfast" }.map(&:recipe_id)
      expect(breakfast_ids.uniq).to eq(%w[any])
      expect(draft.meals.select { |m| m.type == "lunch" }.map(&:recipe_id)).to include("lunch")
    end

    it "spreads a slot's recipes over the week instead of repeating the closest one" do
      lunches = Array.new(4) { |i| RecipeStub.new(id: "l#{i}", kcal: 700 - (i * 20), tags: %w[lunch]) }
      others = RecipeStub.new(id: "other", kcal: 300, tags: %w[breakfast dinner snack])
      draft = described_class.new(targets, [ *lunches, others ]).call

      counts = draft.meals.select { |m| m.type == "lunch" }.map(&:recipe_id).tally
      expect(counts.values.max).to be <= 2
      expect(counts.size).to eq(4)
    end

    it "falls back to any eligible recipe when none is tagged for the slot" do
      draft = described_class.new(targets, [ RecipeStub.new(id: "lunch", kcal: 700, tags: %w[lunch]) ]).call

      expect(draft.unfilled_meals).to be_empty
      expect(draft.meals.size).to eq(28)
    end

    it "still picks the same recipes for the same input" do
      lunches = Array.new(4) { |i| RecipeStub.new(id: "l#{i}", kcal: 700 - (i * 20), tags: %w[lunch]) }
      first = described_class.new(targets, lunches).call.meals
      expect(described_class.new(targets, lunches).call.meals).to eq(first)
    end

    it "creates meals for all 7 days" do
      draft = described_class.new(targets, recipes).call
      expect(draft.meals.map(&:day).uniq).to match_array((1..7).to_a)
    end

    it "carries the macro targets" do
      draft = described_class.new(targets, recipes).call
      expect(draft.target_kcal).to eq(2000)
      expect(draft.protein_g).to eq(160)
    end

    it "picks a recipe close to each slot target" do
      draft = described_class.new(targets, recipes).call
      # lunch slot = 35% of 2000 = 700 → recipe "c"
      lunch = draft.meals.find { |m| m.day == 1 && m.type == "lunch" }
      expect(lunch.recipe_id).to eq("c")
    end
  end

  describe Rules::TrainingPlanBuilder do
    let(:exercises) do
      [ ExerciseStub.new(id: "sq", type: "strength", sport: "strength", level: "intermediate", equipment: "gym", muscle_group: "legs"),
       ExerciseStub.new(id: "row", type: "strength", sport: "strength", level: "intermediate", equipment: "gym", muscle_group: "back") ]
    end

    it "creates one session per available day" do
      draft = described_class.new(athlete(days_per_week: 4), exercises).call
      expect(draft.sessions.size).to eq(4)
    end

    it "applies the 80/20 split for runners (mostly easy runs)" do
      draft = described_class.new(athlete(sport: "trail", days_per_week: 4), exercises).call
      easy = draft.sessions.count { |s| s.type == "run" }
      quality = draft.sessions.count { |s| s.type == "run_quality" }
      expect(easy).to be >= quality
      expect(quality).to be >= 1
    end

    it "builds strength blocks with exercises for a strength athlete" do
      draft = described_class.new(athlete(sport: "strength", days_per_week: 3), exercises).call
      expect(draft.sessions).to all(have_attributes(type: "strength"))
      expect(draft.sessions.first.exercises).not_to be_empty
    end

    it "respects session minutes" do
      draft = described_class.new(athlete(session_minutes: 30), exercises).call
      expect(draft.sessions).to all(have_attributes(duration_minutes: 30))
    end

    describe "excluded_muscle_groups (R11)" do
      it "excludes exercises for the given muscle group" do
        draft = described_class.new(
          athlete(sport: "strength", days_per_week: 1), exercises, excluded_muscle_groups: %w[legs]
        ).call

        exercise_ids = draft.sessions.first.exercises.map(&:exercise_id)
        expect(exercise_ids).not_to include("sq")
        expect(exercise_ids).to include("row")
      end

      it "keeps exercises for muscle groups not excluded" do
        draft = described_class.new(
          athlete(sport: "strength", days_per_week: 1), exercises, excluded_muscle_groups: %w[shoulders]
        ).call

        exercise_ids = draft.sessions.first.exercises.map(&:exercise_id)
        expect(exercise_ids).to contain_exactly("sq", "row")
      end

      it "defaults to no exclusions when not given" do
        draft = described_class.new(athlete(sport: "strength", days_per_week: 1), exercises).call
        exercise_ids = draft.sessions.first.exercises.map(&:exercise_id)
        expect(exercise_ids).to contain_exactly("sq", "row")
      end
    end
  end
end
