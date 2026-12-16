# frozen_string_literal: true

require "rails_helper"

RSpec.describe ToggleCompletion do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:training_plan) { create(:training_plan, user: user, week: 2) }
  let(:session) { create(:session, training_plan: training_plan, day: 3) }
  let!(:first) { create(:session_exercise, session: session, position: 1) }
  let!(:second) { create(:session_exercise, session: session, position: 2) }

  def mark(record)
    described_class.new(user, record: record, completed: true).call
  end

  def unmark(record)
    described_class.new(user, record: record, completed: false).call
  end

  def session_completion
    user.completions.find_by(kind: "session", entity_id: session.id)
  end

  describe "exercises" do
    it "records the event with plan, week, day and the catalog exercise" do
      completion = mark(first)

      expect(completion).to have_attributes(
        kind: "exercise", entity_id: first.id, plan_id: training_plan.id, week: 2, day: 3,
        catalog_id: first.exercise_id, source: "user"
      )
      expect(completion.completed_at).to be_present
    end

    it "is idempotent: marking twice keeps one row and the first completed_at" do
      original = mark(first)
      again = travel(1.hour) { mark(first) }

      expect(again).to eq(original)
      expect(again.completed_at).to eq(original.completed_at)
      expect(user.completions.where(kind: "exercise").count).to eq(1)
    end

    it "resolves a race on the unique index by returning the existing row" do
      existing = create(:completion, user: user, kind: "exercise", entity_id: first.id, plan_id: training_plan.id)
      allow(user.completions).to receive(:find_by).and_return(nil)

      expect(mark(first)).to eq(existing)
      expect(user.completions.where(kind: "exercise").count).to eq(1)
    end

    it "unmarking deletes the event; unmarking again is a no-op" do
      mark(first)

      expect(unmark(first)).to be_nil
      expect(unmark(first)).to be_nil
      expect(user.completions.count).to eq(0)
    end
  end

  describe "session auto rule" do
    it "does not complete the session while an exercise is pending" do
      mark(first)

      expect(session_completion).to be_nil
    end

    it "auto-completes the session when the last pending exercise is marked" do
      mark(first)
      mark(second)

      expect(session_completion).to have_attributes(source: "auto", plan_id: training_plan.id, day: 3, catalog_id: nil)
    end

    it "removes an auto session completion when an exercise is unmarked" do
      mark(first)
      mark(second)
      unmark(first)

      expect(session_completion).to be_nil
    end

    it "keeps a manually completed session when an exercise is unmarked" do
      mark(session)
      mark(first)
      mark(second)
      unmark(first)

      expect(session_completion).to have_attributes(source: "user")
    end

    it "a manual mark on an auto-completed session keeps it when an exercise is unmarked" do
      mark(first)
      mark(second)
      mark(session)
      unmark(first)

      expect(session_completion).to have_attributes(source: "user")
    end

    it "marking a session by hand does not mark its exercises" do
      mark(session)

      expect(user.completions.pluck(:kind)).to eq([ "session" ])
    end

    it "a session without exercises can only be marked manually" do
      empty = create(:session, training_plan: training_plan, day: 5)

      expect(mark(empty)).to have_attributes(kind: "session", source: "user", day: 5)
    end
  end

  describe "meals" do
    let(:nutrition_plan) { create(:nutrition_plan, user: user, week: 4) }
    let(:recipe) { create(:recipe, kcal: 450, protein: 30.0, carbs: 50.25, fat: 12.0) }

    it "snapshots the recipe macros × servings" do
      meal = create(:meal, nutrition_plan: nutrition_plan, recipe: recipe, day: 2, servings: 1.5)

      expect(mark(meal)).to have_attributes(
        kind: "meal", plan_id: nutrition_plan.id, week: 4, day: 2, catalog_id: recipe.id,
        kcal: 675, protein: 45.0, carbs: 75.4, fat: 18.0
      )
    end

    it "treats nil servings as one" do
      meal = create(:meal, nutrition_plan: nutrition_plan, recipe: recipe, servings: nil)

      expect(mark(meal).kcal).to eq(450)
    end
  end

  describe "plan regeneration for the same week" do
    let(:plan) { GenerateTrainingPlan.new(user, week: 1).call }
    let(:done_session) { plan.sessions.detect { |s| s.session_exercises.any? } }

    before do
      create(:profile, user: user, goal: "strength", sport: "strength",
                       level: "intermediate", days_per_week: 3, equipment: "gym")
      3.times { create(:exercise, type: "strength", sport: "strength", level: "intermediate", equipment: "gym") }
    end

    it "keeps the completion rows and the workout days" do
      done_session.session_exercises.each { |se| mark(se) }
      rows = user.completions.count
      expect(Completion.workout_days(plan)).to eq(1)

      regenerated = GenerateTrainingPlan.new(user, week: 1).call

      expect(regenerated.id).to eq(plan.id)
      expect(Session.exists?(done_session.id)).to be false
      expect(user.completions.count).to eq(rows)
      expect(Completion.workout_days(regenerated)).to eq(1)
    end

    it "still serializes the regenerated plan with the orphaned events" do
      done_session.session_exercises.each { |se| mark(se) }

      regenerated = GenerateTrainingPlan.new(user, week: 1).call
      json = TrainingPlanSerializer.detail(regenerated)

      expect(json[:sessions]).to all(include(completed: false))
      expect(json[:sessions].flat_map { |s| s[:exercises] }).to all(include(completed: false))
    end
  end

  describe "nutrition plan regeneration for the same week" do
    let(:plan) { GenerateNutritionPlan.new(user, week: 1).call }

    before do
      create(:profile, user: user, goal: "strength", sport: "strength",
                       level: "intermediate", days_per_week: 3, equipment: "gym")
      5.times { |i| create(:recipe, kcal: 300 + (i * 80)) }
    end

    it "keeps the meal completion rows with their macro snapshot" do
      meal = plan.meals.first
      snapshot = mark(meal)

      regenerated = GenerateNutritionPlan.new(user, week: 1).call

      expect(regenerated.id).to eq(plan.id)
      expect(Meal.exists?(meal.id)).to be false
      expect(Completion.find(snapshot.id)).to have_attributes(
        kind: "meal", entity_id: meal.id, plan_id: plan.id, week: 1, day: meal.day,
        catalog_id: meal.recipe_id, kcal: meal.recipe.kcal.round
      )
    end

    it "serializes the regenerated plan: the new meals start pending" do
      mark(plan.meals.first)

      regenerated = GenerateNutritionPlan.new(user, week: 1).call
      json = NutritionPlanSerializer.detail(regenerated)

      expect(json[:meals]).to all(include(completed: false))
      expect(json[:intake_by_day].map { |d| d[:consumed][:kcal] }).to all(eq(0))
    end
  end
end
