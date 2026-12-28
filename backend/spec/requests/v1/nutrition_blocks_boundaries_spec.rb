# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: the edges of the nutrition blocks API that complement
# spec/requests/v1/nutrition_blocks_spec.rb — the permission matrix
# (LibraryItemPolicy: edit_library / publish_library) on every nutrition
# kind and route, malformed bodies (always 422, never 500), recipe rows on
# update, references out of the library, totals computed on read and the
# diet of a week.
RSpec.describe "V1::Blocks nutrition boundaries", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { member("owner") }
  let(:coach) { member("coach") }
  let(:other_coach) { member("coach") }
  let(:assistant) { member("assistant") }
  let(:outsider) { create(:user, :coach) }
  let(:athlete) { create(:user) }
  let(:path) { "/v1/organizations/#{organization.id}/blocks" }
  let(:oats) { create(:recipe, name: "Avena", kcal: 450, protein: 18, carbs: 70, fat: 10, fiber_g: 9, tags: %w[vegan]) }
  let(:rice) { create(:recipe, name: "Arroz", kcal: 480, protein: 30, carbs: 60, fat: 12, fiber_g: 4, tags: %w[vegetarian]) }

  def member(role)
    create(:membership, organization: organization, role: role).user
  end

  def json
    response.parsed_body
  end

  def headers(user)
    auth_header_for(user)
  end

  # A nutrition day of the organization with one lunch row of `recipe`.
  def day_block(created_by: coach, status: "draft", recipe: oats, servings: 1.0)
    create(:block, :nutrition_day, organization: organization, created_by: created_by, status: status).tap do |day|
      create(:block_recipe, block: day, recipe: recipe, servings: servings, meal_type: "lunch")
    end
  end

  def body_for(kind)
    case kind
    when "meal" then { kind: kind, name: "M", recipes: [ { recipe_id: oats.id } ] }
    when "nutrition_day" then { kind: kind, name: "D", recipes: [ { recipe_id: oats.id, meal_type: "lunch" } ] }
    else { kind: kind, name: "W", slots: [ { child_block_id: day_block.id, day_offset: 0 } ] }
    end
  end

  describe "permission matrix: create (edit_library; publishing needs publish_library)" do
    expected = {
      owner: { draft: 201, published: 201 },
      coach: { draft: 201, published: 201 },
      assistant: { draft: 201, published: 403 },
      outsider: { draft: 404, published: 404 },
      athlete: { draft: 404, published: 404 }
    }

    Block::NUTRITION_KINDS.each do |kind|
      expected.each do |role, by_status|
        by_status.each do |status, code|
          it "#{role} creating a #{status} #{kind} → #{code}" do
            body = body_for(kind).merge(status: status.to_s)
            before = Block.count

            post path, params: body, headers: headers(public_send(role)), as: :json

            expect(response.status).to eq(code), response.body
            if code == 201
              expect(json).to include("kind" => kind, "status" => status.to_s)
              expect(Block.count).to eq(before + 1)
            else
              expect(Block.count).to eq(before)
            end
          end
        end
      end
    end
  end

  describe "permission matrix: update and delete a nutrition day" do
    # update = edit_library (assistant drafts only); delete =
    # publish_library (owner all, coach own).
    {
      owner: { update_published: 200, update_draft: 200, destroy: 204 },
      coach: { update_published: 200, update_draft: 200, destroy: 204 },
      other_coach: { update_published: 200, update_draft: 200, destroy: 403 },
      assistant: { update_published: 403, update_draft: 200, destroy: 403 },
      outsider: { update_published: 404, update_draft: 404, destroy: 404 }
    }.each do |role, expected|
      expected.each do |action, code|
        it "#{role} #{action} → #{code}" do
          day = day_block(status: action == :update_draft ? "draft" : "published")
          user = public_send(role)

          if action == :destroy
            delete "#{path}/#{day.id}", headers: headers(user)
          else
            patch "#{path}/#{day.id}", params: { recipes: [ { recipe_id: rice.id, meal_type: "dinner" } ] },
                                       headers: headers(user), as: :json
          end

          expect(response.status).to eq(code), response.body
          case code
          when 204 then expect(BlockRecipe.where(block_id: day.id)).to be_empty
          when 200 then expect(day.block_recipes.reload.map(&:recipe_id)).to eq([ rice.id ])
          else expect(day.block_recipes.reload.map(&:recipe_id)).to eq([ oats.id ])
          end
        end
      end
    end
  end

  describe "users who are not members" do
    let(:client) { create(:coach_client, :active, organization: organization, coach: coach).client }
    let(:day) { day_block }

    %i[athlete client outsider].each do |who|
      it "#{who}: show, scale, duplicate, from_plan_day and index → 404" do
        user = public_send(who)

        get "#{path}/#{day.id}", headers: headers(user)
        expect(response).to have_http_status(:not_found)
        post "#{path}/#{day.id}/scale", params: { target_kcal: 2000 }, headers: headers(user), as: :json
        expect(response).to have_http_status(:not_found)
        post "#{path}/#{day.id}/scale", params: { target_kcal: 2000, in_place: true }, headers: headers(user), as: :json
        expect(response).to have_http_status(:not_found)
        post "#{path}/#{day.id}/duplicate", headers: headers(user)
        expect(response).to have_http_status(:not_found)
        post "#{path}/from_plan_day", params: { nutrition_plan_id: create(:nutrition_plan, user: client).id, day: 1, name: "X" },
                                      headers: headers(user), as: :json
        expect(response).to have_http_status(:not_found)
        get path, headers: headers(user)
        expect(response).to have_http_status(:not_found)
        expect(day.reload).to have_attributes(version: 1)
        expect(Block.where.not(copied_from_id: nil)).to be_empty
      end
    end
  end

  describe "malformed bodies are 422, never 500, and save nothing" do
    it "on create" do
      [
        [ "x" ],
        [ { recipe_id: nil, meal_type: "lunch" } ],
        [ { recipe_id: "not-a-uuid", meal_type: "lunch" } ],
        [ { recipe_id: 42, meal_type: "lunch" } ],
        [ { recipe_id: { id: "x" }, meal_type: "lunch" } ],
        [ { recipe_id: "OATS", meal_type: "lunch", servings: "abc" } ],
        [ { recipe_id: "OATS", meal_type: "lunch", servings: 50.5 } ],
        [ { recipe_id: "OATS", meal_type: "lunch", servings: -1 } ],
        [ { recipe_id: "OATS", meal_type: "brunch" } ],
        [ { recipe_id: "OATS", meal_type: "lunch", time: "24:00" } ],
        [ { recipe_id: "OATS", meal_type: "lunch", notes: "x" * 1001 } ],
        { recipe_id: "OATS", meal_type: "lunch" },
        nil
      ].each do |recipes|
        recipes = JSON.parse(recipes.to_json.gsub("OATS", oats.id))
        post path, params: { kind: "nutrition_day", name: "D", recipes: recipes }, headers: headers(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), recipes.inspect
        expect(json["error"]).to be_present
        expect(json["error"]).not_to match(/translation missing/i)
      end
      expect(Block.count).to eq(0)
      expect(BlockRecipe.count).to eq(0)
    end

    it "on scale" do
      day = day_block(status: "published", servings: 2.0)
      [
        { target_kcal: nil }, { target_kcal: 2000.5 }, { target_kcal: true }, { target_kcal: [ 2000 ] },
        { target_kcal: { kcal: 2000 } }, { target_kcal: "" }, { target_kcal: 99 }, { target_kcal: 10_001 },
        { target_kcal: 2000, in_place: true, version: "abc" }
      ].each do |body|
        post "#{path}/#{day.id}/scale", params: body, headers: headers(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), body.inspect
        expect(json["error"]).to be_present
      end
      expect(day.reload).to have_attributes(version: 1)
      expect(day.block_recipes.map(&:servings)).to eq([ 2.0 ])
      expect(Block.where.not(copied_from_id: nil)).to be_empty
    end

    it "on scale above 50 servings per row: 422 and the original untouched, in place or as a copy" do
      tiny = create(:recipe, kcal: 100)
      day = day_block(recipe: tiny, servings: 1.0)

      [ { target_kcal: 6000 }, { target_kcal: 6000, in_place: true } ].each do |body|
        post "#{path}/#{day.id}/scale", params: body, headers: headers(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), body.inspect
        expect(json["error"]).to be_present
      end
      expect(day.reload).to have_attributes(version: 1)
      expect(day.block_recipes.map(&:servings)).to eq([ 1.0 ])
      expect(Block.count).to eq(1)
    end

    it "on from_plan_day" do
      client = create(:profile).user
      create(:coach_client, :active, organization: organization, coach: coach, client: client)
      plan = create(:nutrition_plan, user: client)
      create(:meal, nutrition_plan: plan, day: 2, type: "lunch", recipe: oats)

      [ { day: "abc" }, { day: nil }, { day: 2.5 }, { day: [ 2 ] }, { day: 0 }, { day: 8 } ].each do |extra|
        post "#{path}/from_plan_day", params: { nutrition_plan_id: plan.id, name: "D" }.merge(extra),
                                      headers: headers(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), extra.inspect
        expect(json["error"]).to be_present
      end

      post "#{path}/from_plan_day", params: { nutrition_plan_id: "not-a-uuid", day: 2, name: "D" },
                                    headers: headers(coach), as: :json
      expect(response).to have_http_status(:not_found)
      post "#{path}/from_plan_day", params: { day: 2, name: "D" }, headers: headers(coach), as: :json
      expect(response).to have_http_status(:not_found)
      expect(Block.count).to eq(0)

      post "#{path}/from_plan_day", params: { nutrition_plan_id: plan.id.upcase, day: "2", name: "D" },
                                    headers: headers(coach), as: :json
      expect(response).to have_http_status(:created)
    end
  end

  describe "scale options" do
    let(:day) { day_block(status: "published", servings: 2.0) }

    it "reads `in_place` as a boolean, also sent as a string" do
      post "#{path}/#{day.id}/scale", params: { target_kcal: "450", in_place: "true" }, headers: headers(coach), as: :json
      expect(response).to have_http_status(:ok)
      expect(json).to include("id" => day.id, "version" => 2)
      expect(json["recipes"].pluck("servings")).to eq([ 1.0 ])

      post "#{path}/#{day.id}/scale", params: { target_kcal: 900, in_place: "false" }, headers: headers(coach), as: :json
      expect(response).to have_http_status(:created)
      expect(json).to include("copied_from_id" => day.id, "status" => "draft")
      expect(day.reload.version).to eq(2)
    end

    it "lets an assistant scale a published day as a draft copy (create) but not in place (update)" do
      post "#{path}/#{day.id}/scale", params: { target_kcal: 450, in_place: true }, headers: headers(assistant), as: :json
      expect(response).to have_http_status(:forbidden)
      expect(day.reload).to have_attributes(version: 1)

      post "#{path}/#{day.id}/scale", params: { target_kcal: 450 }, headers: headers(assistant), as: :json
      expect(response).to have_http_status(:created)
      expect(json).to include("status" => "draft", "created_by_id" => assistant.id, "copied_from_id" => day.id)
    end

    it "scales a meal block too" do
      meal = create(:block, :meal, organization: organization)
      create(:block_recipe, block: meal, recipe: oats, meal_type: nil)

      post "#{path}/#{meal.id}/scale", params: { target_kcal: 900 }, headers: headers(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json).to include("kind" => "meal")
      expect(json["nutrition"]["totals"]["kcal"]).to eq(900)
    end
  end

  describe "recipe rows on update" do
    it "empties a day with `recipes: []`: zero totals, no diet tags" do
      day = day_block

      patch "#{path}/#{day.id}", params: { recipes: [] }, headers: headers(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(json).to include("items_count" => 0, "recipes" => [], "meals" => [], "version" => 2)
      expect(json["nutrition"]).to include("complete" => true, "diet_tags" => [], "allergens" => [])
      expect(json["nutrition"]["totals"]).to eq("kcal" => 0, "protein" => 0.0, "carbs" => 0.0, "fat" => 0.0, "fiber_g" => 0.0)
    end

    it "keeps the rows when `recipes` isn't sent" do
      day = day_block

      patch "#{path}/#{day.id}", params: { name: "Otro" }, headers: headers(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(json["recipes"].map { |row| row.dig("recipe", "id") }).to eq([ oats.id ])
    end

    it "refuses another organization's private recipe or a global draft, keeping the stored rows" do
      day = day_block
      foreign = create(:recipe, :private_item, organization: create(:organization))

      [ foreign, create(:recipe, :draft) ].each do |recipe|
        patch "#{path}/#{day.id}", params: { version: 1, recipes: [ { recipe_id: recipe.id, meal_type: "lunch" } ] },
                                   headers: headers(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(json["error"]).to include(I18n.t("activerecord.errors.models.block.attributes.recipes.outside_library"))
      end
      expect(day.reload).to have_attributes(version: 1)
      expect(day.block_recipes.map(&:recipe_id)).to eq([ oats.id ])
    end

    it "refuses exercises on a nutrition block, recipes on a training block and a kind change" do
      day = day_block
      session = create(:block, organization: organization)

      [ [ day, { exercises: [] } ], [ day, { kind: "meal" } ], [ day, { session_type: "long_run", sport: "trail" } ],
        [ session, { recipes: [] } ] ].each do |block, body|
        patch "#{path}/#{block.id}", params: body, headers: headers(coach), as: :json

        expect(response).to have_http_status(:unprocessable_content), body.inspect
      end
      expect(day.reload).to have_attributes(version: 1, kind: "nutrition_day")
    end

    it "accepts recipe ids in any letter case" do
      body = { kind: "nutrition_day", name: "D", recipes: [ { recipe_id: oats.id.upcase, meal_type: "lunch" } ] }

      post path, params: body, headers: headers(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json["recipes"].map { |row| row.dig("recipe", "id") }).to eq([ oats.id ])

      get path, params: { recipe_id: oats.id.upcase }, headers: headers(coach)
      expect(json.pluck("id")).to eq([ BlockRecipe.last.block_id ])
    end

    it "uses the organization's own private recipes" do
      own = create(:recipe, :private_item, organization: organization, kcal: 300)

      post path, params: { kind: "meal", name: "M", recipes: [ { recipe_id: own.id } ] }, headers: headers(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json["nutrition"]["totals"]["kcal"]).to eq(300)
    end
  end

  describe "nutrition summary" do
    it "marks a block with a recipe without kcal as incomplete, counting it as 0" do
      own = create(:recipe, :private_item, organization: organization, kcal: nil, protein: 10)

      post path, params: { kind: "meal", name: "M", recipes: [ { recipe_id: own.id }, { recipe_id: oats.id } ] },
                 headers: headers(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json["nutrition"]).to include("complete" => false)
      expect(json["nutrition"]["totals"]).to include("kcal" => 450, "protein" => 28.0)
      expect(json["recipes"].first["totals"]).to include("kcal" => 0, "protein" => 10.0)
    end

    it "computes totals on read: a private recipe's new macros show in the block" do
      own = create(:recipe, :private_item, organization: organization, kcal: 300)
      day = day_block(recipe: own, servings: 2.0)
      own.update!(kcal: 350)

      get "#{path}/#{day.id}", headers: headers(assistant)

      expect(json["nutrition"]["totals"]["kcal"]).to eq(700)
    end

    it "gives a week the intersection of its days' diet tags and the union of their allergens" do
      nuts = create(:food, allergens: %w[frutos_secos])
      milk = create(:food, allergens: %w[lactosa])
      create(:recipe_food, recipe: oats, food: nuts)
      create(:recipe_food, recipe: rice, food: milk)
      vegan_day = day_block(recipe: oats)
      vegetarian_day = day_block(recipe: rice, servings: 2.0)

      post path, params: { kind: "nutrition_week", name: "W",
                           slots: [ { child_block_id: vegan_day.id, day_offset: 0 },
                                    { child_block_id: vegetarian_day.id, day_offset: 1 },
                                    { child_block_id: vegan_day.id, day_offset: 4 } ] },
                 headers: headers(coach), as: :json

      expect(response).to have_http_status(:created)
      expect(json["nutrition"]).to include("diet_tags" => %w[vegetarian], "allergens" => %w[frutos_secos lactosa],
                                           "days_count" => 3, "complete" => true)
      # A day used twice counts twice: 450 + 960 + 450.
      expect(json["nutrition"]["totals"]["kcal"]).to eq(1860)
      expect(json["nutrition"]["daily_average"]["kcal"]).to eq(620)
      expect(json["slots"].map { |slot| slot.dig("child", "nutrition", "diet_tags") })
        .to eq([ %w[vegetarian vegan], %w[vegetarian], %w[vegetarian vegan] ])

      get path, params: { kind: "nutrition_week" }, headers: headers(coach)
      expect(json.sole["nutrition"]).to include("days_count" => 3, "daily_average" => a_hash_including("kcal" => 620))
    end

    it "keeps meal and day summaries free of week fields" do
      day_block

      get path, params: { kind: "meal,nutrition_day" }, headers: headers(coach)

      expect(json.sole["nutrition"]).to include("daily_average" => nil, "days_count" => nil)
    end

    it "moves a week's day to another offset on update (one day per offset)" do
      monday = day_block
      tuesday = day_block(recipe: rice)
      week = create(:block, :nutrition_week, organization: organization, created_by: coach)
      create(:block_slot, parent_block: week, child_block: monday, day_offset: 0)
      create(:block_slot, parent_block: week, child_block: tuesday, day_offset: 1)

      patch "#{path}/#{week.id}", params: { slots: [ { child_block_id: tuesday.id, day_offset: 0 },
                                                     { child_block_id: monday.id, day_offset: 1 } ] },
                                  headers: headers(coach), as: :json

      expect(response).to have_http_status(:ok)
      expect(json["slots"].map { |slot| [ slot["day_offset"], slot.dig("child", "id") ] })
        .to eq([ [ 0, tuesday.id ], [ 1, monday.id ] ])
    end
  end

  describe "duplicate and schedule" do
    it "duplicates a nutrition week shallowly, keeping its summary" do
      day = day_block
      week = create(:block, :nutrition_week, :published, organization: organization)
      create(:block_slot, parent_block: week, child_block: day, day_offset: 2)

      post "#{path}/#{week.id}/duplicate", headers: headers(assistant)

      expect(response).to have_http_status(:created)
      expect(json).to include("status" => "draft", "copied_from_id" => week.id)
      expect(json["slots"].map { |slot| slot.dig("child", "id") }).to eq([ day.id ])
      expect(json["nutrition"]["totals"]["kcal"]).to eq(450)
      expect(BlockRecipe.count).to eq(1)
    end

    it "is 422 for the schedule of a meal and a nutrition week too" do
      [ create(:block, :meal, organization: organization), create(:block, :nutrition_week, organization: organization) ]
        .each do |block|
        get "#{path}/#{block.id}/schedule", headers: headers(assistant)

        expect(response).to have_http_status(:unprocessable_content)
        expect(json["error"]).to eq(I18n.t("errors.blocks.not_supported"))
      end
    end
  end

  describe "from_plan_day reach" do
    let(:client) { create(:profile).user }
    let(:plan) { create(:nutrition_plan, user: client) }

    before { create(:meal, nutrition_plan: plan, day: 1, type: "lunch", recipe: oats) }

    def save_day(user)
      post "#{path}/from_plan_day", params: { nutrition_plan_id: plan.id, day: 1, name: "D" }, headers: headers(user),
                                    as: :json
    end

    it "is 404 for a client of another organization, even for the owner" do
      create(:coach_client, :active, organization: create(:organization), client: client)

      save_day(owner)

      expect(response).to have_http_status(:not_found)
    end

    it "is 422 when a plan meal has no type (a day row needs one), not 500" do
      create(:coach_client, :active, organization: organization, coach: coach, client: client)
      create(:meal, nutrition_plan: plan, day: 1, type: nil, recipe: rice)

      save_day(coach)

      expect(response).to have_http_status(:unprocessable_content)
      expect(json["error"]).to include(I18n.t("activerecord.errors.models.block_recipe.attributes.meal_type.required_in_day"))
      expect(Block.count).to eq(0)
    end
  end
end
