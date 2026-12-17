# frozen_string_literal: true

require "rails_helper"

# NUTRI-052: the nutrition target of a meal, day or week block on the
# blocks API (§12): create/update, serializer, duplicate and scale.
RSpec.describe "V1::Blocks nutrition target", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:path) { "/v1/organizations/#{organization.id}/blocks" }
  let(:oats) { create(:recipe, kcal: 450, protein: 18, carbs: 70, fat: 10, fiber_g: 9) }
  let(:rice) { create(:recipe, kcal: 650, protein: 30, carbs: 90, fat: 15, fiber_g: 4) }

  def json
    response.parsed_body
  end

  def day_rows
    [ { recipe_id: oats.id, meal_type: "breakfast" }, { recipe_id: rice.id, meal_type: "lunch", servings: 3 } ]
  end

  def create_block(body)
    post path, params: body, headers: auth_header_for(coach), as: :json
  end

  def update_block(block, body)
    patch "#{path}/#{block['id']}", params: body, headers: auth_header_for(coach), as: :json
  end

  def error_for(key, **options)
    "#{I18n.t('activerecord.attributes.block.target')} " \
      "#{I18n.t("activerecord.errors.models.block.attributes.target.#{key}", **options)}"
  end

  describe "create and update" do
    it "stores a normalized target and returns it in the detail and the list" do
      create_block(kind: "nutrition_day", name: "Día tipo", recipes: day_rows,
                   target: { kcal: "2400", protein: 150, carbs: "250.04", fat: "" })

      expect(response).to have_http_status(:created), response.body
      expect(json["target"]).to eq("kcal" => 2400, "protein" => 150.0, "carbs" => 250.0)

      get path, params: { kind: "nutrition_day" }, headers: auth_header_for(coach)
      expect(json.map { |block| block["target"] }).to eq([ { "kcal" => 2400, "protein" => 150.0, "carbs" => 250.0 } ])
    end

    it "accepts a target on a meal and a week, and none at all (null)" do
      create_block(kind: "meal", name: "Desayuno", recipes: [ { recipe_id: oats.id } ], target: { fat: 20 })
      expect(json["target"]).to eq("fat" => 20.0)

      create_block(kind: "nutrition_week", name: "Semana", target: { kcal: 2200 })
      expect(json["target"]).to eq("kcal" => 2200)

      create_block(kind: "nutrition_day", name: "Sin objetivo", recipes: day_rows)
      expect(json["target"]).to be_nil
    end

    it "keeps the target when the body doesn't send it, and clears it with null or an empty object" do
      create_block(kind: "nutrition_day", name: "D", recipes: day_rows, target: { kcal: 2000 })
      day = json

      update_block(day, name: "D2", version: 1)
      expect(json).to include("name" => "D2", "target" => { "kcal" => 2000 })

      update_block(day, target: { kcal: 1800, protein: 120 }, version: 2)
      expect(json["target"]).to eq("kcal" => 1800, "protein" => 120.0)

      update_block(day, target: nil, version: 3)
      expect(response).to have_http_status(:ok)
      expect(json["target"]).to be_nil

      update_block(day, target: { kcal: 1800 }, version: 4)
      update_block(day, target: {}, version: 5)
      expect(json["target"]).to be_nil
    end

    it "returns 422 with a localized message for an invalid target and saves nothing" do
      [
        [ { kcal: 50 }, error_for(:kcal_out_of_range, min: 100, max: 10_000) ],
        [ { kcal: 2000.5 }, error_for(:kcal_out_of_range, min: 100, max: 10_000) ],
        [ { kcal: "dos mil" }, error_for(:kcal_out_of_range, min: 100, max: 10_000) ],
        [ { protein: 1500 }, error_for(:grams_out_of_range, min: 0, max: 1000) ],
        [ { fat: -1 }, error_for(:grams_out_of_range, min: 0, max: 1000) ],
        [ { carbs: "mucho" }, error_for(:grams_out_of_range, min: 0, max: 1000) ],
        [ { carbs: { value: 10 } }, error_for(:grams_out_of_range, min: 0, max: 1000) ],
        [ { kcal: true }, error_for(:kcal_out_of_range, min: 100, max: 10_000) ],
        [ { kcal: 2000, sugar: 30 }, error_for(:unknown_keys, value: "sugar") ],
        [ "2000", error_for(:invalid) ],
        [ [ { kcal: 2000 } ], error_for(:invalid) ]
      ].each do |target, message|
        create_block(kind: "nutrition_day", name: "D", recipes: day_rows, target: target)

        expect(response).to have_http_status(:unprocessable_content), target.inspect
        expect(json["error"]).to include(message)
      end
      expect(Block.count).to eq(0)
    end

    it "returns 422 not_supported for a target on a training block" do
      create_block(kind: "training_session", name: "Pierna", target: { kcal: 2000 })

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(error_for(:not_supported))

      create_block(kind: "training_session", name: "Pierna", target: nil)
      expect(response).to have_http_status(:created)
      expect(json["target"]).to be_nil
    end
  end

  describe "duplicate and scale" do
    let(:day) do
      create(:block, :nutrition_day, organization: organization, created_by: coach,
                                     target: { kcal: 2400, protein: 120, carbs: 300, fat: 80 }).tap do |block|
        create(:block_recipe, block: block, recipe: oats, meal_type: "breakfast", position: 0)
        create(:block_recipe, block: block, recipe: rice, meal_type: "lunch", servings: 3, position: 1)
      end
    end

    def scale(body)
      post "#{path}/#{day.id}/scale", params: body, headers: auth_header_for(coach), as: :json
    end

    it "copies the target when duplicating" do
      post "#{path}/#{day.id}/duplicate", headers: auth_header_for(coach), as: :json

      expect(json["target"]).to eq("kcal" => 2400, "protein" => 120.0, "carbs" => 300.0, "fat" => 80.0)
    end

    it "sets the copy's kcal target and scales its macro targets by the same ratio, leaving the original" do
      scale(target_kcal: 2000)

      expect(response).to have_http_status(:created)
      expect(json["target"]).to eq("kcal" => 2000, "protein" => 100.0, "carbs" => 250.0, "fat" => 66.7)
      expect(day.reload.target).to eq("kcal" => 2400, "protein" => 120.0, "carbs" => 300.0, "fat" => 80.0)
    end

    it "scales in place, dropping macro targets that had no kcal target" do
      day.update!(target: { protein: 120 })

      scale(target_kcal: 1800, in_place: true, version: day.version)

      expect(response).to have_http_status(:ok)
      expect(json["target"]).to eq("kcal" => 1800)
    end

    it "gives a block without a target the kcal target it was scaled to" do
      day.update!(target: nil)

      scale(target_kcal: 2000)

      expect(json["target"]).to eq("kcal" => 2000)
    end
  end
end
