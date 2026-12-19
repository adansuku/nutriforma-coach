# frozen_string_literal: true

require "rails_helper"

# NUTRI-053 (operations): on a client's calendar in the coach panel, the
# header actions, the saved blocks side panel, apply / copy / engine draft
# through a dry-run preview in the dialog, undo, history + reapply and item
# moves. Scope first (another organization or out of reach → 404), then
# ClientCalendarPolicy (writes need assign_plans → 403 page).
RSpec.describe "Coach panel client calendar operations", type: :request do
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

  def flash_text
    follow_redirect!
    page.at_css("[role=status], [role=alert]")&.text.to_s.squish
  end

  def apply_now(block, starts_on: monday, **options)
    Calendar::ApplyBlock.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                             starts_on: starts_on, **options).call
  end

  def sessions_of(user = client)
    Session.joins(:training_plan).where(training_plans: { user_id: user.id })
  end

  def meals_of(user = client)
    Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: user.id })
  end

  def with_allergen(recipe, allergen)
    create(:recipe_food, recipe: recipe, food: create(:food, allergens: [ allergen ]))
    recipe
  end

  describe "calendar page" do
    it "offers the operations to who may write, in the week view" do
      strength
      foreign = session_block(create(:organization), name: "Bloque ajeno")
      sign_in_coach(coach)

      get base, params: { date: "2026-12-21" }

      actions = page.at_css("#calendar-actions")
      expect(actions.at_css("a#calendar-apply-button")["href"])
        .to eq("#{base}/apply/new?date=2026-12-21&starts_on=2026-12-21")
      expect(actions.at_css("a#calendar-apply-button")["data-turbo-frame"]).to eq("calendar_dialog")
      duplicate = actions.at_css("form#calendar-duplicate-week")
      expect(duplicate["action"]).to eq("#{base}/copy")
      expect(duplicate.css("input[type=hidden]").to_h { |i| [ i["name"], i["value"] ] })
        .to include("from" => "2026-12-21", "to" => "2026-12-27", "weeks" => "1", "scope" => "all")
      expect(actions.at_css("a#calendar-copy-week")["href"]).to eq("#{base}/copy/new?date=2026-12-21")
      expect(actions.at_css("form#calendar-engine-draft")["action"]).to eq("#{base}/engine_draft")
      expect(actions.at_css("form#calendar-undo button")["disabled"]).to be_present
      expect(actions.at_css("a#calendar-history-link")["href"]).to eq("#{base}/operations?date=2026-12-21")
      expect(page.at_css("dialog#calendar-dialog turbo-frame#calendar_dialog")).to be_present
      expect(page.css("#calendar-blocks-list li").map { |li| li.at_css("span.block").text }).to eq([ "Fuerza A" ])
      expect(response.body).not_to include(foreign.name)
      expect(page.at_css("form#calendar-move-form")).to be_present
    end

    it "starts «Aplicar bloque» today in the current week" do
      sign_in_coach(coach)

      get base

      expect(page.at_css("a#calendar-apply-button")["href"]).to eq("#{base}/apply/new?starts_on=2026-12-16")
    end

    it "enables «Deshacer» naming the latest operation" do
      apply_now(strength)
      sign_in_coach(coach)

      get base

      button = page.at_css("form#calendar-undo button")
      expect(button["disabled"]).to be_nil
      expect(button["aria-label"]).to include(I18n.t("backoffice.panel.calendar.history.kinds.apply"), "Fuerza A")
    end

    it "leaves the week tools out of the month view" do
      sign_in_coach(coach)

      get base, params: { view: "month" }

      expect(page.at_css("#calendar-apply-button")).to be_present
      expect(page.at_css("#calendar-duplicate-week, #calendar-copy-week, #calendar-engine-draft")).to be_nil
    end

    it "makes cards not completed draggable with move controls; completed ones stay put" do
      result = apply_now(training_week(organization, { 0 => strength, 2 => session_block(organization, name: "Fuerza B") }))
      session_a, session_b = Session.where(calendar_operation_id: result.operation.id).order(:day).to_a
      create(:completion, user: client, kind: "session", entity_id: session_b.id, plan_id: session_b.training_plan_id)
      sign_in_coach(coach)

      get base, params: { date: "2026-12-21" }

      card = page.at_css("li#session_#{session_a.id}")
      expect(card["draggable"]).to eq("true")
      expect(card.css(".calendar-item-actions form").map { |f| f["action"] }.uniq).to eq([ "#{base}/move" ])
      up, down = card.css(".calendar-item-actions button.calendar-item-btn")
      expect(up["disabled"]).to be_present # first of its day
      expect(down["disabled"]).to be_present # and the last
      expect(card.at_css("input[type=date][name=to_date]")["value"]).to eq("2026-12-21")
      done = page.at_css("li#session_#{session_b.id}")
      expect(done["draggable"]).to be_nil
      # only «Comentar» (NUTRI-060), no move controls
      expect(done.at_css(".calendar-item-move, form")).to be_nil
      expect(done.css(".calendar-item-actions a").map { |a| a["data-calendar-item-comment"] }).to eq([ "" ])
    end

    it "shows an assistant only the history and the export" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      get base

      expect(page.css("#calendar-actions a, #calendar-actions button").map { |el| el["id"] }).to eq(%w[calendar-history-link calendar-export-link])
      expect(page.at_css("#calendar-aside")).to be_nil
      expect(page.css("main form")).to be_empty
      expect(page.css("[draggable]")).to be_empty
    end

    it "shows only the history and the export when the engine manages the plans" do
      link.update!(engine_plans: true)
      sign_in_coach(coach)

      get base

      expect(page.css("#calendar-actions a, #calendar-actions button").map { |el| el["id"] }).to eq(%w[calendar-history-link calendar-export-link])
      expect(page.css("main form")).to be_empty
    end
  end

  describe "GET blocks (side panel)" do
    let!(:meal) { create(:block, :meal, organization: organization, name: "Desayuno base") }
    let!(:program) { create(:block, :program, organization: organization, name: "Programa base") }

    before do
      strength
      create(:block, organization: create(:organization), name: "Ajeno")
      sign_in_coach(coach)
    end

    def names
      page.css("#calendar-blocks-list li span.block").map(&:text)
    end

    it "lists the organization's blocks in the list's Turbo Frame" do
      get "#{base}/blocks", headers: { "Turbo-Frame" => "calendar_blocks" }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("turbo-frame#calendar_blocks")).to be_present
      expect(names).to eq([ "Desayuno base", "Fuerza A", "Programa base" ])
      row = page.at_css("li#calendar-block-#{program.id}")
      expect(row["draggable"]).to eq("true")
      expect(row.at_css("a")["href"]).to eq("#{base}/apply/new?block_id=#{program.id}&starts_on=2026-12-16")
    end

    it "follows the calendar's filter, a kind and a search" do
      get "#{base}/blocks", params: { filter: "training" }
      expect(names).to eq([ "Fuerza A", "Programa base" ])

      get "#{base}/blocks", params: { filter: "nutrition" }
      expect(names).to eq([ "Desayuno base" ])

      get "#{base}/blocks", params: { filter: "training", kind: "training_program" }
      expect(names).to eq([ "Programa base" ])

      get "#{base}/blocks", params: { filter: "nutrition", kind: "training_program" }
      expect(names).to eq([ "Desayuno base" ])

      get "#{base}/blocks", params: { q: "fuerza" }
      expect(names).to eq([ "Fuerza A" ])

      get "#{base}/blocks", params: { q: "zzz" }
      expect(page.at_css("#calendar-blocks-empty").text).to include("zzz")
    end

    it "offers the side panel's kind chips of the filter on the calendar" do
      get base, params: { filter: "nutrition", date: "2027-01-06" }

      expect(page.css("#calendar-blocks-search input[name=kind]").map { |i| i["value"] }).to eq([ "", *Block::NUTRITION_KINDS ])
      expect(page.css("#calendar-blocks-search input[type=hidden]").to_h { |i| [ i["name"], i["value"] ] })
        .to eq("date" => "2027-01-06", "filter" => "nutrition")
      # The list keeps the week shown: «Aplicar» starts on its Monday.
      get "#{base}/blocks", params: { filter: "nutrition", date: "2027-01-06", q: "desayuno" }
      expect(page.at_css("#calendar-blocks-list a")["href"])
        .to eq("#{base}/apply/new?block_id=#{meal.id}&date=2027-01-06&filter=nutrition&starts_on=2027-01-04")
    end

    it "is 403 for an assistant" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      get "#{base}/blocks"

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "apply" do
    before { sign_in_coach(coach) }

    it "renders the form in the dialog's frame with the block and date preset" do
      get "#{base}/apply/new", params: { block_id: strength.id, starts_on: "2026-12-23", date: "2026-12-21" },
                               headers: { "Turbo-Frame" => "calendar_dialog" }

      expect(response).to have_http_status(:ok)
      form = page.at_css("turbo-frame#calendar_dialog form#calendar-apply-form")
      expect(form["action"]).to eq("#{base}/apply")
      expect(form.at_css("select[name=block_id] option[selected]")["value"]).to eq(strength.id)
      expect(form.at_css("input[name=starts_on]")["value"]).to eq("2026-12-23")
      expect(form.css("input[name=range]").map { |i| i["value"] }).to eq(%w[once week until])
      expect(form.at_css("input[name=range][checked]")["value"]).to eq("once")
      expect(form.css("input[name='weekdays[]']").map { |i| i["value"] }).to eq(%w[1 2 3 4 5 6 7])
      expect(form.css("input[name=mode]").map { |i| i["value"] }).to eq(%w[replace append])
      expect(form.css("select[name=meal_type] option").map { |o| o["value"] }).to eq([ "", *Meal::TYPES ])
      expect(form.at_css("input[name=date]")["value"]).to eq("2026-12-21")
      expect(page.at_css("#calendar-dialog-title").text).to eq(I18n.t("backoffice.panel.calendar.apply.title"))
    end

    it "invites to create blocks when the organization has none" do
      get "#{base}/apply/new"

      expect(page.at_css("#calendar-apply-no-blocks a")["href"]).to eq("/admin/panel/blocks")
    end

    it "previews without writing: counts, conflicts (replaced / completed kept) and the confirm step" do
      existing = apply_now(session_block(organization, name: "Rodaje"))
      rows = Session.where(calendar_operation_id: existing.operation.id).to_a
      apply_now(session_block(organization, name: "Hecha"), mode: "append")
      done = sessions_of.find_by!(name: "Hecha")
      create(:completion, user: client, kind: "session", entity_id: done.id, plan_id: done.training_plan_id)

      expect do
        post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-21", range: "once", mode: "replace",
                                        date: "2026-12-21", filter: "training" }
      end.not_to change { [ Session.count, CalendarOperation.count ] }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("#calendar-dialog-title").text).to include("Fuerza A")
      counts = page.css("#calendar-preview-counts li").map { |li| li.text.squish }
      expect(counts).to eq([ "1 sesión", "0 comidas", "0 planes semanales nuevos" ])
      expect(page.at_css("#calendar-preview-removed").text).to include("1 sesión sustituida")
      conflict = page.at_css("#calendar-preview-conflicts li[data-date='2026-12-21']")
      expect(conflict.text.squish).to include("Rodaje", I18n.t("backoffice.panel.calendar.preview.states.replaced"),
                                              "Hecha", I18n.t("backoffice.panel.calendar.preview.states.kept_completed"))
      expect(rows.size).to eq(1)

      confirm = page.at_css("form#calendar-confirm-form")
      expect(confirm["action"]).to eq("#{base}/apply")
      expect(confirm["data-turbo-frame"]).to eq("_top")
      expect(confirm.css("input[type=hidden]").to_h { |i| [ i["name"], i["value"] ] })
        .to include("block_id" => strength.id, "starts_on" => "2026-12-21", "range" => "once", "mode" => "replace",
                    "confirm" => "1", "date" => "2026-12-21", "filter" => "training")
      expect(confirm.at_css("button#calendar-confirm")["disabled"]).to be_nil
      expect(page.at_css("a#calendar-preview-back")["href"]).to include("#{base}/apply/new?", "block_id=#{strength.id}")
    end

    it "lists warnings and blocks the confirm step on an allergen" do
      create(:profile, user: client, diet_prefs: %w[vegan], allergies: %w[marisco])
      salmon = with_allergen(create(:recipe, name: "Salmón", tags: []), "marisco")
      rice = create(:recipe, name: "Arroz", tags: [])
      day = recipe_block(organization, "nutrition_day", [ { recipe: salmon, meal_type: "dinner" },
                                                          { recipe: rice, meal_type: "lunch" } ], name: "Día pescado")

      post "#{base}/apply", params: { block_id: day.id, starts_on: "2026-12-21" }

      expect(response).to have_http_status(:ok)
      expect(page.at_css("#calendar-preview-blocked").text).to include("Salmón", "marisco")
      expect(page.css("#calendar-preview-warnings li[data-code=diet_mismatch]").map(&:text))
        .to include(I18n.t("calendar.warnings.diet_mismatch", recipe: "Arroz"))
      expect(page.at_css("button#calendar-confirm")["disabled"]).to be_present
      expect(meals_of.count).to eq(0)
    end

    it "refuses a forced confirm with an allergen: alert, nothing written" do
      create(:profile, user: client, allergies: %w[marisco])
      salmon = with_allergen(create(:recipe, name: "Salmón"), "marisco")
      day = recipe_block(organization, "nutrition_day", [ { recipe: salmon, meal_type: "dinner" } ])

      post "#{base}/apply", params: { block_id: day.id, starts_on: "2026-12-21", confirm: "1" }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(base)
      expect(flash_text).to include("Salmón")
      expect(meals_of.count).to eq(0)
    end

    it "applies on confirm and goes to the starts_on week with a summary and «Deshacer»" do
      post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-23", range: "once", confirm: "1",
                                      filter: "training" }

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("#{base}?date=2026-12-23&filter=training")
      operation = CalendarOperation.sole
      expect(operation).to have_attributes(kind: "apply", block_id: strength.id, performed_by_id: coach.id)
      expect(sessions_of.pluck(:name)).to eq([ "Fuerza A" ])
      follow_redirect!
      notice = page.at_css("#calendar-flash")
      expect(notice.text.squish).to include("«Fuerza A» aplicado", "1 sesión", "1 plan semanal nuevo")
      expect(notice.at_css("form")["action"]).to eq("#{base}/undo")
      expect(page.at_css("#calendar-day-2026-12-23 li[data-item-type=session]")).to be_present
    end

    it "repeats the block over the whole week on the chosen weekdays" do
      post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-21", range: "week",
                                      weekdays: %w[1 3 5], confirm: "1" }

      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 2, monday + 4 ])
    end

    it "repeats it until a date, and asks for the date when «Hasta…» comes without one" do
      post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-21", range: "until", until: "2026-12-23",
                                      confirm: "1" }
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 1, monday + 2 ])

      post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-21", range: "until" },
                            headers: { "Turbo-Frame" => "calendar_dialog" }
      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("turbo-frame#calendar_dialog #calendar-dialog-error").text)
        .to eq(I18n.t("errors.calendar.invalid_dates"))
      expect(page.at_css("form#calendar-apply-form input[name=range][value=until]")["checked"]).to be_present
    end

    it "gives the rows of a meal block the meal type picked" do
      meal = recipe_block(organization, "meal", [ { recipe: create(:recipe, name: "Tortilla") } ], name: "Cena ligera")

      post "#{base}/apply", params: { block_id: meal.id, starts_on: "2026-12-21", meal_type: "dinner", confirm: "1" }

      expect(meals_of.pluck(:type)).to eq([ "dinner" ])
    end

    it "shows the error in the dialog without a block" do
      post "#{base}/apply", params: { starts_on: "2026-12-21" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-dialog-error").text).to eq(I18n.t("errors.calendar.block_required"))
    end

    it "is 404 for a block of another organization" do
      foreign = session_block(create(:organization))

      post "#{base}/apply", params: { block_id: foreign.id, starts_on: "2026-12-21", confirm: "1" }

      expect(response).to have_http_status(:not_found)
      expect(Session.count).to eq(0)
    end
  end

  describe "permissions and states of the writes" do
    let(:writes) do
      [ [ :get, "#{base}/apply/new", {} ],
        [ :post, "#{base}/apply", { block_id: strength.id, starts_on: "2026-12-21", confirm: "1" } ],
        [ :get, "#{base}/copy/new", {} ],
        [ :post, "#{base}/copy", { from: "2026-12-14", to: "2026-12-20", weeks: "1", confirm: "1" } ],
        [ :post, "#{base}/engine_draft", { starts_on: "2026-12-21", confirm: "1" } ],
        [ :post, "#{base}/move", { type: "session", id: SecureRandom.uuid, to_date: "2026-12-22" } ],
        [ :post, "#{base}/undo", {} ] ]
    end

    it "is 403 for an assigned assistant" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      writes.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to have_http_status(:forbidden), "#{verb} #{path}"
      end
    end

    it "is 404 for another coach's client and another organization's" do
      sign_in_coach(create(:membership, organization: organization).user)
      writes.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to have_http_status(:not_found), "#{verb} #{path}"
      end

      foreign = create(:coach_client, :active, organization: create(:organization))
      sign_in_coach(owner)
      post "/admin/panel/clients/#{foreign.id}/calendar/undo"
      expect(response).to have_http_status(:not_found)
    end

    it "sends an archived link back to the client's file" do
      link.update!(status: "archived", archived_at: Time.current)
      sign_in_coach(coach)

      writes.each do |verb, path, params|
        public_send(verb, path, params: params)
        expect(response).to redirect_to("/admin/panel/clients/#{link.id}"), "#{verb} #{path}"
      end
    end

    it "refuses every write while the engine manages the plans: alert, nothing written" do
      apply_now(strength)
      link.update!(engine_plans: true)
      sign_in_coach(coach)

      expect do
        writes.reject { |verb, _path, _params| verb == :get }.each do |_verb, path, params|
          post path, params: params
          expect(response).to have_http_status(:see_other), path
          expect(flash[:alert]).to eq(I18n.t("errors.calendar.engine_plans_enabled")), path
        end
      end.not_to change { [ Session.count, CalendarOperation.count, CalendarOperation.not_undone.count ] }
    end
  end

  describe "copy" do
    before do
      apply_now(strength, starts_on: monday)
      sign_in_coach(coach)
    end

    it "renders the form for the week shown, scope from the filter" do
      get "#{base}/copy/new", params: { date: "2026-12-23", filter: "training" }

      form = page.at_css("form#calendar-copy-form")
      fields = form.css("input[type=hidden]").to_h { |i| [ i["name"], i["value"] ] }
      expect(fields).to include("from" => "2026-12-21", "to" => "2026-12-27", "filter" => "training")
      expect(form.at_css("input[name=weeks]")["value"]).to eq("1")
      expect(form.css("input[name='dates[]']").size).to eq(CalendarCopyForm::DATE_INPUTS)
      expect(form.at_css("input[name=scope][checked]")["value"]).to eq("training")
    end

    it "duplicates the week: preview first, then the next week" do
      params = { from: "2026-12-21", to: "2026-12-27", target_mode: "weeks", weeks: "1", scope: "all",
                 date: "2026-12-21" }

      expect { post "#{base}/copy", params: params }.not_to change(Session, :count)
      expect(page.at_css("#calendar-dialog-title").text).to eq(I18n.t("backoffice.panel.calendar.preview.titles.copy"))
      expect(page.at_css(".calendar-dialog-header p").text).to include("28 dic")
      expect(page.css("#calendar-preview-counts li").first.text.squish).to eq("1 sesión")

      post "#{base}/copy", params: params.merge(confirm: "1")

      expect(response).to redirect_to("#{base}?date=2026-12-28")
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 7 ])
      expect(CalendarOperation.where(kind: "copy").count).to eq(1)
      expect(flash_text).to include("Semana copiada", "1 sesión")
    end

    it "copies to the next N weeks or to typed dates" do
      post "#{base}/copy", params: { from: "2026-12-21", to: "2026-12-27", weeks: "3", confirm: "1" }
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 7, monday + 14, monday + 21 ])

      post "#{base}/copy", params: { from: "2026-12-21", to: "2026-12-27", target_mode: "dates",
                                     dates: [ "2027-02-01", "", "2027-03-01" ], scope: "training", confirm: "1" }
      expect(dated_sessions(client).map(&:first)).to include(Date.new(2027, 2, 1), Date.new(2027, 3, 1))
    end

    it "shows the service's error in the dialog" do
      post "#{base}/copy", params: { from: "2026-12-21", to: "2026-12-27", weeks: "0" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-dialog-error").text)
        .to eq(I18n.t("errors.calendar.invalid_targets", max: Calendar::CopyRange::MAX_TARGETS))
      expect(page.at_css("form#calendar-copy-form")).to be_present
    end
  end

  describe "engine draft" do
    before { sign_in_coach(coach) }

    it "previews the engine's week, then writes it on confirm" do
      seed_catalog!
      create(:profile, user: client, sport: "trail", days_per_week: 4, equipment: "gym")

      expect do
        post "#{base}/engine_draft", params: { starts_on: "2026-12-21", scope: "training", date: "2026-12-21" }
      end.not_to change(Session, :count)
      expect(response).to have_http_status(:ok)
      expect(page.css("#calendar-preview-counts li").first.text.squish).to eq("4 sesiones")
      expect(page.at_css("form#calendar-confirm-form input[name=scope]")["value"]).to eq("training")
      expect(page.at_css("a#calendar-preview-back")).to be_nil

      post "#{base}/engine_draft", params: { starts_on: "2026-12-21", scope: "training", confirm: "1" }

      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(sessions_of.pluck(:origin).uniq).to eq([ "engine" ])
      expect(CalendarOperation.sole.kind).to eq("engine_draft")
    end

    it "explains in the dialog why the engine cannot propose" do
      post "#{base}/engine_draft", params: { starts_on: "2026-12-21" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(page.at_css("#calendar-dialog-error").text).to eq(I18n.t("errors.calendar.profile_required"))
    end
  end

  describe "undo" do
    before { sign_in_coach(coach) }

    it "undoes the latest operation with a summary" do
      apply_now(strength)

      post "#{base}/undo", params: { date: "2026-12-21", filter: "training" }

      expect(response).to redirect_to("#{base}?date=2026-12-21&filter=training")
      expect(CalendarOperation.sole).to be_undone
      expect(sessions_of.count).to eq(0)
      expect(flash_text).to include("Bloque aplicado deshecho", "1 elemento borrado")
    end

    it "warns when there is nothing to undo" do
      post "#{base}/undo"

      expect(response).to redirect_to(base)
      expect(flash_text).to eq(I18n.t("errors.calendar.nothing_to_undo"))
    end
  end

  describe "history and reapply" do
    let!(:applied) { apply_now(strength).operation }
    let!(:copied) do
      travel 1.minute
      Calendar::CopyRange.new(organization: organization, coach_client: link, performed_by: nil, from: monday,
                              to: monday + 6, targets: [ monday + 7 ]).call.operation
    end

    it "lists the operations, latest first, with «Reaplicar» on the reapplicable ones" do
      sign_in_coach(coach)

      get "#{base}/operations", headers: { "Turbo-Frame" => "calendar_dialog" }

      expect(response).to have_http_status(:ok)
      items = page.css("turbo-frame#calendar_dialog #calendar-history > li")
      expect(items.map { |li| li["id"] }).to eq([ "calendar_operation_#{copied.id}", "calendar_operation_#{applied.id}" ])
      expect(items.last.text.squish).to include("Bloque aplicado · Fuerza A", "21 de diciembre", "1 sesión", coach.name)
      expect(items.first.text.squish).to include(I18n.t("backoffice.panel.calendar.history.support_author"))
      expect(items.last.at_css("form")["action"]).to eq("#{base}/operations/#{applied.id}/reapply")
      expect(items.last.at_css("form")["data-turbo-frame"]).to eq("_top")
      expect(items.first.at_css("form")).to be_nil
    end

    it "marks undone operations" do
      Calendar::UndoOperation.new(organization: organization, coach_client: link).call
      sign_in_coach(coach)

      get "#{base}/operations"

      expect(page.at_css("#calendar_operation_#{copied.id}").text).to include(I18n.t("backoffice.panel.calendar.history.undone"))
    end

    it "lets an assigned assistant read it without «Reaplicar»" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      get "#{base}/operations"

      expect(response).to have_http_status(:ok)
      expect(page.css("#calendar-history > li").size).to eq(2)
      expect(page.css("#calendar-history form")).to be_empty
    end

    it "reapplies an apply with the block's current content" do
      sign_in_coach(coach)

      post "#{base}/operations/#{applied.id}/reapply"

      expect(response).to redirect_to("#{base}?date=2026-12-21")
      expect(CalendarOperation.find_by!(kind: "reapply").reapplied_from_id).to eq(applied.id)
      expect(flash_text).to include("«Fuerza A» reaplicado")
    end

    it "is 404 for an operation of another client and 403 for an assistant" do
      other = create(:coach_client, :active, organization: organization, coach: coach)
      foreign = Calendar::ApplyBlock.new(organization: organization, coach_client: other, block: strength,
                                         performed_by: coach, starts_on: monday).call.operation
      sign_in_coach(coach)
      post "#{base}/operations/#{foreign.id}/reapply"
      expect(response).to have_http_status(:not_found)

      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)
      post "#{base}/operations/#{applied.id}/reapply"
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "move" do
    let!(:session_ids) do
      operation = apply_now(training_week(organization, { 0 => [ strength, session_block(organization, name: "Core") ] })).operation
      Session.where(calendar_operation_id: operation.id).order(:position).pluck(:id)
    end

    before { sign_in_coach(coach) }

    it "moves a session to another date and back to the same calendar view" do
      post "#{base}/move", params: { type: "session", id: session_ids.first, to_date: "2026-12-24", date: "2026-12-21",
                                     filter: "training" }

      expect(response).to redirect_to("#{base}?date=2026-12-21&filter=training")
      expect(dated_sessions(client)).to eq([ [ monday, "Core" ], [ monday + 3, "Fuerza A" ] ])
      expect(CalendarOperation.where(kind: "move").count).to eq(1)
      follow_redirect!
      expect(page.at_css("#calendar-flash").text).to include("jueves, 24 de diciembre de 2026")
    end

    it "reorders within the day" do
      post "#{base}/move", params: { type: "session", id: session_ids.last, to_date: "2026-12-21", position: "0" }

      expect(dated_sessions(client).map(&:last)).to eq([ "Core", "Fuerza A" ])
      expect(flash_text).to include(I18n.t("backoffice.panel.calendar.flash.reordered"))
    end

    it "refuses to move what the client completed" do
      session = Session.find(session_ids.first)
      create(:completion, user: client, kind: "session", entity_id: session.id, plan_id: session.training_plan_id)

      post "#{base}/move", params: { type: "session", id: session.id, to_date: "2026-12-24" }

      expect(flash_text).to eq(I18n.t("errors.calendar.completed_item"))
      expect(dated_sessions(client).map(&:first).uniq).to eq([ monday ])
    end

    it "is 404 for an item of another client" do
      other = create(:coach_client, :active, organization: organization, coach: coach)
      foreign = Calendar::ApplyBlock.new(organization: organization, coach_client: other, block: strength,
                                         performed_by: coach, starts_on: monday).call.operation
      foreign_session = Session.find_by!(calendar_operation_id: foreign.id)

      post "#{base}/move", params: { type: "session", id: foreign_session.id, to_date: "2026-12-24" }

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "support mode" do
    before do
      create(:membership, :owner, organization: organization)
      sign_in create(:admin), scope: :admin
      post "/admin/organizations/#{organization.id}/support"
    end

    it "lets staff apply (no author; one support event, none for the preview)" do
      expect do
        post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-21" }
      end.not_to change(SupportEvent, :count)

      expect do
        post "#{base}/apply", params: { block_id: strength.id, starts_on: "2026-12-21", confirm: "1" }
      end.to change(SupportEvent, :count).by(1)

      operation = CalendarOperation.sole
      expect(operation.performed_by_id).to be_nil
      expect(SupportEvent.where(resource_type: "CalendarOperation").pluck(:resource_id, :action)).to eq([ [ operation.id, "create" ] ])
    end
  end
end
