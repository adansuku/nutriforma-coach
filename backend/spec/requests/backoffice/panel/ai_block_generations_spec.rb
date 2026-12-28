# frozen_string_literal: true

require "rails_helper"

# AI generation of blocks in the coach panel (NUTRI-056): the brief form's
# block kinds and fields (optional client in reach), queuing a program with
# a client, the result card (title, chips, «Abrir en el editor», «Revisar»
# warnings, new drafts), the «Generar con IA» button of the blocks list and
# the «IA» badge of AI blocks. The staff form offers library items only.
# Jobs run with the fake client (Ai::Client.build in test).
RSpec.describe "Coach panel AI block generation", type: :request do
  include ActiveJob::TestHelper

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:other_organization) { create(:organization) }
  let(:base) { "/admin/panel/ai" }
  let(:program_brief) do
    { kind: "training_program", sport: "trail", level: "intermediate", weeks: 4, days_per_week: 3,
      injury_areas: %w[rodilla], goal: "50 km de trail" }
  end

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

  def dom_id(record, prefix = nil)
    ActionView::RecordIdentifier.dom_id(record, prefix)
  end

  def frame_for(generation)
    page.at_css("turbo-frame##{dom_id(generation)}")
  end

  def active_client(name:, coach_user: coach, org: organization)
    create(:coach_client, :active, organization: org, coach: coach_user, client: create(:user, name: name))
  end

  def finished_block_generation(block:, **attributes)
    create(:ai_generation, organization: organization, user: coach, kind: block&.kind || "training_program", count: 1,
                           status: "succeeded", block: block, model: "claude-sonnet-5-5",
                           brief: { "sport" => "trail", "weeks" => 4, "days_per_week" => 3, "level" => "intermediate",
                                    "injury_areas" => %w[rodilla], "diet" => [], "excluded_allergens" => [],
                                    "goal" => "50 km" }, **attributes)
  end

  describe "GET /admin/panel/ai (the brief form)" do
    it "offers library items and blocks as two kinds of choice, and the fields of each block kind" do
      sign_in_coach(owner)

      get base

      expect(response).to have_http_status(:ok)
      groups = page.css("#ai-brief-form .ai-kind-group")
      expect(groups.map { |group| group.at_css(".ai-kind-group-label").text })
        .to eq([ t("backoffice.ai.form.kind_groups.library"), t("backoffice.ai.form.kind_groups.training"),
                 t("backoffice.ai.form.kind_groups.nutrition") ])
      expect(groups.map { |group| group.css("input[type=radio]").pluck("value") })
        .to eq([ AiGeneration::ITEM_KINDS, AiGeneration::TRAINING_BLOCK_KINDS, AiGeneration::NUTRITION_BLOCK_KINDS ])
      expect(groups.map { |group| group["role"] }.uniq).to eq([ "group" ])

      expect(page.at_css("input[name='brief[weeks]']").to_h).to include("value" => "4", "min" => "2", "max" => "16")
      expect(page.at_css("input[name='brief[days_per_week]']").to_h).to include("value" => "3", "min" => "1", "max" => "7")
      expect(page.at_css("input[name='brief[session_minutes]']").to_h).to include("min" => "15", "max" => "240")
      expect(page.at_css("input[name='brief[kcal]']")["aria-describedby"]).to eq("brief-kcal-hint")
      expect(page.at_css("input[name='brief[meals_per_day]']").to_h).to include("min" => "2", "max" => "6")
      zones = page.css("input[name='brief[injury_areas][]']")
      expect(zones.pluck("value")).to eq(Rules::InjuryZoneMap::ZONES.keys)
      expect(zones.first.parent.text.squish).to eq(t("backoffice.panel.common.values.injury_area.rodilla"))
      # Without clients in reach there is nothing to choose.
      expect(page.at_css("select[name='brief[client_id]']")).to be_nil
    end

    it "declares which kinds each field group applies to" do
      sign_in_coach(owner)

      get base

      groups = page.css("[data-ai-brief-form-target='group']").to_h { |group| [ group.name, group["data-kinds"] ] }
      kinds = page.css("fieldset[data-ai-brief-form-target='group']").pluck("data-kinds")
      expect(groups["p"]).to eq(AiGeneration::BLOCK_KINDS.join(" "))
      expect(kinds).to eq([
        "exercise recipe",
        "exercise training_session training_week training_program",
        "training_session training_week training_program",
        "training_program",
        "training_week training_program",
        "recipe",
        "nutrition_day nutrition_week",
        "recipe nutrition_day nutrition_week"
      ])
    end

    it "preselects any block kind given in ?kind=" do
      sign_in_coach(owner)

      AiGeneration::BLOCK_KINDS.each do |kind|
        get base, params: { kind: kind }
        expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq(kind)
      end
    end

    it "lists only the active clients in the actor's reach, by name, with the privacy hint" do
      mine = active_client(name: "Laura Gómez")
      other_coach = create(:membership, organization: organization).user
      active_client(name: "Cliente de otro coach", coach_user: other_coach)
      create(:coach_client, :with_email, organization: organization, coach: coach) # invited
      create(:coach_client, :active, :archived, organization: organization, coach: coach)
      active_client(name: "Cliente de otra organización", coach_user: create(:membership, organization: other_organization).user,
                    org: other_organization)
      sign_in_coach(coach)

      get base

      select = page.at_css("select[name='brief[client_id]']")
      options = select.css("option").map { |option| [ option.text, option["value"] ] }
      expect(options).to eq([ [ t("backoffice.ai.form.client_none"), "" ], [ "Laura Gómez", mine.id ] ])
      expect(select["aria-describedby"]).to eq("brief-client_id-hint")
      expect(page.at_css("#brief-client_id-hint").text).to eq(t("backoffice.ai.form.client_hint"))
      expect(select.ancestors("fieldset").first["data-kinds"]).to eq(AiGeneration::BLOCK_KINDS.join(" "))
    end

    it "lets the owner choose any active client of the organization" do
      active_client(name: "Laura Gómez")
      sign_in_coach(owner)

      get base

      expect(page.css("select[name='brief[client_id]'] option").map(&:text)).to include("Laura Gómez")
    end
  end

  describe "POST /admin/panel/ai with a block brief" do
    let!(:library) do
      %w[legs core back arms shoulders chest].each_with_index.map do |group, index|
        create(:exercise, name: "Trail #{index}", sport: "trail", muscle_group: group)
      end
    end

    it "queues a 4-week program for a client, which opens in the block editor once generated" do
      link = active_client(name: "Laura Gómez")
      profile = create(:profile, user: link.client, sport: "trail", level: "intermediate", allergies: [], diet_prefs: [])
      create(:injury, profile: profile, area: "Tobillo")
      sign_in_coach(coach)

      expect { post base, params: { brief: program_brief.merge(client_id: link.id) } }
        .to change(AiGeneration, :count).by(1).and have_enqueued_job(AiGenerationJob)

      generation = AiGeneration.last
      expect(generation).to have_attributes(kind: "training_program", count: 1, status: "queued", user: coach)
      expect(generation.brief).to include("weeks" => 4, "days_per_week" => 3, "client_id" => link.id,
                                          "injury_areas" => match_array(%w[rodilla tobillo]))
      expect(response).to redirect_to("#{base}?kind=training_program")
      follow_redirect!
      expect(response.body).to include(t("backoffice.panel.ai.flash.started.training_program", count: 1))
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("training_program")

      perform_enqueued_jobs(only: AiGenerationJob)
      program = generation.reload.block
      expect(program).to have_attributes(kind: "training_program", source: "ai", status: "draft")

      get "#{base}/#{generation.id}"

      frame = frame_for(generation)
      expect(frame.at_css("[data-ai-generation-title]").text)
        .to eq(t("backoffice.ai.card.block_title.training_program", count: 4, sport: Sport.name_for("trail")))
      chips = frame.css(".ai-brief-chip").map { |chip| chip.text.squish }
      expect(chips).to include(t("backoffice.ai.card.days_per_week", count: 3), t("backoffice.values.level.intermediate"),
                               t("backoffice.ai.card.injury", area: t("backoffice.panel.common.values.injury_area.rodilla")),
                               t("backoffice.ai.card.for_client", name: "Laura Gómez"), "50 km de trail")
      result = frame.at_css("[data-ai-block-result]")
      expect(result.text).to include(program.name, t("backoffice.ai.badge"), t("backoffice.shared.status.draft"))
      expect(result.at_css("[data-ai-block-summary]").text.squish)
        .to eq([ t("backoffice.panel.blocks.list.items.training_program", count: 4), t("backoffice.ai.card.library_only") ]
                 .join(t("backoffice.panel.common.separator")))
      open_editor = result.at_css("a.btn-primary[href='/admin/panel/blocks/#{program.id}/edit']")
      expect(open_editor.text.squish).to eq(t("backoffice.ai.card.open_editor"))
      expect(open_editor["data-turbo-frame"]).to eq("_top")

      # Acceptance: the generated 4-week program opens in the editor.
      get "/admin/panel/blocks/#{program.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq(program.name)
      expect(page.at_css("header .ai-badge")).to be_present
      expect(page.at_css("#block-ai-note[role=note]").text.squish).to eq(t("backoffice.panel.blocks.editor.ai_note"))
    end

    it "refuses another organization's client with the client error (422) and queues nothing" do
      active_client(name: "Laura Gómez")
      foreign = active_client(name: "Ajeno", coach_user: create(:membership, organization: other_organization).user,
                              org: other_organization)
      sign_in_coach(coach)

      expect { post base, params: { brief: program_brief.merge(client_id: foreign.id) } }
        .not_to change(AiGeneration, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(enqueued_jobs).to be_empty
      message = Ai::Brief.new.errors.full_message(:client_id, t("activemodel.errors.models.ai/brief.not_found"))
      expect(page.at_css("#brief-client_id-error").text).to eq(message)
      select = page.at_css("select[name='brief[client_id]']")
      expect(select["aria-invalid"]).to eq("true")
      expect(select["aria-describedby"]).to eq("brief-client_id-error brief-client_id-hint")
      expect(select.css("option").map(&:text)).not_to include("Ajeno")
      # What was typed stays.
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("training_program")
      expect(page.at_css("input[name='brief[weeks]']")["value"]).to eq("4")
      expect(page.at_css("input[name='brief[injury_areas][]'][value=rodilla]")["checked"]).to be_present
    end

    it "shows the block fields' errors next to them" do
      sign_in_coach(coach)

      post base, params: { brief: { kind: "training_program", sport: "trail", weeks: 40, days_per_week: 9,
                                    session_minutes: 5 } }

      expect(response).to have_http_status(:unprocessable_content)
      %w[weeks days_per_week session_minutes].each do |attribute|
        expect(page.at_css("input[name='brief[#{attribute}]']")["aria-invalid"]).to eq("true")
        expect(page.at_css("#brief-#{attribute}-error")).to be_present
      end
    end
  end

  describe "the block generation card" do
    let(:program) { create(:block, :program, organization: organization, source: "ai", name: "Trail 50 km", created_by: coach) }

    it "lists the differences with the brief, translated, and the new library drafts" do
      exercise = create(:exercise, organization: organization, status: "draft", name: "Subida en escalón",
                                   ai_origin: { "model" => "fake" })
      generation = finished_block_generation(
        block: program, status: "partial", item_ids: [ exercise.id ],
        warnings: [ { "code" => "volume_jump", "params" => { "week" => 3 } },
                    { "code" => "sets_above_level", "params" => { "session" => "Fuerza", "exercise" => "Sentadilla",
                                                                  "sets" => 6, "max" => 4 } } ],
        rejected: [ { "index" => 0, "name" => "Sentadilla", "reasons" => %w[injury] } ]
      )
      sign_in_coach(coach)

      get "#{base}/#{generation.id}"

      review = frame_for(generation).at_css("section.ai-review")
      expect(review.at_css("h4").text.squish).to eq(t("backoffice.ai.card.review.title", count: 2))
      expect(review.css("li").map { |item| item.text.squish }).to eq([
        t("ai.warnings.volume_jump", week: 3),
        t("ai.warnings.sets_above_level", session: "Fuerza", exercise: "Sentadilla", sets: 6, max: 4)
      ])
      expect(page.at_css("[data-ai-block-summary]").text).to include(t("backoffice.ai.card.new_items.exercise", count: 1))
      expect(page.at_css("a[href='/admin/panel/library/exercises/#{exercise.id}/edit']").text).to include("Subida en escalón")
      expect(page.at_css("details.ai-rejected").text).to include(t("ai.rejection_reasons.injury"))
    end

    it "falls back to a generic text for an unknown or broken warning" do
      generation = finished_block_generation(block: program, warnings: [ { "code" => "volume_jump", "params" => {} },
                                                                         { "code" => "bogus" } ])
      sign_in_coach(coach)

      get "#{base}/#{generation.id}"

      expect(page.css(".ai-review li").map(&:text).uniq).to eq([ t("backoffice.ai.card.review.unknown") ])
    end

    it "says when the generated block was deleted" do
      generation = finished_block_generation(block: nil)
      sign_in_coach(coach)

      get "#{base}/#{generation.id}"

      expect(page.at_css(".ai-muted-note").text).to eq(t("backoffice.ai.card.block_deleted"))
      expect(page.at_css("[data-ai-block-result]")).to be_nil
    end

    it "titles a nutrition day by its kcal and says when a client is no longer in reach" do
      generation = create(:ai_generation, organization: organization, kind: "nutrition_day", count: 1, status: "running",
                                          brief: { "kcal" => 2200, "meals_per_day" => 4, "diet" => %w[gluten_free],
                                                   "excluded_allergens" => [], "client_id" => SecureRandom.uuid })
      sign_in_coach(coach)

      get base

      frame = frame_for(generation)
      expect(frame.at_css("[data-ai-generation-title]").text).to eq(t("backoffice.ai.card.block_title.nutrition_day", kcal: "2.200"))
      expect(frame.css(".ai-brief-chip").map { |chip| chip.text.squish })
        .to eq([ t("backoffice.ai.card.meals_per_day", count: 4), t("backoffice.values.recipe_tag.gluten_free"),
                 t("backoffice.ai.card.for_a_client") ])
      expect(frame["data-controller"]).to eq("ai-generation-poll")
    end

    it "loads the cards of the list with a bounded number of queries" do
      create_list(:block, 3, :program, organization: organization, source: "ai").each do |block|
        finished_block_generation(block: block)
      end
      sign_in_coach(coach)
      get base # warm up

      queries = 0
      counter = ->(*, payload) { queries += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get base }
      few = queries

      create_list(:block, 5, :program, organization: organization, source: "ai").each do |block|
        finished_block_generation(block: block)
      end
      queries = 0
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get base }

      expect(queries).to eq(few)
    end
  end

  describe "blocks list and editor" do
    it "offers «Generar con IA» preselecting the tab's kind (a diet day for meals)" do
      sign_in_coach(coach)

      { "training_session" => "training_session", "training_program" => "training_program",
        "nutrition_week" => "nutrition_week", "meal" => "nutrition_day" }.each do |tab, kind|
        get "/admin/panel/blocks", params: { kind: tab }
        link = page.at_css("a[href='#{base}?kind=#{kind}']")
        expect(link.text.squish).to eq(t("backoffice.panel.ai.library_button")), "tab #{tab}"
      end
    end

    it "hides the button from a role without generate_ai" do
      allow(Organizations::PermissionMatrix).to receive(:allowed?).and_call_original
      allow(Organizations::PermissionMatrix).to receive(:allowed?).with("coach", :generate_ai).and_return(false)
      sign_in_coach(coach)

      get "/admin/panel/blocks"

      expect(response).to have_http_status(:ok)
      expect(page.css("a[href^='#{base}?kind=']")).to be_empty
    end

    it "marks AI blocks with the IA badge in the list and the editor, with the review note while a draft" do
      ai_block = create(:block, organization: organization, source: "ai", name: "Sesión IA")
      manual = create(:block, organization: organization, name: "Sesión manual")
      published = create(:block, :published, organization: organization, source: "ai", name: "Sesión IA publicada")
      sign_in_coach(owner)

      get "/admin/panel/blocks", params: { kind: "training_session" }
      expect(page.at_css("li##{dom_id(ai_block)} .ai-badge")["title"]).to eq(t("backoffice.ai.badge_title"))
      expect(page.at_css("li##{dom_id(manual)} .ai-badge")).to be_nil
      expect(page.css("#blocks-list .ai-badge").size).to eq(2)

      get "/admin/panel/blocks/#{manual.id}/edit"
      expect(page.at_css(".ai-badge")).to be_nil
      expect(page.at_css("#block-ai-note")).to be_nil

      get "/admin/panel/blocks/#{published.id}/edit"
      expect(page.at_css("header .ai-badge")).to be_present
      expect(page.at_css("#block-ai-note")).to be_nil
    end
  end

  # Test-engineer audit (NUTRI-056): every role of the `generate_ai` cell end
  # to end, the drafts under `edit_library`, support mode and the client's
  # reach per role.
  describe "permission matrix" do
    let(:assistant) { create(:membership, :assistant, organization: organization).user }
    let(:session_brief) { { kind: "training_session", sport: "trail", level: "intermediate" } }

    before do
      %w[core back arms].each_with_index do |group, index|
        create(:exercise, name: "Trail #{index}", sport: "trail", muscle_group: group)
      end
    end

    def generate_as(user, brief = session_brief)
      sign_in_coach(user)
      post base, params: { brief: brief }
      expect(response).to have_http_status(:see_other)
      perform_enqueued_jobs(only: AiGenerationJob)
      AiGeneration.last
    end

    def session_rows(block)
      block.block_exercises.map { |row| { exercise_id: row.exercise_id, sets: row.sets.to_s } }
    end

    %i[owner coach assistant].each do |role|
      it "lets an #{role} generate a block: a draft of their own that opens in the editor" do
        user = public_send(role)
        generation = generate_as(user)

        expect(generation).to have_attributes(user: user, kind: "training_session", status: "succeeded")
        expect(generation.block).to have_attributes(status: "draft", source: "ai", created_by_id: user.id,
                                                    organization_id: organization.id)
        get "/admin/panel/blocks/#{generation.block_id}/edit"
        expect(response).to have_http_status(:ok)
      end
    end

    it "lets an assistant edit the generated draft but never publish it" do
      block = generate_as(assistant).block

      patch "/admin/panel/blocks/#{block.id}", params: { block: {
        name: "Mi sesión", version: block.version.to_s, exercises: session_rows(block)
      } }
      expect(response).to redirect_to("/admin/panel/blocks/#{block.id}/edit")
      expect(block.reload).to have_attributes(name: "Mi sesión", status: "draft")

      patch "/admin/panel/blocks/#{block.id}", params: { block: {
        name: "Mi sesión", version: block.version.to_s, status: "published", exercises: session_rows(block)
      } }
      expect(response).to have_http_status(:forbidden)
      expect(block.reload.status).to eq("draft")
    end

    it "answers 403 to a role without generate_ai for a block brief and queues nothing" do
      allow(Organizations::PermissionMatrix).to receive(:allowed?).and_call_original
      allow(Organizations::PermissionMatrix).to receive(:allowed?).with("assistant", :generate_ai).and_return(false)
      sign_in_coach(assistant)

      expect { post base, params: { brief: session_brief } }.not_to change(AiGeneration, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "generates as the owner in staff support mode: the admin on the generation, no author on the block, no notice" do
      link = active_client(name: "Laura Gómez")
      admin = create(:admin)
      sign_in admin, scope: :admin
      post "/admin/organizations/#{organization.id}/support"

      post base, params: { brief: session_brief.merge(client_id: link.id) }
      expect(response).to have_http_status(:see_other)
      perform_enqueued_jobs(only: AiGenerationJob)

      generation = AiGeneration.last
      expect(generation).to have_attributes(organization: organization, user: nil, admin: admin, status: "succeeded")
      expect(generation.brief).to include("client_id" => link.id)
      expect(generation.block).to have_attributes(created_by_id: nil, status: "draft", source: "ai")
      expect(Notice.count).to eq(0)
    end

    it "takes a client in the actor's reach only: own (coach), assigned (assistant), any (owner)" do
      own = active_client(name: "Propio")
      foreign = active_client(name: "De otro", coach_user: create(:membership, organization: organization).user)
      create(:coach_client_assistant, coach_client: own, assistant: assistant)

      { coach => { own => 303, foreign => 422 }, assistant => { own => 303, foreign => 422 },
        owner => { own => 303, foreign => 303 } }.each do |user, outcomes|
        sign_in_coach(user)
        outcomes.each do |link, status|
          post base, params: { brief: session_brief.merge(client_id: link.id) }
          expect(response.status).to eq(status), "#{user.memberships.first.role} → #{link.client.name}"
        end
      end
      expect(AiGeneration.pluck(:user_id)).to contain_exactly(coach.id, assistant.id, owner.id, owner.id)
    end

    it "answers 404 for another organization's block generation" do
      generation = create(:ai_generation, organization: other_organization, kind: "training_session", count: 1,
                                          status: "succeeded", block: create(:block, organization: other_organization))
      sign_in_coach(owner)

      get "#{base}/#{generation.id}"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "staff AI review" do
    before { sign_in create(:admin), scope: :admin }

    it "offers library items only (blocks need an organization)" do
      get "/admin/ai_review", params: { kind: "training_program" }

      expect(response).to have_http_status(:ok)
      expect(page.css("input[type=radio][name='brief[kind]']").pluck("value")).to eq(AiGeneration::ITEM_KINDS)
      expect(page.at_css("input[name='brief[kind]'][checked]")["value"]).to eq("exercise")
      expect(page.css("#ai-brief-form .ai-kind-group").size).to eq(1)
      %w[weeks days_per_week session_minutes kcal meals_per_day client_id].each do |attribute|
        expect(page.at_css("[name='brief[#{attribute}]']")).to be_nil, attribute
      end
      expect(page.at_css("input[name='brief[injury_areas][]']")).to be_nil
      expect(page.at_css(".ai-block-hint")).to be_nil
    end

    it "refuses a block brief sent anyway with the kind error (422)" do
      expect { post "/admin/ai_review/generations", params: { brief: program_brief } }.not_to change(AiGeneration, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#brief-kind-error").text).to include(t("activemodel.errors.models.ai/brief.organization_only"))
    end
  end
end
