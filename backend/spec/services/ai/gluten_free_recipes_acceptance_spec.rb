# frozen_string_literal: true

require "rails_helper"

# NUTRI-055 acceptance criterion: with the fake client, generating 5
# gluten-free recipes creates 5 valid drafts without gluten and with macros.
RSpec.describe "AI generation acceptance: 5 gluten-free recipes" do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }

  before do
    %w[Arroz Pollo Brócoli Aceite Patata].each { |name| create(:food, name: name, allergens: []) }
    %w[Pan Pasta Cuscús].each { |name| create(:food, name: name, allergens: %w[gluten]) }
    create(:food, :private_item, organization: organization, name: "Avena", allergens: %w[gluten])
    create(:food, :private_item, organization: organization, name: "Quinoa", allergens: [])
  end

  it "creates 5 gluten-free drafts with computed macros, ai_origin and a usage row" do
    result = Ai::StartGeneration.call(organization: organization, user: coach,
                                      brief_params: { kind: "recipe", count: 5, diet: %w[gluten_free] })
    expect(result).to be_success

    perform_enqueued_jobs(only: AiGenerationJob)

    generation = result.generation.reload
    recipes = Recipe.where(id: generation.item_ids).includes(:foods)
    expect(generation).to have_attributes(status: "succeeded", rejected: [])
    expect(recipes.size).to eq(5)
    recipes.each do |recipe|
      expect(recipe).to have_attributes(status: "draft", organization_id: organization.id, created_by_id: coach.id)
      expect(recipe.tags).to include("gluten_free")
      expect(recipe.foods).to be_present
      expect(recipe.foods.flat_map(&:allergens)).not_to include("gluten")
      expect([ recipe.kcal, recipe.protein, recipe.carbs, recipe.fat ]).to all(be_present)
      expect(recipe.ai_origin).to include("generation_id" => generation.id, "model" => "claude-haiku-5-5",
                                          "prompt_version" => Ai::Prompts::PROMPT_VERSION, "generated_at" => be_present)
    end
    expect(AiUsage.where(ai_generation: generation, organization: organization).count).to eq(1)
  end
end
