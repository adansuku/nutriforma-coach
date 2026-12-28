# frozen_string_literal: true

require "rails_helper"

# NUTRI-045 (regression): an organization's private library items, even
# published, are never planned for an athlete. Against the real seed: every
# published global item gets a private twin stored *before* an identical
# global copy (the original goes to draft), so a builder that takes the first
# suitable candidate would pick the private one if it ever got it.
RSpec.describe "Private library isolation in the generators" do
  let(:organization) { create(:organization) }

  before { seed_catalog! }

  def private_twins_of(model)
    originals = model.global.published.to_a
    twins = originals.map { |item| copy_of(item, "private", organization: organization) }
    originals.each { |item| copy_of(item, "global") }
    model.where(id: originals.map(&:id)).update_all(status: "draft")
    twins
  end

  def copy_of(item, suffix, **attrs)
    item.dup.tap { |copy| copy.update!(name: "#{item.name} (#{suffix})", **attrs) }
  end

  it "GenerateTrainingPlan never picks a private exercise" do
    private_ids = private_twins_of(Exercise).map(&:id)
    profile = create(:profile, equipment: "gym", sport: "strength")

    plan = GenerateTrainingPlan.new(profile.user).call

    planned_ids = plan.sessions.flat_map(&:session_exercises).map(&:exercise_id)
    expect(planned_ids).not_to be_empty
    expect(planned_ids & private_ids).to be_empty
  end

  it "GenerateNutritionPlan never picks a private recipe" do
    private_ids = private_twins_of(Recipe).map(&:id)
    profile = create(:profile)

    plan = GenerateNutritionPlan.new(profile.user, week: 1).call

    planned_ids = plan.meals.map(&:recipe_id)
    expect(planned_ids).not_to be_empty
    expect(planned_ids & private_ids).to be_empty
  end

  it "GenerateNutritionPlan leaves meals unfilled rather than use a private recipe" do
    Recipe.global.update_all(status: "draft")
    create(:recipe, organization: organization)
    profile = create(:profile)

    generator = GenerateNutritionPlan.new(profile.user, week: 1)
    plan = generator.call

    expect(plan.meals).to be_empty
    expect(generator.unfilled_meals).not_to be_empty
  end
end
