# frozen_string_literal: true

require "rails_helper"

# «IA» of the coach panel (NUTRI-055): the brief form, the monthly usage, the
# organization's last generations as polling Turbo Frames, and the
# «Generar con IA» button and «IA» badges of the library. Scope first
# (another organization's generation → 404), then AiGenerationPolicy (→ 403).
# The job never runs here (have_enqueued_job): the real API is never called.
RSpec.describe "Coach panel AI generation", type: :request do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:other_organization) { create(:organization) }
  let(:base) { "/admin/panel/ai" }

  let(:recipe_brief) do
    { kind: "recipe", count: 3, meal_type: "breakfast", diet: %w[vegetarian], excluded_allergens: %w[gluten],
      goal: "Desayunos con proteína", notes: "Sin horno" }
  end

  # Render 404s as production does: the detailed error page would quote
  # the spec's own source.
  around do |example|
    config = Rails.application.env_config
    previous = config["action_dispatch.show_detailed_exceptions"]
    config["action_dispatch.show_detailed_exceptions"] = false
    example.run
  ensure
    config["action_dispatch.show_detailed_exceptions"] = previous
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def t(key, **options)
    I18n.t(key, **options)
  end

  def frame_for(generation)
    page.at_css("turbo-frame##{ActionView::RecordIdentifier.dom_id(generation)}")
  end

  describe "GET /admin/panel/ai" do
    %i[owner coach assistant].each do |role|
      it "shows the form, the usage and the nav item as current for an #{role}" do
        sign_in_coach(public_send(role))

        get base

        expect(response).to have_http_status(:ok)
        expect(page.at_css("h1").text).to eq(t("backoffice.panel.ai.title"))
        expect(page.at_css("form#ai-brief-form[action='#{base}'][method='post']")).to be_present
        expect(page.css("input[type=radio][name='brief[kind]']").pluck("value")).to eq(AiGeneration::KINDS)
        expect(page.at_css("form#ai-brief-form button[type=submit]:not([disabled])").text).to include(t("backoffice.ai.form.submit"))
        expect(page.css("nav a[aria-current='page']").pluck("href").uniq).to eq([ base ])
        expect(response.body).not_to include(t("backoffice.panel.nav.coming_soon_tag"))
      end
    end

    it "offers the sports, levels, material, meals, diets and allergens of the brief" do
      sign_in_coach(owner)

      get base

      expect(page.css("select[name='brief[sport]'] option").pluck("value")).to include("strength", "trail")
      expect(page.css("select[name='brief[level]'] option").pluck("value").compact_blank).to eq(Exercise::LEVELS)
      expect(page.css("select[name='brief[equipment]'] option").pluck("value").compact_blank).to eq(Profile::EQUIPMENTS)
      expect(page.css("select[name='brief[meal_type]'] option").pluck("value").compact_blank).to eq(Recipe::MEAL_TAGS)
      expect(page.css("input[name='brief[diet][]']").pluck("value")).to eq(Profile::DIET_PREFS)
      expect(page.css("input[name='brief[excluded_allergens][]']").pluck("value")).to eq(Profile::ALLERGIES)
      # Each group lists the kinds it applies to (NUTRI-056: shared with block kinds).
      expect(page.css("fieldset[data-ai-brief-form-target='group']").pluck("data-kinds"))
        .to include("exercise recipe", "exercise training_session training_week training_program", "recipe",
                    "recipe nutrition_day nutrition_week")
      expect(page.at_css("input[name='brief[count]']")["value"]).to eq("5")
    end

    it "preselects exercises by default and the kind given in ?kind=" do
      sign_in_coach(owner)

      get base
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("exercise")

      get base, params: { kind: "recipe" }
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("recipe")

      get base, params: { kind: "bogus" }
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("exercise")
    end

    it "shows the tokens used this month against the organization's limit" do
      organization.update!(ai_monthly_token_limit: 10_000)
      create(:ai_usage, organization: organization, input_tokens: 2000, output_tokens: 500)
      create(:ai_usage, organization: other_organization, input_tokens: 9000, output_tokens: 0)
      sign_in_coach(owner)

      get base

      text = t("backoffice.ai.usage.limited", used: "2.500", limit: "10.000")
      expect(page.at_css("#ai-usage").text.squish).to include(text)
      expect(page.at_css("#ai-usage [role=progressbar]")["aria-valuenow"]).to eq("25")
    end

    it "disables the submit and says why once the quota is reached" do
      organization.update!(ai_monthly_token_limit: 1000)
      create(:ai_usage, organization: organization, input_tokens: 800, output_tokens: 400)
      sign_in_coach(owner)

      get base

      button = page.at_css("form#ai-brief-form button[type=submit]")
      expect(button["disabled"]).to be_present
      expect(button["aria-describedby"]).to eq("ai-quota-exceeded")
      expect(page.at_css("#ai-quota-exceeded").text).to eq(t("activemodel.errors.models.ai/brief.quota_exceeded"))
      expect(page.at_css("#ai-usage.ai-usage-exceeded")).to be_present
    end

    it "lists the organization's last 20 generations, newest first, and none of another organization" do
      old = create(:ai_generation, organization: organization, created_at: 2.days.ago)
      create_list(:ai_generation, 20, organization: organization, created_at: 1.hour.ago)
      foreign = create(:ai_generation, organization: other_organization)
      sign_in_coach(owner)

      get base

      frames = page.css("#ai-generations turbo-frame")
      expect(frames.size).to eq(20)
      ids = frames.pluck("id")
      expect(ids).not_to include(ActionView::RecordIdentifier.dom_id(old), ActionView::RecordIdentifier.dom_id(foreign))
    end

    it "summarizes each brief with translated chips" do
      create(:ai_generation, organization: organization, kind: "recipe", count: 3,
                             brief: { "meal_type" => "breakfast", "diet" => %w[vegan], "excluded_allergens" => %w[gluten],
                                      "goal" => "Desayunos con proteína", "notes" => "Sin horno" })
      create(:ai_generation, :exercise, organization: organization, count: 1)
      sign_in_coach(owner)

      get base

      chips = page.css(".ai-brief-chip").map { |chip| chip.text.squish }
      expect(chips).to include(t("backoffice.values.recipe_tag.breakfast"), t("backoffice.values.recipe_tag.vegan"),
                               t("backoffice.ai.card.without", allergen: t("backoffice.panel.common.values.allergy.gluten")),
                               "Desayunos con proteína", Sport.name_for("strength"),
                               t("backoffice.values.level.beginner"), t("backoffice.values.equipment.gym"))
      expect(response.body).to include("Sin horno", "3 recetas", "1 ejercicio")
    end

    it "shows an empty state without generations" do
      sign_in_coach(owner)

      get base

      expect(response.body).to include(t("backoffice.panel.ai.history.empty_title"))
    end
  end

  describe "POST /admin/panel/ai" do
    %i[owner coach assistant].each do |role|
      it "queues the generation for an #{role} and goes back to the list with a notice" do
        user = public_send(role)
        sign_in_coach(user)

        expect { post base, params: { brief: recipe_brief } }
          .to change(AiGeneration, :count).by(1).and have_enqueued_job(AiGenerationJob)

        generation = AiGeneration.last
        expect(generation).to have_attributes(organization: organization, user: user, admin: nil, kind: "recipe",
                                              count: 3, status: "queued")
        expect(generation.brief).to include("meal_type" => "breakfast", "diet" => %w[vegetarian],
                                            "excluded_allergens" => %w[gluten], "goal" => "Desayunos con proteína")
        expect(response).to have_http_status(:see_other)
        expect(response).to redirect_to("#{base}?kind=recipe")
        follow_redirect!
        expect(response.body).to include(t("backoffice.panel.ai.flash.started.recipe", count: 3))
        expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("recipe")
        expect(frame_for(generation)["data-controller"]).to eq("ai-generation-poll")
      end
    end

    it "re-renders the form with the brief's errors (422) and queues nothing" do
      sign_in_coach(owner)

      expect { post base, params: { brief: { kind: "exercise", count: 11, goal: "x" * 201 } } }
        .not_to change(AiGeneration, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(enqueued_jobs).to be_empty
      expect(page.at_css("#ai-brief-errors[role=alert]")).to be_present
      expect(page.at_css("select[name='brief[sport]'][aria-invalid=true]")["aria-describedby"]).to eq("brief-sport-error")
      expect(page.at_css("#brief-sport-error")).to be_present
      expect(page.at_css("#brief-goal-error")).to be_present
      # What was typed stays.
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("exercise")
      expect(page.at_css("input[name='brief[goal]']")["value"]).to eq("x" * 201)
    end

    it "refuses with 422 when the monthly quota is reached" do
      organization.update!(ai_monthly_token_limit: 1000)
      create(:ai_usage, organization: organization, input_tokens: 1000, output_tokens: 0)
      sign_in_coach(coach)

      expect { post base, params: { brief: recipe_brief } }.not_to change(AiGeneration, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(enqueued_jobs).to be_empty
      expect(page.at_css("form#ai-brief-form button[type=submit]")["disabled"]).to be_present
      expect(page.at_css("#ai-quota-exceeded")).to be_present
    end

    it "answers 403 to a role without generate_ai and queues nothing" do
      allow(Organizations::PermissionMatrix).to receive(:allowed?).and_call_original
      allow(Organizations::PermissionMatrix).to receive(:allowed?).with("assistant", :generate_ai).and_return(false)
      sign_in_coach(assistant)

      get base
      expect(response).to have_http_status(:forbidden)

      expect { post base, params: { brief: recipe_brief } }.not_to change(AiGeneration, :count)
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "who reaches it" do
    it "sends an athlete (no membership) and anonymous visitors to the login" do
      athlete = create(:user)
      post "/admin/sign_in", params: { admin: { email: athlete.email, password: "password123" } }

      get base
      expect(response).to redirect_to("/admin/sign_in")

      expect { post base, params: { brief: recipe_brief } }.not_to change(AiGeneration, :count)
      expect(response).to redirect_to("/admin/sign_in")
    end

    it "works as the owner in staff support mode, with the admin as author" do
      admin = create(:admin)
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"

      get base
      expect(response).to have_http_status(:ok)

      expect { post base, params: { brief: recipe_brief } }.to change(SupportEvent, :count).by(1)
      expect(AiGeneration.last).to have_attributes(organization: organization, user: nil, admin: admin)
    end
  end

  describe "GET /admin/panel/ai/:id" do
    it "answers 404 for another organization's generation and for a global one" do
      sign_in_coach(owner)

      get "#{base}/#{create(:ai_generation, organization: other_organization).id}"
      expect(response).to have_http_status(:not_found)

      get "#{base}/#{create(:ai_generation, :global).id}"
      expect(response).to have_http_status(:not_found)
    end

    it "answers 404 for a generation of the coach's other organization" do
      create(:membership, organization: other_organization, user: owner)
      sign_in_coach(owner)

      get "#{base}/#{create(:ai_generation, organization: other_organization).id}"

      expect(response).to have_http_status(:not_found)
    end

    it "renders a running card that polls itself every 3 s, only the frame for a frame request" do
      generation = create(:ai_generation, organization: organization, status: "running")
      sign_in_coach(assistant)

      get "#{base}/#{generation.id}", headers: { "Turbo-Frame" => ActionView::RecordIdentifier.dom_id(generation) }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("<nav")
      frame = frame_for(generation)
      expect(frame["data-controller"]).to eq("ai-generation-poll")
      expect(frame["data-ai-generation-poll-url-value"]).to eq("#{base}/#{generation.id}")
      expect(frame["target"]).to eq("_top")
      expect(frame.at_css("[data-ai-generation-finished='false']")).to be_present
      expect(frame.at_css("[data-ai-generation-status]").text).to eq(t("ai.statuses.running"))
      expect(frame.at_css(".ai-spinner[aria-hidden=true]")).to be_present
    end

    it "opened directly, renders the card in a page with the live region and a way back" do
      generation = create(:ai_generation, organization: organization)
      sign_in_coach(owner)

      get "#{base}/#{generation.id}"

      expect(response.body).to include("<nav")
      expect(page.at_css("#ai-generation-announcer[aria-live=polite]")).to be_present
      expect(page.at_css("a[href='#{base}']")).to be_present
    end

    it "lists a finished generation's drafts with the IA badge and a link to the library editor, without polling" do
      recipe = create(:recipe, :draft, organization: organization, name: "Tostada de aguacate",
                                       ai_origin: { "model" => "fake" })
      exercise = create(:exercise, organization: organization, status: "draft", name: "Zancada búlgara",
                                   ai_origin: { "model" => "fake" })
      recipes = create(:ai_generation, organization: organization, status: "succeeded", count: 1, item_ids: [ recipe.id ])
      exercises = create(:ai_generation, :exercise, organization: organization, status: "succeeded", count: 1,
                                                    item_ids: [ exercise.id ])
      sign_in_coach(coach)

      get "#{base}/#{recipes.id}"
      frame = frame_for(recipes)
      expect(frame["data-controller"]).to be_nil
      expect(frame.at_css("[data-ai-generation-finished='true']")).to be_present
      link = frame.at_css("a[href='/admin/panel/library/recipes/#{recipe.id}/edit']")
      expect(link.text).to include("Tostada de aguacate", t("backoffice.ai.badge"))

      get "#{base}/#{exercises.id}"
      expect(frame_for(exercises).at_css("a[href='/admin/panel/library/exercises/#{exercise.id}/edit']")).to be_present
    end

    it "shows the rejected candidates with their translated reasons" do
      generation = create(:ai_generation, organization: organization, status: "partial",
                                          rejected: [ { "index" => 0, "name" => "Batido milagro", "reasons" => %w[red_line allergen] },
                                                      { "index" => 1, "name" => nil, "reasons" => %w[invalid_item] } ])
      sign_in_coach(owner)

      get "#{base}/#{generation.id}"

      details = page.at_css("details.ai-rejected")
      expect(details.at_css("summary").text).to eq(t("backoffice.ai.card.rejected", count: 2))
      expect(details.text.squish).to include("Batido milagro", t("ai.rejection_reasons.red_line"),
                                             t("ai.rejection_reasons.allergen"),
                                             t("backoffice.ai.card.unnamed", number: 2), t("ai.rejection_reasons.invalid_item"))
      expect(page.at_css("[data-ai-generation-status]").text).to eq(t("ai.statuses.partial"))
    end

    it "shows why a generation failed" do
      generation = create(:ai_generation, organization: organization, status: "failed", error_code: "refused")
      sign_in_coach(owner)

      get "#{base}/#{generation.id}"

      expect(page.at_css(".ai-failure").text).to eq(t("ai.error_codes.refused"))
      expect(frame_for(generation)["data-controller"]).to be_nil
    end
  end

  describe "library integration" do
    it "offers «Generar con IA» on both library pages, preselecting the kind" do
      sign_in_coach(assistant)

      get "/admin/panel/library/exercises"
      expect(page.at_css("a[href='#{base}?kind=exercise']").text).to include(t("backoffice.panel.ai.library_button"))

      get "/admin/panel/library/recipes"
      expect(page.at_css("a[href='#{base}?kind=recipe']").text).to include(t("backoffice.panel.ai.library_button"))
    end

    it "hides the button from a role without generate_ai" do
      allow(Organizations::PermissionMatrix).to receive(:allowed?).and_call_original
      allow(Organizations::PermissionMatrix).to receive(:allowed?).with("coach", :generate_ai).and_return(false)
      sign_in_coach(coach)

      get "/admin/panel/library/exercises"

      expect(page.css("a[href^='#{base}?kind=']")).to be_empty
    end

    # Test-engineer audit (NUTRI-055): the drafts follow the library rules.
    it "never publishes an assistant's AI drafts for the assistant, while the owner can" do
      generation = create(:ai_generation, :exercise, organization: organization, user: assistant, count: 1)
      Ai::RunGeneration.call(generation, client: Ai::FakeClient.new)
      exercise = Exercise.find(generation.reload.item_ids.sole)
      expect(exercise).to have_attributes(status: "draft", created_by_id: assistant.id)

      sign_in_coach(assistant)
      patch "/admin/panel/library/exercises/#{exercise.id}", params: { exercise: { status: "published" } }
      expect(response).to have_http_status(:forbidden)
      expect(exercise.reload.status).to eq("draft")

      sign_in_coach(owner)
      patch "/admin/panel/library/exercises/#{exercise.id}", params: { exercise: { name: exercise.name, status: "published" } }
      expect(exercise.reload.status).to eq("published")
    end

    it "keeps an organization's AI drafts out of another organization's library (404)" do
      generation = create(:ai_generation, organization: organization, user: coach, count: 1)
      create(:food, name: "Arroz", allergens: [])
      Ai::RunGeneration.call(generation, client: Ai::FakeClient.new)
      recipe = Recipe.find(generation.reload.item_ids.sole)
      outsider = create(:membership, :owner, organization: other_organization).user
      sign_in_coach(outsider)

      get "/admin/panel/library/recipes"
      expect(response.body).not_to include(recipe.name)

      get "/admin/panel/library/recipes/#{recipe.id}/edit"
      expect(response).to have_http_status(:not_found)

      get "#{base}/#{generation.id}"
      expect(response).to have_http_status(:not_found)
    end

    it "marks AI drafts with the IA badge in the lists and their edit page" do
      ai_recipe = create(:recipe, :draft, organization: organization, name: "Crema IA", ai_origin: { "model" => "fake" })
      create(:recipe, :draft, organization: organization, name: "Crema manual")
      ai_exercise = create(:exercise, organization: organization, status: "draft", name: "Plancha IA",
                                      ai_origin: { "model" => "fake" })
      sign_in_coach(owner)

      get "/admin/panel/library/recipes"
      expect(page.at_css("li##{ActionView::RecordIdentifier.dom_id(ai_recipe)} .ai-badge")).to be_present
      expect(page.css(".ai-badge").size).to eq(1)

      get "/admin/panel/library/recipes/#{ai_recipe.id}/edit"
      expect(page.at_css(".ai-badge")["title"]).to eq(t("backoffice.ai.badge_title"))

      get "/admin/panel/library/exercises"
      expect(page.at_css("li##{ActionView::RecordIdentifier.dom_id(ai_exercise)} .ai-badge")).to be_present

      get "/admin/panel/library/exercises/#{ai_exercise.id}/edit"
      expect(page.at_css(".ai-badge")).to be_present
    end
  end
end
