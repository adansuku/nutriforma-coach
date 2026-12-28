# frozen_string_literal: true

require "rails_helper"

# NUTRI-053 (point edits): on a client's calendar in the coach panel, the
# session page (Calendar::EditSession / DeleteItem), the meal dialog
# (Calendar::EditMeal / DeleteItem) and «Guardar como bloque» of a session
# (Blocks::SaveFromSession) or of a day's meals (Blocks::SaveFromPlanDay).
# Scope first (another organization, another client's item → 404), then
# ClientCalendarPolicy (writes need assign_plans → 403 page).
RSpec.describe "Coach panel client calendar edits", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:client) { create(:user, name: "Ana Martín") }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:base) { "/admin/panel/clients/#{link.id}/calendar" }
  let(:monday) { Date.new(2026, 12, 21) }
  let(:strength) { session_block(organization, name: "Fuerza A") }

  around { |example| travel_to(Time.zone.local(2026, 12, 16, 10)) { example.run } }

  def page
    Nokogiri::HTML(response.body)
  end

  def apply_now(block, starts_on: monday, **options)
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                             starts_on: starts_on, **options).call
  end

  def applied_session
    apply_now(strength)
    Session.joins(:training_plan).where(training_plans: { user_id: client.id }).sole
  end

  def applied_meal(recipe = create(:recipe, name: "Tortilla"))
    apply_now(recipe_block(organization, "nutrition_day", [ { recipe: recipe, meal_type: "dinner", servings: 1.0 } ],
                           name: "Día ligero"))
    Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: client.id }).sole
  end

  def complete(item, kind)
    plan_id = kind == "session" ? item.training_plan_id : item.nutrition_plan_id
    create(:completion, user: client, kind: kind, entity_id: item.id, plan_id: plan_id)
  end

  def with_allergen(recipe, allergen)
    create(:recipe_food, recipe: recipe, food: create(:food, allergens: [ allergen ]))
    recipe
  end

  def row_params(exercise, **values)
    { exercise_id: exercise.id, sets: "", reps: "", rest_seconds: "", rounds: "", duration: "", duration_unit: "minutes",
      distance_m: "", intensity: "", notes: "", metrics: {} }.merge(values)
  end

  describe "calendar cards" do
    it "offers «Editar» on cards not completed and «Guardar día como bloque» on days with meals" do
      session = applied_session
      meal = applied_meal
      sign_in_coach(coach)

      get base, params: { date: "2026-12-21" }

      session_edit = page.at_css("##{ActionView::RecordIdentifier.dom_id(session)} a[data-calendar-item-edit]")
      expect(session_edit["href"]).to eq("#{base}/sessions/#{session.id}/edit?date=2026-12-21")
      meal_edit = page.at_css("##{ActionView::RecordIdentifier.dom_id(meal)} a[data-calendar-item-edit]")
      expect(meal_edit["href"]).to eq("#{base}/meals/#{meal.id}/edit?date=2026-12-21")
      expect(meal_edit["data-turbo-frame"]).to eq("calendar_dialog")
      day_link = page.at_css("a#calendar-day-2026-12-21-save-block")
      expect(day_link["href"]).to eq("#{base}/days/2026-12-21/save_as_block/new")
      expect(page.at_css("a#calendar-day-2026-12-22-save-block")).to be_nil
    end

    it "has no edit control on a completed item nor for a read-only assistant" do
      session = applied_session
      complete(session, "session")
      sign_in_coach(coach)
      get base, params: { date: "2026-12-21" }
      expect(page.at_css("##{ActionView::RecordIdentifier.dom_id(session)} a[data-calendar-item-edit]")).to be_nil

      applied_meal
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)
      get base, params: { date: "2026-12-21" }
      expect(page.css("a[data-calendar-item-edit], a[id$=save-block]")).to be_empty
    end
  end

  describe "session page" do
    it "renders the session's fields and exercise rows" do
      session = applied_session
      sign_in_coach(coach)

      get "#{base}/sessions/#{session.id}/edit", params: { date: "2026-12-21" }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq("Fuerza A")
      expect(page.at_css("#calendar-session-date").text).to include("21 de diciembre de 2026")
      form = page.at_css("form#calendar-session-form")
      expect(form["action"]).to eq("#{base}/sessions/#{session.id}")
      expect(form["data-controller"]).to eq("block-editor")
      expect(form.at_css("input[name=date]")["value"]).to eq("2026-12-21")
      expect(form.at_css("input[name='block[name]']")["value"]).to eq("Fuerza A")
      rows = form.css("li[data-row]")
      expect(rows.size).to eq(2)
      expect(rows.map { |row| row.at_css("input[name='block[exercises][][exercise_id]']")["value"] })
        .to eq(session.session_exercises.order(:position).pluck(:exercise_id))
      expect(rows.first.at_css("input[name='block[exercises][][sets]']")["value"]).to eq("3")
      expect(page.at_css("aside#block-picker")).to be_present
      expect(page.at_css("a.panel-back")["href"]).to eq("#{base}?date=2026-12-21")
      expect(page.at_css("form#calendar-session-save-block input[name=name]")["value"]).to eq("Fuerza A")
      expect(page.at_css("#calendar-session-delete form")["data-turbo-confirm"]).to be_present
    end

    it "saves the attributes and replaces the exercise list, then goes back to the calendar" do
      session = applied_session
      squat = create(:exercise, name: "Sentadilla")
      sign_in_coach(coach)

      patch "#{base}/sessions/#{session.id}",
            params: { date: "2026-12-21",
                      block: { name: "Fuerza A+", type: "strength", sport: "", duration_minutes: "50", notes: "Suave",
                               exercises: [ row_params(squat, sets: "5", reps: "5", duration: "1.5", metrics: { rpe: "8" }) ] } }

      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(response).to have_http_status(:see_other)
      expect(flash[:notice]).to eq(I18n.t("backoffice.panel.calendar.flash.session_saved", name: "Fuerza A+"))
      session.reload
      expect(session.attributes.slice("name", "type", "duration_minutes", "notes"))
        .to eq("name" => "Fuerza A+", "type" => "strength", "duration_minutes" => 50, "notes" => "Suave")
      row = session.session_exercises.sole
      expect(row.attributes.slice("exercise_id", "sets", "reps", "duration_seconds", "rpe", "position"))
        .to eq("exercise_id" => squat.id, "sets" => 5, "reps" => "5", "duration_seconds" => 90, "rpe" => 8, "position" => 0)
      expect(strength.reload.block_exercises.count).to eq(2)
    end

    it "removes every exercise when the form sends none" do
      session = applied_session
      sign_in_coach(coach)

      patch "#{base}/sessions/#{session.id}", params: { block: { name: "Descanso activo" } }

      expect(response).to have_http_status(:see_other)
      expect(session.reload.session_exercises).to be_empty
    end

    it "re-renders with the submitted rows and the message for an exercise out of the library (422)" do
      session = applied_session
      own = create(:exercise, name: "Remo")
      foreign = create(:exercise, name: "Ajeno", organization: create(:organization), status: "draft")
      sign_in_coach(coach)

      patch "#{base}/sessions/#{session.id}",
            params: { block: { name: "Cambiada", exercises: [ row_params(own, sets: "4"), row_params(foreign) ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-session-errors").text).to include(I18n.t("errors.calendar.exercise_not_available"))
      expect(page.css("li[data-row]").map { |row| row.at_css("input[name='block[exercises][][exercise_id]']")["value"] })
        .to eq([ own.id ])
      expect(page.at_css("input[name='block[name]']")["value"]).to eq("Cambiada")
      expect(session.reload.name).to eq("Fuerza A")
      expect(session.session_exercises.count).to eq(2)
    end

    it "re-renders with the message for an invalid row (422)" do
      session = applied_session
      sign_in_coach(coach)

      patch "#{base}/sessions/#{session.id}",
            params: { block: { exercises: [ row_params(create(:exercise, name: "Remo"), rounds: "-3") ] } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-session-errors").text).to include("Remo")
      expect(session.session_exercises.count).to eq(2)
    end

    it "deletes the session and goes back to the calendar" do
      session = applied_session
      sign_in_coach(coach)

      delete "#{base}/sessions/#{session.id}", params: { date: "2026-12-21" }

      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(Session.exists?(session.id)).to be(false)
    end

    it "keeps a completed session: no delete control, a forced delete is an alert" do
      session = applied_session
      complete(session, "session")
      sign_in_coach(coach)

      get "#{base}/sessions/#{session.id}/edit"
      expect(page.at_css("#calendar-session-delete form")).to be_nil

      delete "#{base}/sessions/#{session.id}", params: { date: "2026-12-21" }
      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(flash[:alert]).to eq(I18n.t("errors.calendar.completed_item"))
      expect(Session.exists?(session.id)).to be(true)
    end

    it "saves the session as a draft training block and opens its editor" do
      session = applied_session
      sign_in_coach(coach)

      expect do
        post "#{base}/sessions/#{session.id}/save_as_block", params: { name: "Fuerza de Ana" }
      end.to change(Block, :count).by(1)

      block = Block.find_by!(name: "Fuerza de Ana")
      expect(block.attributes.slice("kind", "name", "source", "status", "organization_id"))
        .to eq("kind" => "training_session", "name" => "Fuerza de Ana", "source" => "plan", "status" => "draft",
               "organization_id" => organization.id)
      expect(block.block_exercises.count).to eq(2)
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(flash[:notice]).to eq(I18n.t("backoffice.panel.calendar.flash.block_saved", name: "Fuerza de Ana"))
    end

    it "goes back to the page with the message when the block can't be saved" do
      session = applied_session
      sign_in_coach(coach)

      expect { post "#{base}/sessions/#{session.id}/save_as_block", params: { name: "" } }.not_to change(Block, :count)

      expect(response).to redirect_to("#{base}/sessions/#{session.id}/edit?date=2026-12-21")
      expect(flash[:alert]).to be_present
    end
  end

  describe "meal dialog" do
    it "renders the form in the dialog frame, with the recipe search" do
      meal = applied_meal
      create(:recipe, name: "Tortilla de patatas")
      create(:recipe, name: "Ensalada")
      sign_in_coach(coach)

      get "#{base}/meals/#{meal.id}/edit", params: { date: "2026-12-21", q: "tortilla" }, headers: { "Turbo-Frame" => "calendar_dialog" }

      expect(response).to have_http_status(:ok)
      frame = page.at_css("turbo-frame#calendar_dialog")
      form = frame.at_css("form#calendar-meal-form")
      expect(form["action"]).to eq("#{base}/meals/#{meal.id}")
      expect(page.at_css("input[name=recipe_id][value='#{meal.recipe_id}']")["checked"]).to be_present
      expect(page.css("#calendar-meal-results [data-recipe-option]").map(&:text).join).to include("Tortilla de patatas")
      expect(page.css("#calendar-meal-results").text).not_to include("Ensalada")
      expect(form.at_css("input[name=servings]")["step"]).to eq("0.25")
      expect(form.at_css("select[name=type] option[selected]")["value"]).to eq("dinner")
      expect(page.at_css("form#calendar-meal-search")["data-turbo-frame"]).to eq("calendar_meal_recipes")
      expect(page.at_css("form#calendar-meal-delete")["data-turbo-confirm"]).to be_present
    end

    it "saves the meal and goes back to the calendar (a page refresh from the dialog)" do
      meal = applied_meal
      other = create(:recipe, name: "Crema de calabaza")
      sign_in_coach(coach)

      patch "#{base}/meals/#{meal.id}", params: { date: "2026-12-21", recipe_id: other.id, servings: "1.5", type: "lunch",
                                                  time: "14:15", notes: "Sin sal" }

      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(flash[:notice]).to eq(I18n.t("backoffice.panel.calendar.flash.meal_saved", recipe: "Crema de calabaza"))
      expect(meal.reload.attributes.slice("recipe_id", "servings", "type", "time", "notes"))
        .to eq("recipe_id" => other.id, "servings" => 1.5, "type" => "lunch", "time" => "14:15", "notes" => "Sin sal")

      patch "#{base}/meals/#{meal.id}", params: { servings: "2" }, headers: { "Turbo-Frame" => "calendar_dialog" }
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include('action="refresh"')
      expect(response.body).not_to include("request-id")
      expect(meal.reload.servings).to eq(2.0)
    end

    it "refuses a recipe with an allergen of the client: the dialog again with the message (422)" do
      create(:profile, user: client, allergies: %w[marisco])
      meal = applied_meal
      salmon = with_allergen(create(:recipe, name: "Salmón"), "marisco")
      sign_in_coach(coach)

      patch "#{base}/meals/#{meal.id}", params: { recipe_id: salmon.id, servings: "1" }, headers: { "Turbo-Frame" => "calendar_dialog" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("turbo-frame#calendar_dialog #calendar-dialog-error").text).to include("Salmón")
      expect(page.at_css("input[name=recipe_id][value='#{salmon.id}']")["checked"]).to be_present
      expect(meal.reload.recipe.name).to eq("Tortilla")
    end

    it "writes a recipe that misses the client's diet, with the warning as an alert" do
      create(:profile, user: client, diet_prefs: %w[vegan])
      meal = applied_meal(create(:recipe, name: "Tofu", tags: %w[vegan]))
      rice = create(:recipe, name: "Arroz", tags: [])
      sign_in_coach(coach)

      patch "#{base}/meals/#{meal.id}", params: { recipe_id: rice.id }

      expect(response).to have_http_status(:see_other)
      expect(meal.reload.recipe_id).to eq(rice.id)
      expect(flash[:alert]).to eq(I18n.t("calendar.warnings.diet_mismatch", recipe: "Arroz"))
    end

    it "deletes the meal; a completed one has no delete and is refused" do
      meal = applied_meal
      sign_in_coach(coach)

      delete "#{base}/meals/#{meal.id}", params: { date: "2026-12-21" }
      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(Meal.exists?(meal.id)).to be(false)

      kept = applied_meal(create(:recipe, name: "Lentejas"))
      complete(kept, "meal")
      get "#{base}/meals/#{kept.id}/edit"
      expect(page.at_css("form#calendar-meal-delete")).to be_nil
      delete "#{base}/meals/#{kept.id}"
      expect(flash[:alert]).to eq(I18n.t("errors.calendar.completed_item"))
      expect(Meal.exists?(kept.id)).to be(true)
    end
  end

  describe "save day as block" do
    it "asks the name and saves the day's meals as a draft nutrition day" do
      applied_meal
      sign_in_coach(coach)

      get "#{base}/days/2026-12-21/save_as_block/new", headers: { "Turbo-Frame" => "calendar_dialog" }
      expect(response).to have_http_status(:ok)
      expect(page.at_css("input#calendar-day-block-name")["value"]).to eq("Ana · 21 dic")

      expect do
        post "#{base}/days/2026-12-21/save_as_block", params: { name: "Día de Ana" }
      end.to change(Block, :count).by(1)

      block = Block.find_by!(name: "Día de Ana")
      expect(block.attributes.slice("kind", "name", "source", "status"))
        .to eq("kind" => "nutrition_day", "name" => "Día de Ana", "source" => "plan", "status" => "draft")
      expect(block.block_recipes.map { |row| row.recipe.name }).to eq([ "Tortilla" ])
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
    end

    it "says so in the dialog for a day without meals (422)" do
      sign_in_coach(coach)

      get "#{base}/days/2026-12-22/save_as_block/new"
      expect(page.at_css("#calendar-day-block-form button[type=submit]")["disabled"]).to be_present

      expect { post "#{base}/days/2026-12-22/save_as_block", params: { name: "Vacío" } }.not_to change(Block, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-dialog-error").text).to eq(I18n.t("backoffice.panel.calendar.day_block.empty"))
    end

    it "shows the error of a recipe no longer in the library (422)" do
      recipe = create(:recipe, name: "Receta retirada")
      applied_meal(recipe)
      recipe.update_columns(status: "draft")
      sign_in_coach(coach)

      expect { post "#{base}/days/2026-12-21/save_as_block", params: { name: "Día" } }.not_to change(Block, :count)
      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-dialog-error")).to be_present
    end
  end

  describe "permissions and states" do
    let(:session) { applied_session }
    let(:meal) { applied_meal }
    let(:writes) do
      [ [ :get, "#{base}/sessions/#{session.id}/edit", {} ],
        [ :patch, "#{base}/sessions/#{session.id}", { block: { name: "X" } } ],
        [ :delete, "#{base}/sessions/#{session.id}", {} ],
        [ :post, "#{base}/sessions/#{session.id}/save_as_block", { name: "X" } ],
        [ :get, "#{base}/meals/#{meal.id}/edit", {} ],
        [ :patch, "#{base}/meals/#{meal.id}", { servings: "2" } ],
        [ :delete, "#{base}/meals/#{meal.id}", {} ],
        [ :get, "#{base}/days/2026-12-21/save_as_block/new", {} ],
        [ :post, "#{base}/days/2026-12-21/save_as_block", { name: "X" } ] ]
    end

    it "is 403 for an assigned assistant" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      writes.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to have_http_status(:forbidden), "#{verb} #{path}"
      end
    end

    it "is 404 for another client's item, another coach's client and another organization's" do
      other_link = create(:coach_client, :active, organization: organization, coach: coach)
      sign_in_coach(coach)
      get "/admin/panel/clients/#{other_link.id}/calendar/sessions/#{session.id}/edit"
      expect(response).to have_http_status(:not_found)
      patch "/admin/panel/clients/#{other_link.id}/calendar/meals/#{meal.id}", params: { servings: "3" }
      expect(response).to have_http_status(:not_found)
      expect(meal.reload.servings).to eq(1.0)

      sign_in_coach(create(:membership, organization: organization).user)
      writes.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to have_http_status(:not_found), "#{verb} #{path}"
      end

      foreign = create(:coach_client, :active, organization: create(:organization))
      sign_in_coach(owner)
      get "/admin/panel/clients/#{foreign.id}/calendar/sessions/#{session.id}/edit"
      expect(response).to have_http_status(:not_found)
    end

    it "sends an archived link back to the client's file" do
      writes
      link.update!(status: "archived", archived_at: Time.current)
      sign_in_coach(coach)

      writes.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to redirect_to("/admin/panel/clients/#{link.id}"), "#{verb} #{path}"
      end
    end

    it "refuses every edit while the engine manages the plans: alert, nothing written" do
      writes
      link.update!(engine_plans: true)
      sign_in_coach(coach)

      expect do
        writes.each do |verb, path, params|
          public_send(verb, path, params: params)
          # The day's routes carry the date: back to its week.
          expect(response).to redirect_to(path.include?("/days/") ? "#{base}?date=2026-12-21" : base), "#{verb} #{path}"
          expect(flash[:alert]).to eq(I18n.t("errors.calendar.engine_plans_enabled")), "#{verb} #{path}"
        end
      end.not_to change { [ Session.count, Meal.count, Block.count, session.reload.name, meal.reload.servings ] }
    end
  end

  describe "support mode" do
    before do
      create(:membership, :owner, organization: organization)
      sign_in create(:admin), scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "lets staff edit a session and save a block without an author (one support event each)" do
      session = applied_session

      expect do
        patch "#{base}/sessions/#{session.id}", params: { block: { name: "Soporte" } }
      end.to change(SupportEvent, :count).by(1)
      expect(session.reload.name).to eq("Soporte")

      expect do
        post "#{base}/sessions/#{session.id}/save_as_block", params: { name: "Bloque soporte" }
      end.to change(SupportEvent, :count).by(1)
      block = Block.find_by!(name: "Bloque soporte")
      expect(SupportEvent.where(resource_type: "Block").pluck(:resource_id, :action)).to eq([ [ block.id, "create" ] ])
    end
  end
end
