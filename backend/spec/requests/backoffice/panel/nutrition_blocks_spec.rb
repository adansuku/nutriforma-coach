# frozen_string_literal: true

require "rails_helper"

# Coach panel nutrition blocks (NUTRI-052): the Dieta tabs of the list, the
# meal / day / week editors (one form → Blocks::SaveBlock, target included),
# 409 / 422 keeping the draft, the live totals (nutrition_preview, Turbo
# Stream) and «escalar a objetivo» (Blocks::ScaleBlock). The editor page and
# the preview render Blocks::DraftNutrition, so their totals must equal what
# the API returns for the saved block (Blocks::NutritionQuery / BlockSerializer).
RSpec.describe "Coach panel nutrition blocks", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { member(:owner) }
  let(:coach) { member(:coach) }
  let(:assistant) { member(:assistant) }
  let(:oats) do
    create(:recipe, name: "Avena con frutos rojos", kcal: 380, protein: 14, carbs: 60, fat: 9, fiber_g: 8,
                    tags: %w[breakfast vegetarian])
  end
  let(:chicken) do
    create(:recipe, name: "Pollo con arroz", kcal: 620, protein: 45.5, carbs: 70, fat: 15, fiber_g: 4, tags: %w[lunch])
  end
  let(:foreign) { create(:recipe, :private_item, organization: create(:organization), name: "Receta ajena") }

  def member(role)
    create(:membership, organization: organization, role: role.to_s).user
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def totals_panel(doc = page)
    doc.at_css("#nutrition-totals")
  end

  def totals_of(doc = page)
    JSON.parse(totals_panel(doc)["data-totals"])
  end

  # The <template> of a <turbo-stream target=…> as a document.
  def stream(target)
    html = response.body[%r{<turbo-stream action="\w+" target="#{Regexp.escape(target)}"><template>(.*?)</template></turbo-stream>}m, 1]
    html && Nokogiri::HTML(html)
  end

  def api_totals(block)
    nutrition = Blocks::NutritionQuery.call([ block ])
    BlockSerializer.summary(block, items_count: 0, nutrition: nutrition[block.id])[:nutrition][:totals].stringify_keys
  end

  def day_form(name: "Día tipo", target: { kcal: "2000", protein: "", carbs: "", fat: "" }, recipes: nil)
    recipes ||= [
      { key: "a", recipe_id: oats.id, servings: "1", meal_type: "breakfast", time: "08:00", notes: "" },
      { key: "b", recipe_id: chicken.id, servings: "1.5", meal_type: "lunch", time: "14:00", notes: "Sin sal" }
    ]
    { kind: "nutrition_day", name: name, tags: "volumen", description: "", recipes: recipes, target: target }
  end

  def nutrition_block(kind, name, by: coach, status: "draft", rows: [], target: nil)
    create(:block, kind.to_sym, organization: organization, name: name, created_by: by, status: status, target: target).tap do |block|
      rows.each_with_index do |(recipe, servings, meal_type), index|
        create(:block_recipe, block: block, recipe: recipe, servings: servings, meal_type: meal_type, position: index)
      end
    end
  end

  describe "acceptance: a day built from library recipes in one POST" do
    it "saves it, and the editor page and the preview show the API's totals" do
      sign_in_coach(coach)
      expect { post "/admin/panel/blocks", params: { block: day_form } }.to change(Block, :count).by(1)

      block = Block.order(:created_at).last
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(block).to have_attributes(kind: "nutrition_day", name: "Día tipo", target: { "kcal" => 2000 })
      rows = block.block_recipes.order(:position)
      expect(rows.map { |row| [ row.recipe_id, row.servings.to_f, row.meal_type, row.time, row.notes ] })
        .to eq([ [ oats.id, 1.0, "breakfast", "08:00", nil ], [ chicken.id, 1.5, "lunch", "14:00", "Sin sal" ] ])

      expected = api_totals(block)
      expect(expected["kcal"]).to eq(380 + 930)

      get "/admin/panel/blocks/#{block.id}/edit"
      expect(response).to have_http_status(:ok)
      expect(totals_of).to eq(expected)
      expect(page.at_css("##{"nutrition-row-#{rows.last.id}"}").text).to include("930 kcal")
      expect(page.at_css("#nutrition-meal-lunch").text).to include("930 kcal")

      post "/admin/panel/blocks/nutrition_preview", params: { block: day_form }, as: :turbo_stream
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(totals_of(stream("nutrition-totals"))).to eq(expected)
      expect(stream("nutrition-row-b").text).to include("930 kcal")
      expect(stream("nutrition-meal-breakfast").text).to include("380 kcal")
      expect(stream("nutrition-meal-dinner").text).to include("—")
    end
  end

  describe "GET /admin/panel/blocks (Dieta tabs)" do
    let!(:day) { nutrition_block(:nutrition_day, "Día 2000", rows: [ [ oats, 2, "breakfast" ], [ chicken, 1, "lunch" ] ]) }

    before do
      create(:recipe_food, recipe: chicken, food: create(:food, allergens: %w[gluten]))
      create(:block, :nutrition_day, name: "Día ajeno")
    end

    it "shows the two tab groups" do
      sign_in_coach(coach)
      get "/admin/panel/blocks"

      tabs = page.css("nav a").map { |link| link.text.squish }
      expect(tabs).to include("Sesiones", "Semanas", "Programas", "Comidas", "Días")
      expect(page.text).to include(I18n.t("backoffice.panel.blocks.tab_groups.training"),
                                   I18n.t("backoffice.panel.blocks.tab_groups.nutrition"))
      expect(page.at_css("a[href='/admin/panel/blocks?kind=nutrition_day']")).to be_present
    end

    it "lists the organization's days with kcal, macros, recipes count and diet / allergen chips" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "nutrition_day" }

      expect(response).to have_http_status(:ok)
      row = page.at_css("li#block_#{day.id}")
      expect(row.text.squish).to include("1.380 kcal", "P 73,5 g", I18n.t("backoffice.panel.blocks.list.items.nutrition_day", count: 2))
      expect(row.css(".library-tag-allergen").map(&:text)).to eq([ I18n.t("backoffice.panel.common.values.allergy.gluten") ])
      expect(response.body).not_to include("Día ajeno")
      expect(page.at_css("a[href='/admin/panel/blocks/new?kind=nutrition_day']").text).to include("Nuevo día")
    end

    it "shows a week's daily average" do
      week = create(:block, :nutrition_week, organization: organization, name: "Semana dieta", created_by: coach)
      create(:block_slot, parent_block: week, child_block: day, day_offset: 0)
      create(:block_slot, parent_block: week, child_block: day, day_offset: 1)
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "nutrition_week" }

      expect(page.at_css("li#block_#{week.id}").text.squish).to include("1.380 kcal media/día", "2 días")
    end

    it "shows the empty state of a kind without blocks" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: "meal" }

      expect(page.text).to include(I18n.t("backoffice.panel.blocks.empty.meal.title"))
    end
  end

  describe "GET /admin/panel/blocks/new" do
    it "opens the day editor with four franjas, the totals panel, target inputs and the preview wiring" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "nutrition_day" }

      expect(response).to have_http_status(:ok)
      form = page.at_css("form#block-editor")
      expect(form["data-controller"]).to eq("block-editor nutrition-preview")
      expect(form["data-nutrition-preview-url-value"]).to eq("/admin/panel/blocks/nutrition_preview")
      expect(form["data-block-editor-kind-value"]).to eq("nutrition_day")
      expect(page.css("[data-franja]").map { |section| section["data-franja"] }).to eq(Meal::TYPES)
      expect(page.css("input[name^='block[target]']").map { |input| input["name"] })
        .to eq(%w[kcal protein carbs fat].map { |key| "block[target][#{key}]" })
      expect(totals_of).to eq({ "kcal" => 0, "protein" => 0.0, "carbs" => 0.0, "fat" => 0.0, "fiber_g" => 0.0 })
      expect(page.at_css("[aria-live=polite] #nutrition-totals")).to be_present
      expect(page.at_css("form#block-scale")).to be_nil
    end

    it "opens the meal editor with the franja select and the recipe picker" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "meal" }

      expect(page.at_css("select[data-block-editor-target=mealFranja]")).to be_present
      expect(page.at_css("turbo-frame#block_picker_results")["src"]).to eq("/admin/panel/blocks/picker/recipes")
    end

    it "opens the week editor with seven days and the saved days picker" do
      sign_in_coach(coach)
      get "/admin/panel/blocks/new", params: { kind: "nutrition_week" }

      expect(page.css("[data-block-editor-target=day]").size).to eq(7)
      expect(page.at_css("turbo-frame#block_picker_results")["src"]).to include("parent_kind=nutrition_week")
    end
  end

  describe "GET /admin/panel/blocks/:id/edit" do
    it "renders stored rows in their franja with time, servings and the deviation from the target" do
      day = nutrition_block(:nutrition_day, "Día", rows: [ [ chicken, 1.5, "lunch" ] ], target: { "kcal" => 1000 })
      day.block_recipes.first.update!(time: "14:30")
      sign_in_coach(coach)
      get "/admin/panel/blocks/#{day.id}/edit"

      lunch = page.at_css("ol[data-meal-type=lunch]")
      expect(lunch.css("li[data-row]").size).to eq(1)
      expect(lunch.at_css("input[name='block[recipes][][servings]']")["value"]).to eq("1.5")
      expect(page.at_css("input[data-franja-time=lunch]")["value"]).to eq("14:30")
      expect(page.at_css("input[name='block[target][kcal]']")["value"]).to eq("1000")
      deviation = page.at_css(".nutrition-deviation-warn")
      expect(deviation.text.squish).to include("930 de 1.000 kcal", "\u22127 %", I18n.t("backoffice.panel.blocks.nutrition.deviation.levels.warn"))
      expect(JSON.parse(totals_panel["data-deviation"])["kcal"]).to include("level" => "warn", "diff" => -70)
      expect(page.at_css("form#block-scale input[name=version]")["value"]).to eq(day.version.to_s)
    end

    it "marks the totals incomplete when a recipe has no kcal" do
      day = nutrition_block(:nutrition_day, "Día", rows: [ [ create(:recipe, kcal: nil), 1, "lunch" ] ])
      sign_in_coach(coach)
      get "/admin/panel/blocks/#{day.id}/edit"

      expect(totals_panel["data-complete"]).to eq("false")
      expect(totals_panel.text).to include(I18n.t("backoffice.panel.blocks.nutrition.incomplete"))
    end

    it "is a 404 for another organization's nutrition block" do
      sign_in_coach(owner)
      get "/admin/panel/blocks/#{create(:block, :nutrition_day).id}/edit"

      expect(response).to have_http_status(:not_found)
    end

    it "shows a saved meal's totals and per-row kcal equal to the API's" do
      meal = nutrition_block(:meal, "Comida", rows: [ [ chicken, 1.25, nil ], [ oats, 0.5, nil ] ])
      sign_in_coach(coach)
      get "/admin/panel/blocks/#{meal.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(totals_of).to eq(api_totals(meal))
      expect(totals_of["kcal"]).to eq(965)
      first_row = meal.block_recipes.order(:position).first
      expect(page.at_css("#nutrition-row-#{first_row.id}").text).to include("775 kcal")
    end
  end

  describe "POST /admin/panel/blocks (meal / week)" do
    it "creates a meal with its franja on every row and no target" do
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: { kind: "meal", name: "Desayuno de avena", recipes: [
        { key: "x", recipe_id: oats.id, servings: "0.75", meal_type: "breakfast", time: "", notes: "" }
      ], target: { kcal: "", protein: "", carbs: "", fat: "" } } }

      meal = Block.find_by!(name: "Desayuno de avena")
      expect(meal).to have_attributes(kind: "meal", target: nil, status: "draft")
      expect(meal.block_recipes.map { |row| [ row.servings.to_f, row.meal_type, row.time ] }).to eq([ [ 0.75, "breakfast", nil ] ])
    end

    it "creates a week with one saved day per weekday" do
      day = nutrition_block(:nutrition_day, "Día", rows: [ [ oats, 1, "breakfast" ] ])
      sign_in_coach(coach)
      post "/admin/panel/blocks", params: { block: { kind: "nutrition_week", name: "Semana", target: { kcal: "400" },
                                                     slots: [ { child_block_id: day.id, day_offset: 0 },
                                                              { child_block_id: day.id, day_offset: 4 } ] } }

      week = Block.find_by!(name: "Semana")
      expect(week.slots.order(:day_offset).map { |slot| [ slot.child_block_id, slot.day_offset ] }).to eq([ [ day.id, 0 ], [ day.id, 4 ] ])
      get "/admin/panel/blocks/#{week.id}/edit"
      expect(totals_of).to eq(api_totals(week))
      expect(JSON.parse(totals_panel["data-daily-average"])["kcal"]).to eq(380)
      expect(page.at_css("#nutrition-day-4").text).to include("380 kcal")
      expect(page.at_css("#nutrition-day-1").text).to include("—")
      expect(page.at_css("ol[data-day='4'] input[name='block[slots][][child_block_id]']")["value"]).to eq(day.id)
      expect(page.at_css("form#block-scale")).to be_nil
    end

    it "is a 422 for a week holding a meal or two days on one weekday, keeping the valid slots" do
      day = nutrition_block(:nutrition_day, "Día", rows: [ [ oats, 1, "breakfast" ] ])
      meal = nutrition_block(:meal, "Comida suelta")
      sign_in_coach(coach)
      [ [ { child_block_id: meal.id, day_offset: 0 } ],
        [ { child_block_id: day.id, day_offset: 2 }, { child_block_id: day.id, day_offset: 2 } ] ].each do |slots|
        expect do
          post "/admin/panel/blocks", params: { block: { kind: "nutrition_week", name: "Semana", slots: slots } }
        end.not_to change(Block, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(page.at_css("#block-errors")).to be_present
      end
      expect(page.css("ol[data-day='2'] li[data-row]").size).to eq(2)
    end

    it "is a 422 with the submitted rows kept for a recipe out of the library or invalid servings" do
      sign_in_coach(coach)
      expect do
        post "/admin/panel/blocks", params: { block: day_form(recipes: [
          { key: "a", recipe_id: oats.id, servings: "0", meal_type: "breakfast" },
          { key: "z", recipe_id: foreign.id, servings: "1", meal_type: "lunch" }
        ]) }
      end.not_to change(Block, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors")).to be_present
      expect(page.css("li[data-recipe-row] input[name='block[recipes][][recipe_id]']").pluck("value")).to eq([ oats.id ])
      expect(page.at_css("li[data-recipe-row] input[name='block[recipes][][servings]']")["value"]).to eq("0")
      expect(page.at_css("input[name='block[name]']")["value"]).to eq("Día tipo")
      expect(page.at_css("input[name='block[target][kcal]']")["value"]).to eq("2000")
      expect(response.body).not_to include("Receta ajena")
    end

    it "is a 422 for an invalid target, with the target's message" do
      sign_in_coach(coach)
      expect do
        post "/admin/panel/blocks", params: { block: day_form(target: { kcal: "50" }) }
      end.not_to change(Block, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#block-errors").text)
        .to include(I18n.t("activerecord.errors.models.block.attributes.target.kcal_out_of_range", min: 100, max: 10_000))
      expect(page.css("li[data-recipe-row]").size).to eq(2)
    end
  end

  describe "PATCH /admin/panel/blocks/:id" do
    let!(:day) { nutrition_block(:nutrition_day, "Día", rows: [ [ oats, 1, "breakfast" ] ], target: { "kcal" => 2000 }) }

    it "replaces the rows and the target" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{day.id}", params: { block: day_form(name: "Día B", target: { kcal: "1800", protein: "120" })
                                                                .except(:kind).merge(version: day.version) }

      expect(response).to redirect_to("/admin/panel/blocks/#{day.id}/edit")
      day.reload
      expect(day).to have_attributes(name: "Día B", target: { "kcal" => 1800, "protein" => 120.0 }, version: 2)
      expect(day.block_recipes.order(:position).map(&:recipe_id)).to eq([ oats.id, chicken.id ])
    end

    it "clears the target when its inputs are blank" do
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{day.id}", params: { block: day_form(target: { kcal: "", protein: "" }).except(:kind).merge(version: day.version) }

      expect(day.reload.target).to be_nil
    end

    it "is a 409 on a stale version, keeping the submitted rows and the stale banner" do
      day.update!(version: 3)
      sign_in_coach(coach)
      patch "/admin/panel/blocks/#{day.id}", params: { block: day_form.except(:kind).merge(version: 2) }

      expect(response).to have_http_status(:conflict)
      expect(page.at_css("#block-stale")).to be_present
      expect(page.css("li[data-recipe-row]").size).to eq(2)
      expect(totals_of["kcal"]).to eq(1310)
      expect(day.reload.block_recipes.count).to eq(1)
    end

    it "lets an assistant save a draft but not publish it" do
      sign_in_coach(assistant)
      patch "/admin/panel/blocks/#{day.id}", params: { block: day_form.except(:kind).merge(version: day.version, status: "published") }

      expect(response).to have_http_status(:forbidden)
      expect(day.reload.status).to eq("draft")
    end
  end

  describe "permissions" do
    it "shows an assistant no status select and no delete button" do
      day = nutrition_block(:nutrition_day, "Día", by: coach)
      sign_in_coach(assistant)
      get "/admin/panel/blocks/#{day.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("select#block-status")).to be_nil
      expect(page.at_css("form[action='/admin/panel/blocks/#{day.id}'] input[name=_method][value=delete]")).to be_nil
      delete "/admin/panel/blocks/#{day.id}"
      expect(response).to have_http_status(:forbidden)
    end

    it "forbids an assistant to create a published meal" do
      sign_in_coach(assistant)
      expect do
        post "/admin/panel/blocks", params: { block: { kind: "meal", name: "Publicada", status: "published" } }
      end.not_to change(Block, :count)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "POST /admin/panel/blocks/nutrition_preview" do
    it "answers a meal's totals and each row's kcal by key, ignoring recipes out of the library" do
      sign_in_coach(assistant)
      post "/admin/panel/blocks/nutrition_preview", params: { block: { kind: "meal", recipes: [
        { key: "n1", recipe_id: chicken.id, servings: "2" },
        { key: "n2", recipe_id: foreign.id, servings: "1" },
        { key: "n3", recipe_id: oats.id, servings: "abc" }
      ] } }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      expect(totals_of(stream("nutrition-totals"))["kcal"]).to eq(1240)
      expect(stream("nutrition-row-n1").text).to include("1.240 kcal")
      expect(stream("nutrition-row-n2").text.strip).to eq("—")
      expect(stream("nutrition-row-n3").text.strip).to eq("—")
      expect(stream("nutrition-meal-lunch")).to be_nil
    end

    it "answers a week's daily average, each weekday and the deviation from the target" do
      day = nutrition_block(:nutrition_day, "Día", rows: [ [ oats, 1, "breakfast" ] ])
      other_day = create(:block, :nutrition_day, name: "Día ajeno")
      sign_in_coach(coach)
      post "/admin/panel/blocks/nutrition_preview", params: { block: { kind: "nutrition_week", target: { kcal: "400" }, slots: [
        { child_block_id: day.id, day_offset: 0 }, { child_block_id: day.id, day_offset: 3 },
        { child_block_id: other_day.id, day_offset: 5 }
      ] } }, as: :turbo_stream

      panel = stream("nutrition-totals")
      expect(JSON.parse(panel.at_css("#nutrition-totals")["data-daily-average"])["kcal"]).to eq(380)
      expect(totals_of(panel)["kcal"]).to eq(760)
      expect(JSON.parse(panel.at_css("#nutrition-totals")["data-deviation"])["kcal"]).to include("level" => "ok")
      expect(stream("nutrition-day-3").text).to include("380 kcal")
      expect(stream("nutrition-day-5").text).to include("—")
    end

    it "answers a day's deviation per target key with its level, ignoring a global draft recipe" do
      global_draft = create(:recipe, :draft, name: "Borrador global", kcal: 999, protein: 50, carbs: 50, fat: 50)
      sign_in_coach(coach)
      post "/admin/panel/blocks/nutrition_preview", params: { block: day_form(
        target: { kcal: "1000", protein: "55", carbs: "", fat: "30" },
        recipes: [ { key: "a", recipe_id: oats.id, servings: "1", meal_type: "breakfast" },
                   { key: "b", recipe_id: chicken.id, servings: "1", meal_type: "lunch" },
                   { key: "c", recipe_id: global_draft.id, servings: "1", meal_type: "dinner" } ]
      ) }, as: :turbo_stream

      expect(response).to have_http_status(:ok)
      panel = stream("nutrition-totals")
      expect(totals_of(panel)).to include("kcal" => 1000, "protein" => 59.5, "fat" => 24.0)
      deviation = JSON.parse(panel.at_css("#nutrition-totals")["data-deviation"])
      expect(deviation.keys).to eq(%w[kcal protein fat])
      expect(deviation.transform_values { |entry| entry["level"] }).to eq("kcal" => "ok", "protein" => "warn", "fat" => "off")
      expect(deviation["fat"]).to include("diff" => -6.0, "percent" => -20.0)
      expect(%w[ok warn off].map { |level| panel.css(".nutrition-deviation-#{level}").size }).to eq([ 1, 1, 1 ])
      expect(stream("nutrition-row-c").text.strip).to eq("—")
      expect(stream("nutrition-meal-dinner").text).to include("—")
      expect(response.body).not_to include("Borrador global")
    end

    it "is a 422 for a kind that isn't a nutrition one" do
      sign_in_coach(coach)
      post "/admin/panel/blocks/nutrition_preview", params: { block: { kind: "training_session" } }, as: :turbo_stream

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "requires a session" do
      post "/admin/panel/blocks/nutrition_preview", params: { block: { kind: "meal" } }, as: :turbo_stream

      expect(response).not_to have_http_status(:ok)
    end
  end

  describe "POST /admin/panel/blocks/:id/scale" do
    let!(:day) { nutrition_block(:nutrition_day, "Día", status: "published", rows: [ [ oats, 1, "breakfast" ], [ chicken, 1, "lunch" ] ]) }

    it "scales into a draft copy and opens its editor" do
      sign_in_coach(coach)
      expect { post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000", in_place: "0", version: day.version } }
        .to change(Block, :count).by(1)

      copy = Block.order(:created_at).last
      expect(response).to redirect_to("/admin/panel/blocks/#{copy.id}/edit")
      expect(copy).to have_attributes(name: "Día · 2000 kcal", status: "draft", target: { "kcal" => 2000 })
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.blocks.flash.scaled_copy", name: copy.name, kcal: 2000))
      expect(day.reload.block_recipes.map { |row| row.servings.to_f }).to eq([ 1.0, 1.0 ])
    end

    it "scales in place with the editor's version" do
      sign_in_coach(coach)
      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000", in_place: "1", version: day.version }

      expect(response).to redirect_to("/admin/panel/blocks/#{day.id}/edit")
      expect(day.reload).to have_attributes(version: 2, target: { "kcal" => 2000 })
      expect(day.block_recipes.order(:position).map { |row| row.servings.to_f }).to eq([ 2.0, 2.0 ])
    end

    it "is a 409 in place on a stale version, with the stale banner" do
      sign_in_coach(coach)
      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000", in_place: "1", version: 7 }

      expect(response).to have_http_status(:conflict)
      expect(page.at_css("#block-stale")).to be_present
      expect(day.reload.version).to eq(1)
    end

    it "is a 422 with the service's message for a target out of range or a week" do
      sign_in_coach(coach)
      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "50" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("activerecord.errors.models.block.attributes.base.target_kcal_out_of_range",
                                              min: 100, max: 10_000).split("%").first)
      expect(page.at_css("form#block-editor")).to be_present

      week = create(:block, :nutrition_week, organization: organization, created_by: coach)
      post "/admin/panel/blocks/#{week.id}/scale", params: { target_kcal: "2000" }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "lets an assistant scale into a copy but not in place, and is a 404 across organizations" do
      sign_in_coach(assistant)
      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000", in_place: "1", version: day.version }
      expect(response).to have_http_status(:forbidden)

      expect { post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000" } }.to change(Block, :count).by(1)

      post "/admin/panel/blocks/#{create(:block, :nutrition_day).id}/scale", params: { target_kcal: "2000" }
      expect(response).to have_http_status(:not_found)
    end

    it "gives an assistant's copy of a published day to the assistant as a draft, which they may scale in place" do
      sign_in_coach(assistant)
      # The published day's editor is closed to them (update? → 403): the copy is the only way.
      get "/admin/panel/blocks/#{day.id}/edit"
      expect(response).to have_http_status(:forbidden)

      post "/admin/panel/blocks/#{day.id}/scale", params: { target_kcal: "2000" }
      copy = Block.order(:created_at).last
      expect(copy).to have_attributes(status: "draft", created_by_id: assistant.id, copied_from_id: day.id)

      get "/admin/panel/blocks/#{copy.id}/edit"
      expect(page.css("input[name=in_place][form=block-scale]").pluck("value")).to eq(%w[0 1])
      post "/admin/panel/blocks/#{copy.id}/scale", params: { target_kcal: "1000", in_place: "1", version: copy.version }
      expect(response).to redirect_to("/admin/panel/blocks/#{copy.id}/edit")
      expect(copy.reload).to have_attributes(status: "draft", target: { "kcal" => 1000 }, version: 2)
    end

    it "is a 422 with the service's message for a day without kcal or a training block, changing nothing" do
      empty = nutrition_block(:nutrition_day, "Sin kcal", rows: [ [ create(:recipe, kcal: nil), 1, "lunch" ] ])
      session = create(:block, organization: organization, created_by: coach, name: "Sesión")
      sign_in_coach(coach)

      expect { post "/admin/panel/blocks/#{empty.id}/scale", params: { target_kcal: "2000" } }.not_to change(Block, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include(I18n.t("activerecord.errors.models.block.attributes.recipes.no_kcal"))

      expect { post "/admin/panel/blocks/#{session.id}/scale", params: { target_kcal: "2000" } }.not_to change(Block, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("form#block-editor")["data-block-editor-kind-value"]).to eq("training_session")
    end
  end

  describe "DELETE /admin/panel/blocks/:id" do
    it "keeps a day used in a week and explains why; deletes it once free" do
      day = nutrition_block(:nutrition_day, "Día en uso", rows: [ [ oats, 1, "breakfast" ] ])
      week = create(:block, :nutrition_week, organization: organization, created_by: coach)
      create(:block_slot, parent_block: week, child_block: day, day_offset: 0)
      sign_in_coach(coach)

      expect { delete "/admin/panel/blocks/#{day.id}" }.not_to change(Block, :count)
      expect(response).to redirect_to("/admin/panel/blocks?kind=nutrition_day")
      expect(flash[:alert]).to eq(I18n.t("backoffice.panel.blocks.flash.in_use", name: "Día en uso"))

      week.slots.destroy_all
      expect { delete "/admin/panel/blocks/#{day.id}" }.to change(Block, :count).by(-1)
      expect(BlockRecipe.where(block_id: day.id)).to be_empty
    end
  end
end
