# frozen_string_literal: true

require "rails_helper"

# NUTRI-022: GET /v1/recipes excludes forbidden recipes by default for an
# authenticated user with a profile and declared diet/allergies — so the
# "Cambiar" alternatives never show something they can't eat.
RSpec.describe "V1::Recipes diet/allergy filtering", type: :request do
  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }

  it "excludes a recipe with a declared allergen for a user with that allergy" do
    create(:profile, user: user, allergies: %w[frutos_secos])
    almonds = create(:food, name: "Almendras", allergens: %w[frutos_secos])
    with_nuts = create(:recipe, name: "Con almendras")
    create(:recipe_food, recipe: with_nuts, food: almonds)
    create(:recipe, name: "Sin frutos secos")

    get "/v1/recipes", headers: headers

    names = response.parsed_body.map { |r| r["name"] }
    expect(names).to include("Sin frutos secos")
    expect(names).not_to include("Con almendras")
  end

  it "excludes a non-vegetarian recipe for a vegetarian user" do
    create(:profile, user: user, diet_prefs: %w[vegetarian])
    create(:recipe, name: "Vegetariana", tags: %w[vegetarian])
    create(:recipe, name: "Con carne", tags: [])

    get "/v1/recipes", headers: headers

    names = response.parsed_body.map { |r| r["name"] }
    expect(names).to include("Vegetariana")
    expect(names).not_to include("Con carne")
  end

  it "does not filter anything for a user with no profile" do
    create(:recipe, name: "Cualquiera", tags: [])

    get "/v1/recipes", headers: headers

    expect(response.parsed_body.map { |r| r["name"] }).to include("Cualquiera")
  end

  it "does not filter anything for a profile with no declared restrictions" do
    create(:profile, user: user)
    create(:recipe, name: "Cualquiera", tags: [])

    get "/v1/recipes", headers: headers

    expect(response.parsed_body.map { |r| r["name"] }).to include("Cualquiera")
  end
end
