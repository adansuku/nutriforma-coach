# frozen_string_literal: true

require "rails_helper"

# Pickers of the nutrition block editors (NUTRI-052): library recipes
# (search + franja, at most 30, the editor row in a <template>), saved meals
# for a day (the template carries the meal's rows) and saved days for a week
# (with their kcal). Only the organization's library and blocks.
RSpec.describe "Coach panel nutrition block pickers", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }

  def page
    Nokogiri::HTML(response.body)
  end

  def result_names
    page.css("turbo-frame#block_picker_results [data-picker-result]").pluck("data-name")
  end

  describe "GET /admin/panel/blocks/picker/recipes" do
    let!(:oats) { create(:recipe, name: "Avena con fruta", tags: %w[breakfast]) }
    let!(:salad) { create(:recipe, name: "Ensalada de lentejas", tags: %w[lunch]) }
    let!(:untagged) { create(:recipe, name: "Batido verde", tags: []) }
    let!(:own_draft) { create(:recipe, :private_item, :draft, organization: organization, name: "Avena propia", tags: []) }

    before do
      create(:recipe, :private_item, organization: create(:organization), name: "Avena ajena")
      create(:recipe, :draft, name: "Avena borrador global")
      create(:recipe_food, recipe: oats, food: create(:food, allergens: %w[gluten]))
    end

    it "lists the library with macros, allergens and the editor row template" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/recipes", params: { q: "avena" }

      expect(response).to have_http_status(:ok)
      expect(result_names).to contain_exactly("Avena con fruta", "Avena propia")
      result = page.at_css("[data-picker-result][data-name='Avena con fruta']")
      expect(result.text).to include("400 kcal", I18n.t("backoffice.panel.common.values.allergy.gluten"))
      row = result.at_css("template[data-picker-template] li[data-recipe-row]")
      expect(row.at_css("input[name='block[recipes][][recipe_id]']")["value"]).to eq(oats.id)
      expect(row.at_css("input[name='block[recipes][][servings]']")["value"]).to eq("1")
      expect(row.at_css("input[name='block[recipes][][key]']")["value"]).to eq("new")
    end

    it "filters by franja: tagged with it or with no meal tag" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/recipes", params: { meal_type: "breakfast" }

      expect(result_names).to contain_exactly("Avena con fruta", "Batido verde", "Avena propia")
      expect(page.at_css("input[name='block[recipes][][meal_type]']")["value"]).to eq("breakfast")
    end

    it "ignores an unknown franja and caps the results" do
      create_list(:recipe, 31)
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/recipes", params: { meal_type: "brunch" }

      expect(result_names.size).to eq(Backoffice::Panel::BlockPickersController::LIMIT)
      expect(page.text).to include(I18n.t("backoffice.panel.blocks.picker.limit", count: 30))
    end
  end

  describe "GET /admin/panel/blocks/picker/blocks (nutrition parents)" do
    let(:oats) { create(:recipe, name: "Avena", kcal: 380) }
    let!(:meal) do
      create(:block, :meal, organization: organization, name: "Desayuno base").tap do |block|
        create(:block_recipe, block: block, recipe: oats, servings: 1.5, meal_type: nil, position: 0)
      end
    end
    let!(:day) do
      create(:block, :nutrition_day, organization: organization, name: "Día base").tap do |block|
        create(:block_recipe, block: block, recipe: oats, servings: 2, meal_type: "breakfast", position: 0)
      end
    end

    before do
      create(:block, :meal, name: "Comida ajena")
      create(:block, organization: organization, name: "Sesión")
    end

    it "offers a day the saved meals, each template holding the meal's rows in the franja" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "nutrition_day", meal_type: "dinner" }

      expect(result_names).to eq([ "Desayuno base" ])
      rows = page.css("template[data-picker-template] li[data-recipe-row]")
      expect(rows.size).to eq(1)
      expect(rows.first.at_css("input[name='block[recipes][][servings]']")["value"]).to eq("1.5")
      expect(rows.first.at_css("input[name='block[recipes][][meal_type]']")["value"]).to eq("dinner")
      expect(page.at_css("[data-picker-result]").text).to include("570 kcal")
    end

    it "offers a week the saved days with their kcal and the slot template" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "nutrition_week" }

      expect(result_names).to eq([ "Día base" ])
      expect(page.at_css("[data-picker-result]").text).to include("760 kcal")
      expect(page.at_css("template[data-picker-template] input[name='block[slots][][child_block_id]']")["value"]).to eq(day.id)
    end
  end
end
