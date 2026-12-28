# frozen_string_literal: true

require "rails_helper"

# Odd or hand-crafted input to the coach panel editors (NUTRI-051): the
# forms are plain HTML, so any shape can reach the controllers. Whatever
# arrives, the answer is a 4xx with the editor (or 400/404), never a 500,
# and nothing is saved.
RSpec.describe "Coach panel editors with malformed input", type: :request do
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:squat) { create(:exercise, name: "Sentadilla") }

  def page
    Nokogiri::HTML(response.body)
  end

  def editor_errors
    page.css("#block-errors li").map { |li| li.text.squish }
  end

  describe "nutrition editors (NUTRI-052)" do
    let(:recipe) { create(:recipe) }

    before { sign_in_coach(coach) }

    it "is a 422 when the recipe rows are a string, an object or a list of strings" do
      [ "oats", { "0" => { recipe_id: recipe.id } }, %w[a b] ].each do |recipes|
        expect do
          post "/admin/panel/blocks", params: { block: { kind: "nutrition_day", name: "Rara", recipes: recipes } }
        end.not_to change(Block, :count)
        expect(response).to have_http_status(:unprocessable_content), "for #{recipes.inspect}"
        expect(page.at_css("form#block-editor")).to be_present
      end
    end

    it "is a 422 for a target that is a string, a list or has unknown keys" do
      [ "2000", %w[2000], { kcal: "2000", sugar: "10" }, { kcal: { x: "1" } } ].each do |target|
        expect do
          post "/admin/panel/blocks", params: { block: { kind: "meal", name: "Rara", target: target } }
        end.not_to change(Block, :count)
        expect(response).to have_http_status(:unprocessable_content), "for #{target.inspect}"
      end
    end

    it "is a 422 for odd servings, franjas and times, never a 500" do
      rows = [ { recipe_id: recipe.id, servings: "Infinity", meal_type: "brunch", time: "25:99" },
               { recipe_id: "not-a-uuid", servings: "1" }, { recipe_id: recipe.id, servings: "51" } ]
      expect do
        post "/admin/panel/blocks", params: { block: { kind: "nutrition_day", name: "Rara", recipes: rows } }
      end.not_to change(Block, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "previews malformed rows, slots and targets without failing" do
      [ { recipes: "x" }, { recipes: [ "x", { recipe_id: [ "a" ], servings: { a: 1 }, key: [ "k" ] } ] },
        { slots: { "0" => "x" } }, { target: "abc" }, { target: { kcal: "1e400" } } ].each do |body|
        post "/admin/panel/blocks/nutrition_preview", params: { block: body.merge(kind: "nutrition_day") }, as: :turbo_stream
        expect(response).to have_http_status(:ok), "for #{body.inspect}"
      end
      post "/admin/panel/blocks/nutrition_preview", params: { block: "meal" }, as: :turbo_stream
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "scales with odd parameters as a 422" do
      day = create(:block, :nutrition_day, organization: organization, created_by: coach)
      create(:block_recipe, block: day, recipe: recipe)
      [ { target_kcal: "abc" }, { target_kcal: [ "1" ] }, { target_kcal: "2000", in_place: "1", version: "x" } ].each do |params|
        post "/admin/panel/blocks/#{day.id}/scale", params: params
        expect(response.status).to be_between(400, 499), "for #{params.inspect}"
      end
    end
  end

  describe "POST /admin/panel/blocks" do
    before { sign_in_coach(coach) }

    it "is a 422 when the body has no block, or the block is not an object" do
      [ {}, { block: "training_session" }, { block: [ "training_session" ] } ].each do |params|
        expect { post "/admin/panel/blocks", params: params }.not_to change(Block, :count)
        expect(response).to have_http_status(:unprocessable_content), "for #{params.inspect}"
        expect(page.at_css("form#block-editor")).to be_present
      end
    end

    it "is a 422 when the exercise rows are a string, an object or a list of strings" do
      [ "squat", { "0" => { exercise_id: squat.id } }, %w[a b] ].each do |exercises|
        expect do
          post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara", exercises: exercises } }
        end.not_to change(Block, :count)
        expect(response).to have_http_status(:unprocessable_content), "for #{exercises.inspect}"
        expect(editor_errors.join(" ")).to include(I18n.t("activerecord.errors.models.block.attributes.exercises.invalid_list"))
      end
    end

    it "is a 422 for an exercise id that isn't a uuid" do
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara",
                                                     exercises: [ { exercise_id: "not-a-uuid", sets: "3" } ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.count).to eq(0)
      expect(page.css("li[data-row]")).to be_empty
    end

    it "is a 422 for a duration, sets or metric that isn't a number, keeping the row on screen" do
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara", exercises: [
        { exercise_id: squat.id, duration: "un rato", sets: "tres", metrics: "rpe" }
      ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.count).to eq(0)
      expect(page.css("li[data-row] input[name='block[exercises][][exercise_id]']").pluck("value")).to eq([ squat.id ])
    end

    it "is a 422 (not a 500) for a duration or metric that parses as Infinity or NaN" do
      %w[Infinity -Infinity NaN 1e400].each do |value|
        expect do
          post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara", exercises: [
            { exercise_id: squat.id, duration: value, duration_unit: "minutes", metrics: { rpe: value } }
          ] } }
        end.not_to change(Block, :count)
        expect(response).to have_http_status(:unprocessable_content), "for #{value}"
        expect(page.css("li[data-row] input[name='block[exercises][][exercise_id]']").pluck("value")).to eq([ squat.id ])
      end
    end

    it "is a 422 for counts and day offsets beyond the integer column" do
      session = create(:block, organization: organization, name: "Fuerza A")

      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara",
                                                     exercises: [ { exercise_id: squat.id, sets: "99999999999",
                                                                    duration: "99999999999" } ] } }
      expect(response).to have_http_status(:unprocessable_content)

      post "/admin/panel/blocks", params: { block: { kind: "training_program", name: "Rara",
                                                     slots: [ { child_block_id: session.id, day_offset: "99999999999" } ] } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.where(name: "Rara")).to be_empty
    end

    it "is a 422 for a nutrition block of the organization sent as a week or program slot, not shown as a row" do
      meal = create(:block, :meal, organization: organization, name: "Desayuno")

      %w[training_week training_program].each do |kind|
        post "/admin/panel/blocks", params: { block: { kind: kind, name: "Rara",
                                                       slots: [ { child_block_id: meal.id, day_offset: "0" } ] } }

        expect(response).to have_http_status(:unprocessable_content), "for #{kind}"
        expect(page.css("li[data-row]")).to be_empty
      end
      expect(Block.where(name: "Rara")).to be_empty
    end

    it "is a 422 for an unknown sport with exercise rows" do
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara", sport: "quidditch",
                                                     exercises: [ { exercise_id: squat.id, sets: "3" } ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.count).to eq(0)
    end

    it "is a 422 when the slots are a string or a day offset isn't a number" do
      session = create(:block, organization: organization, name: "Fuerza A")

      post "/admin/panel/blocks", params: { block: { kind: "training_week", name: "Semana", slots: "x" } }
      expect(response).to have_http_status(:unprocessable_content)

      post "/admin/panel/blocks", params: { block: { kind: "training_week", name: "Semana",
                                                     slots: [ { child_block_id: session.id, day_offset: "lunes" } ] } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.where(kind: "training_week")).to be_empty
    end

    it "ignores tags and attributes sent as lists or objects" do
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Normal", tags: %w[a b],
                                                     description: { x: "y" } } }

      expect(editor_errors).to eq([])
      block = Block.find_by!(name: "Normal")
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(block).to have_attributes(tags: [], description: nil)
    end

    it "is a 422 (not a 500) for an unknown status asked by the owner" do
      sign_in_coach(owner)
      post "/admin/panel/blocks", params: { block: { kind: "training_session", name: "Rara", status: "archived" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(Block.count).to eq(0)
    end
  end

  describe "PATCH /admin/panel/blocks/:id" do
    let(:block) { create(:block, organization: organization, name: "Fuerza A", created_by: coach) }

    before { sign_in_coach(coach) }

    it "is a 422 for a version that isn't an integer, whatever its shape" do
      [ "dos", { x: "1" }, %w[1 2] ].each do |version|
        patch "/admin/panel/blocks/#{block.id}", params: { block: { name: "Otro", version: version } }

        expect(response).to have_http_status(:unprocessable_content), "for #{version.inspect}"
        expect(block.reload).to have_attributes(name: "Fuerza A", version: 1)
      end
    end

    it "treats a block that isn't an object as an empty form, without a 500" do
      patch "/admin/panel/blocks/#{block.id}", params: { block: "x" }

      # The form always carries the whole block, so this is «no changes, no
      # rows»: a valid update of the stored name.
      expect(response.status).to be < 500
      expect(block.reload.name).to eq("Fuerza A")
    end

    it "is a 404 for an id that isn't a uuid" do
      patch "/admin/panel/blocks/not-a-uuid", params: { block: { name: "Otro" } }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /admin/panel/blocks with odd query values" do
    it "falls back to sessions and stringifies the search" do
      sign_in_coach(coach)
      get "/admin/panel/blocks", params: { kind: %w[training_week], q: { x: "y" } }

      expect(response).to have_http_status(:ok)
    end
  end

  describe "pickers with odd query values" do
    before { sign_in_coach(coach) }

    it "answers the exercise picker for a list/object query and sport" do
      squat
      get "/admin/panel/blocks/picker/exercises", params: { q: %w[a b], sport: { x: "y" }, only_sport: "maybe" }

      expect(response).to have_http_status(:ok)
    end

    it "answers the block picker for a list parent_kind and exclude_id, falling back to a week's sessions" do
      create(:block, organization: organization, name: "Fuerza A")
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: %w[training_program], exclude_id: %w[a b] }

      expect(response).to have_http_status(:ok)
      expect(page.css("[data-picker-result]").pluck("data-name")).to eq([ "Fuerza A" ])
    end

    it "answers the block picker for an exclude_id that isn't a uuid" do
      get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_program", exclude_id: "nope" }

      expect(response).to have_http_status(:ok)
    end
  end

  describe "names with markup" do
    let(:payload) { "<img src=x onerror=alert(1)>" }

    it "are escaped in the lists, the editors, the pickers and their row templates" do
      exercise = create(:exercise, :private_item, organization: organization, created_by: coach, name: payload,
                                                  muscle_group: payload)
      session = create(:block, organization: organization, created_by: coach, name: payload, tags: [ payload ],
                               description: payload)
      create(:block_exercise, block: session, exercise: exercise, position: 0, notes: payload, intensity: payload)
      week = create(:block, :week, organization: organization, created_by: coach, name: "Semana")
      create(:block_slot, parent_block: week, child_block: session, day_offset: 0)
      sign_in_coach(coach)

      [ "/admin/panel/library/exercises", "/admin/panel/library/exercises/#{exercise.id}/edit",
        "/admin/panel/blocks", "/admin/panel/blocks/#{session.id}/edit", "/admin/panel/blocks/#{week.id}/edit",
        "/admin/panel/blocks/picker/exercises?q=img", "/admin/panel/blocks/picker/blocks?parent_kind=training_week" ]
        .each do |path|
        get path

        expect(response).to have_http_status(:ok), path
        expect(response.body).not_to include(payload), path
        expect(Nokogiri::HTML(response.body).css("img[onerror]")).to be_empty, path
      end
    end
  end

  describe "library exercises" do
    before { sign_in_coach(coach) }

    it "is a 400 for a create without an exercise object" do
      [ {}, { exercise: "Sentadilla" } ].each do |params|
        expect { post "/admin/panel/library/exercises", params: params }.not_to change(Exercise, :count)
        expect(response).to have_http_status(:bad_request), "for #{params.inspect}"
      end
    end

    it "drops metrics sent as a string instead of a list" do
      post "/admin/panel/library/exercises", params: { exercise: { name: "Plancha", type: "strength", metrics: "sets" } }

      expect(page.css("[id$='-error'], .text-red-600, [role=alert]").map { |e| e.text.squish }).to eq([])
      expect(response).to have_http_status(:see_other)
      expect(Exercise.find_by!(name: "Plancha").organization).to eq(organization)
    end

    it "is a 422 (not a 500) for an unknown status asked by the owner" do
      sign_in_coach(owner)
      exercise = create(:exercise, :private_item, organization: organization, name: "Plancha", created_by: coach)
      patch "/admin/panel/library/exercises/#{exercise.id}", params: { exercise: { status: "archived" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(exercise.reload.status).to eq("published")
    end

    it "lists with filters sent as lists or objects" do
      squat
      get "/admin/panel/library/exercises", params: { q: %w[a], sport: { x: "y" }, favorites: %w[1] }

      expect(response).to have_http_status(:ok)
    end

    it "lists with filter values outside their vocabularies" do
      squat
      get "/admin/panel/library/exercises", params: { status: "archived", origin: "alien", level: "god", type: "x",
                                                      sport: "quidditch", muscle_group: "<b>", favorites: "maybe" }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("<b>")
    end

    it "is a 404 for an id that isn't a uuid" do
      get "/admin/panel/library/exercises/not-a-uuid/edit"

      expect(response).to have_http_status(:not_found)
    end
  end
end
