# frozen_string_literal: true

require "rails_helper"

# NUTRI-056 acceptance criteria, with the fake client end to end
# (StartGeneration → AiGenerationJob → RunGeneration):
#   - a 4-week training_program brief → a draft AI program with 4 week slots
#     (day_offset 0/7/14/21), weeks of sessions, sessions of library exercises;
#   - an injured knee → no `legs` exercise in any session;
#   - a gluten_free nutrition_day → no gluten recipe;
#   - kcal 2200 → the day's totals within ±2 %.
RSpec.describe "AI block generation acceptance" do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }

  def generate(**brief)
    result = Ai::StartGeneration.call(organization: organization, user: coach, brief_params: brief)
    expect(result).to be_success, result.brief.errors.full_messages.to_sentence

    perform_enqueued_jobs(only: AiGenerationJob)
    result.generation.reload
  end

  def day_kcal(day)
    day.block_recipes.includes(:recipe).sum { |row| row.recipe.kcal.to_f * row.servings.to_f }
  end

  describe "a 4-week training program for an injured knee" do
    let!(:library) do
      %w[legs core back arms shoulders chest legs full_body].each_with_index.map do |group, index|
        create(:exercise, name: "Trail #{index}", sport: "trail", muscle_group: group)
      end
    end

    it "is a draft AI program of 4 weekly slots, weeks of sessions and sessions of library exercises" do
      generation = generate(kind: "training_program", sport: "trail", level: "intermediate", weeks: 4,
                            days_per_week: 3, injury_areas: %w[rodilla], goal: "50 km de trail")

      expect(generation).to have_attributes(status: "succeeded", error_code: nil, rejected: [], warnings: [],
                                            item_ids: [], model: "claude-sonnet-5-5")
      program = generation.block
      expect(program).to have_attributes(kind: "training_program", source: "ai", status: "draft", sport: "trail",
                                         organization_id: organization.id, created_by_id: coach.id)
      expect(program).to be_ai
      expect(program.slots.map(&:day_offset)).to eq([ 0, 7, 14, 21 ])

      weeks = program.slots.map(&:child_block)
      expect(weeks.map(&:kind).uniq).to eq(%w[training_week])
      sessions = weeks.flat_map { |week| week.slots.map(&:child_block) }
      expect(sessions.map(&:kind).uniq).to eq(%w[training_session])
      expect(weeks.first.slots.size).to eq(3)
      expect((weeks + sessions).map { |block| [ block.source, block.status ] }.uniq).to eq([ %w[ai draft] ])

      exercises = sessions.flat_map(&:exercises)
      expect(exercises).to be_present
      expect(exercises.map(&:id) - library.map(&:id)).to be_empty
      expect(exercises.map(&:muscle_group)).not_to include("legs")
    end
  end

  describe "a gluten-free day of 2200 kcal" do
    let(:flour) { create(:food, name: "Harina", allergens: %w[gluten]) }

    before do
      %w[breakfast lunch snack dinner].each_with_index do |meal, index|
        create(:recipe, name: "Sin gluten #{meal}", tags: [ "gluten_free", meal ], kcal: 300 + (index * 75))
      end
      # Off the diet (no gluten_free tag) and tagged but carrying gluten.
      create(:recipe, name: "Bocadillo", tags: %w[lunch], kcal: 500)
      create(:recipe_food, food: flour, recipe: create(:recipe, name: "Bizcocho", tags: %w[gluten_free snack], kcal: 350))
    end

    it "uses only gluten-free recipes and scales the servings to the kcal target" do
      generation = generate(kind: "nutrition_day", diet: %w[gluten_free], kcal: 2200)

      expect(generation).to have_attributes(status: "succeeded", warnings: [], rejected: [])
      day = generation.block
      expect(day).to have_attributes(kind: "nutrition_day", source: "ai", status: "draft", target: { "kcal" => 2200 })
      expect(day.recipes.map(&:name)).to all(start_with("Sin gluten"))
      expect(day.block_recipes.map(&:meal_type)).to eq(%w[breakfast lunch snack dinner])
      expect(day_kcal(day)).to be_within(2200 * 0.02).of(2200)
    end
  end
end
