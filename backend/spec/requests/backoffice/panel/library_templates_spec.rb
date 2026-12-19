# frozen_string_literal: true

require "rails_helper"

# NUTRI-114: «Plantillas de Nutriforma», the library tab with the published
# global blocks: list by sport with filters, read-only preview and «Duplicar
# en mis bloques» (a deep copy, in drafts).
RSpec.describe "Coach panel library templates", type: :request do
  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { member(:owner) }
  let(:coach) { member(:coach) }
  let(:assistant) { member(:assistant) }
  let(:base) { "/admin/panel/library/templates" }

  let(:volley) { create(:exercise, name: "Volea de derecha", sport: "padel") }
  let(:match_play) { create(:exercise, name: "Partido condicionado", sport: "padel") }
  let!(:technique) do
    create(:block, :global, name: "Técnica de pádel", sport: "padel", session_type: "technique", tags: [ "iniciación" ],
                            description: "Para afianzar los golpes").tap do |block|
      create(:block_exercise, block: block, exercise: volley, position: 0, sets: 3, reps: "12", rest_seconds: 120,
                              metrics: { "rpe" => 6 }, notes: "Alterna los lados")
      create(:block_exercise, block: block, exercise: match_play, position: 1, sets: nil, reps: nil, rounds: 2,
                              duration_seconds: 900, distance_m: 400, intensity: "Ritmo de partido", rest_seconds: 90)
    end
  end
  let!(:week) { global_composite("training_week", { 0 => technique, 3 => technique }, name: "Semana de pista", sport: "padel") }
  let!(:program) { global_composite("training_program", { 0 => week, 7 => week, 14 => week }, name: "Pretemporada", sport: "padel") }
  let!(:bag) { global_session(name: "Rondas de saco", sport: "boxing") }
  let(:oats) { create(:recipe, name: "Avena con fruta", kcal: 400, protein: 15, carbs: 60, fat: 10, tags: %w[vegetarian]) }
  let!(:day) do
    create(:block, :global, :nutrition_day, name: "Día tipo").tap do |block|
      create(:block_recipe, block: block, recipe: oats, servings: 1.25, meal_type: "breakfast", time: "08:00")
    end
  end
  let!(:diet_week) { global_composite("nutrition_week", { 1 => day }, name: "Semana tipo") }
  let!(:retired) { global_session(name: "Retirada", status: "draft", sport: "padel") }
  let!(:own) { create(:block, :published, organization: organization, name: "Bloque propio", sport: "padel") }

  def member(role)
    create(:membership, organization: organization, role: role.to_s).user
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def t(key, **)
    I18n.t("backoffice.panel.library.templates.#{key}", **)
  end

  def groups
    page.css("turbo-frame#library_list section").to_h do |section|
      [ section.at_css("h2").children.first.text.squish, section.css("li .template-name").map(&:text) ]
    end
  end

  def names
    groups.values.flatten
  end

  describe "GET /admin/panel/library/templates" do
    %i[owner coach assistant].each do |role|
      it "lists the published templates by sport, the diet last, for the #{role}" do
        sign_in_coach(public_send(role))
        get base

        expect(response).to have_http_status(:ok)
        expect(groups.to_a).to eq([ [ "Boxeo", [ "Rondas de saco" ] ],
                                    [ "Pádel", [ "Técnica de pádel", "Semana de pista", "Pretemporada" ] ],
                                    [ "Dieta", [ "Día tipo", "Semana tipo" ] ] ])
        expect(response.body).not_to include("Retirada", "Bloque propio")
        expect(page.at_css("turbo-frame [role=status]").text.squish).to eq(t("list.count", count: 6))
      end
    end

    it "marks its tab and the library in the nav" do
      sign_in_coach(coach)
      get base

      tabs = page.css("nav[aria-label='#{I18n.t('backoffice.panel.library.tabs.label')}'] a")
      expect(tabs.map { |a| [ a["href"], a["aria-current"] ] })
        .to eq([ [ "/admin/panel/library/exercises", nil ], [ "/admin/panel/library/recipes", nil ], [ base, "page" ] ])
      expect(page.css("nav a[aria-current='page']").pluck("href")).to include("/admin/panel/library/exercises")
    end

    it "shows kind, size, description, and the nutrition of a diet" do
      sign_in_coach(coach)
      get base

      row = ->(block) { page.at_css("li#block_#{block.id}").text.squish }
      expect(row.(technique)).to include("Sesión · 2 ejercicios", "Para afianzar los golpes")
      expect(row.(week)).to include("Semana · 2 sesiones")
      expect(row.(program)).to include("Programa · 3 semanas")
      expect(row.(day)).to include("500 kcal · P 18,8 g · C 75 g · G 12,5 g", "Día de dieta · 1 receta", "Vegetariano")
      expect(row.(diet_week)).to include("500 kcal media/día", "Semana de dieta · 1 día")
    end

    it "counts the whole length of a program made of programs" do
      nested = global_composite("training_program", { 0 => program, 21 => program }, name: "Temporada", sport: "padel")
      sign_in_coach(coach)
      get base, params: { q: "temporada", kind: "training_program" }

      expect(page.at_css("li#block_#{nested.id}").text.squish).to include("Programa · 6 semanas")
    end

    it "filters by sport, kind and search (accent-insensitive), together" do
      sign_in_coach(coach)

      { { sport: "padel" } => [ "Técnica de pádel", "Semana de pista", "Pretemporada" ],
        { kind: "training_week" } => [ "Semana de pista" ],
        { kind: "nutrition_day" } => [ "Día tipo" ],
        { q: "tecnica" } => [ "Técnica de pádel" ],
        { q: "", sport: "boxing", kind: "" } => [ "Rondas de saco" ],
        { sport: "padel", kind: "training_program", q: "pre" } => [ "Pretemporada" ],
        { sport: "unknown" } => [], { kind: "unknown" } => [] }.each do |filters, expected|
        get base, params: filters
        expect(response).to have_http_status(:ok)
        expect(names).to eq(expected), filters.inspect
      end
    end

    it "keeps the chosen filters in the form and in the preview links" do
      sign_in_coach(coach)
      get base, params: { sport: "padel", kind: "training_week", q: "pista" }

      form = page.at_css("form[role=search][action='#{base}'][data-turbo-frame=library_list][data-turbo-action=advance]")
      expect(form.at_css("input[name=q]")["value"]).to eq("pista")
      expect(form.css("option[selected]").pluck("value")).to eq(%w[padel training_week])
      expect(form.at_css("button[type=submit]")).to be_present
      expect(page.at_css("li#block_#{week.id} a")["href"])
        .to eq("#{base}/#{week.id}?kind=training_week&q=pista&sport=padel")
    end

    it "answers a Turbo Frame request with the list only" do
      sign_in_coach(coach)
      get base, params: { sport: "boxing" }, headers: { "Turbo-Frame" => "library_list" }

      expect(names).to eq([ "Rondas de saco" ])
      expect(page.at_css("#backoffice-main")).to be_nil
    end

    it "says when nothing matches, with a way to clear the filters" do
      sign_in_coach(coach)

      get base, params: { sport: "trail" }
      expect(response.body).to include(t("list.no_results"))
      expect(page.at_css("turbo-frame#library_list a[href='#{base}']").text).to eq(I18n.t("backoffice.panel.library.filters.clear"))

      get base, params: { q: "<zzz>" }
      expect(page.text).to include(t("list.no_results_query", query: "<zzz>"))
    end

    it "says when no template is published, without filters" do
      Block.global.update_all(status: "draft")
      sign_in_coach(coach)
      get base

      expect(response.body).to include(t("empty.title"))
      expect(page.at_css("form[role=search]")).to be_nil
    end

    it "makes the same queries for 6 or 18 templates" do
      sign_in_coach(coach)
      get base
      few = count_queries { get base }

      3.times do |index|
        session = global_session(name: "Extra #{index}", sport: "trail")
        block = global_composite("training_week", { 0 => session }, sport: "trail")
        global_composite("training_program", { 0 => block, 7 => block }, sport: "road")
        create(:block, :global, :nutrition_day).tap { |extra| create(:block_recipe, block: extra, recipe: create(:recipe)) }
      end
      many = count_queries { get base }

      expect(names.size).to eq(18)
      expect(many).to eq(few)
    end
  end

  describe "GET /admin/panel/library/templates/:id" do
    before { sign_in_coach(coach) }

    it "shows a session's exercises in order with their prescription" do
      get "#{base}/#{technique.id}"

      expect(response).to have_http_status(:ok)
      expect(page.at_css("h1").text).to eq("Técnica de pádel")
      rows = page.css("section[aria-labelledby=template-content-title] > ol > li").map { |li| li.text.squish }
      expect(rows.size).to eq(2)
      expect(rows.first).to include("Volea de derecha 3 × 12 RPE: 6 Descanso: 2 min Alterna los lados")
      expect(rows.last).to include("Partido condicionado", "Asaltos / rondas: 2", "Duración (min): 15", "Distancia (m): 400",
                                   "Intensidad: Ritmo de partido", "Descanso: 90 s")
      expect(page.text).to include("Para afianzar los golpes", "iniciación", t("show.read_only"))
    end

    it "shows the seven days of a week, each session with its exercises and its own preview" do
      get "#{base}/#{week.id}", params: { sport: "padel" }

      days = page.css("section[aria-labelledby=template-content-title] > ol > li")
      expect(days.map { |li| li.at_css("h3").text }).to eq(I18n.t("backoffice.panel.blocks.editor.week.day_names"))
      expect(days[0].text.squish).to include("Técnica de pádel 2 ejercicios", "Volea de derecha", "3 × 12", "Partido condicionado")
      expect(days[3].text).to include("Técnica de pádel")
      expect(days[1].text).to include(I18n.t("backoffice.panel.blocks.editor.week.rest_day"))
      expect(days[0].at_css("h4 a")["href"]).to eq("#{base}/#{technique.id}?sport=padel")
    end

    it "names a retired session inside a week without a link" do
      technique.update!(status: "draft")
      get "#{base}/#{week.id}"

      expect(page.at_css("article h4").text.squish).to eq("Técnica de pádel")
      expect(page.at_css("article h4 a")).to be_nil
    end

    it "shows a program's weeks with the sessions of their days" do
      nested = global_composite("training_program", { 0 => week, 7 => program }, sport: "padel")
      get "#{base}/#{nested.id}"

      weeks = page.css("section[aria-labelledby=template-content-title] > ol > li")
      expect(weeks.map { |li| li.at_css("p").text }).to eq([ "Semana 1", "Semanas 2–4" ])
      expect(weeks[0].at_css("h3 a")["href"]).to eq("#{base}/#{week.id}")
      expect(weeks[0].css("ul > li").map { |li| li.text.squish }).to eq([ "Lunes Técnica de pádel", "Jueves Técnica de pádel" ])
      expect(weeks[1].css("ul > li").size).to eq(6)
    end

    it "shows a diet day's recipes by meal with the totals" do
      get "#{base}/#{day.id}"

      expect(page.text.squish).to include("Desayuno 08:00", "Avena con fruta 1,25 raciones 500 kcal")
      expect(JSON.parse(page.at_css("#nutrition-totals")["data-totals"])).to include("kcal" => 500, "protein" => 18.8)
    end

    it "shows a meal's recipes, whatever their franja" do
      meal = create(:block, :global, :meal, name: "Desayuno tipo")
      create(:block_recipe, block: meal, recipe: oats, meal_type: nil)
      get "#{base}/#{meal.id}"

      expect(page.text.squish).to include(t("show.no_franja"), "Avena con fruta 1 ración 400 kcal")
    end

    it "shows a diet week's days with their meals and the daily average" do
      get "#{base}/#{diet_week.id}"

      days = page.css("section[aria-labelledby=template-content-title] > ol > li").map { |li| li.text.squish }
      expect(days.size).to eq(7)
      expect(days[1]).to include("Martes 500 kcal", "Día tipo", "Desayuno 08:00 Avena con fruta 1,25 raciones")
      expect(days[0]).to include(I18n.t("backoffice.panel.blocks.nutrition.week.free_day"))
      expect(JSON.parse(page.at_css("#nutrition-totals")["data-daily-average"])).to include("kcal" => 500)
    end

    it "goes back to the list with the same filters" do
      get "#{base}/#{week.id}", params: { sport: "padel", kind: "training_week", q: "pista" }

      expect(page.at_css("a.panel-back")["href"]).to eq("#{base}?kind=training_week&q=pista&sport=padel")
    end

    it "makes the same queries whatever the sessions and exercises of the week" do
      get "#{base}/#{week.id}"
      few = count_queries { get "#{base}/#{week.id}" }
      busy = global_composite("training_week", (0..6).to_h { |offset| [ offset, global_session(exercises: 4, sport: "padel") ] }, sport: "padel")

      expect(count_queries { get "#{base}/#{busy.id}" }).to eq(few)
    end

    it "is 404 for a retired template, an own block, another organization's one and an unknown id" do
      [ retired.id, own.id, create(:block, :published).id, SecureRandom.uuid ].each do |id|
        get "#{base}/#{id}"
        expect(response).to have_http_status(:not_found)
        expect { post "#{base}/#{id}/duplicate" }.not_to change(Block, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  %i[owner coach assistant].each do |role|
    it "offers the #{role} the copy, and nothing to edit or delete" do
      sign_in_coach(public_send(role))

      [ technique, week, program, day, diet_week ].each do |block|
        get "#{base}/#{block.id}"
        expect(page.css("#backoffice-main form").pluck("action")).to eq([ "#{base}/#{block.id}/duplicate" ])
        expect(page.css("#backoffice-main a[href$='/edit']")).to be_empty
        expect(page.css("#backoffice-main input[name=_method]")).to be_empty
      end
    end
  end

  describe "POST /admin/panel/library/templates/:id/duplicate" do
    %i[owner coach assistant].each do |role|
      it "copies a session as a draft of the organization and opens its editor for the #{role}" do
        user = public_send(role)
        sign_in_coach(user)
        post "#{base}/#{technique.id}/duplicate"

        copy = organization_copies.sole
        expect(copy).to have_attributes(name: "Técnica de pádel", sport: "padel", status: "draft", created_by: user,
                                        copied_from_id: technique.id, catalog_key: nil)
        expect(response).to redirect_to("/admin/panel/blocks/#{copy.id}/edit")
        follow_redirect!
        expect(response).to have_http_status(:ok)
        expect(page.text).to include(t("flash.duplicated", name: "Técnica de pádel", organization: "Club Norte"))
      end
    end

    it "copies the weeks and sessions of a program too, each once, and says so" do
      sign_in_coach(coach)
      post "#{base}/#{program.id}/duplicate"

      expect(organization_copies.pluck(:kind, :status))
        .to contain_exactly(%w[training_program draft], %w[training_week draft], %w[training_session draft])
      copy = organization_copies.find_by!(kind: "training_program")
      expect(copy.slots.map { |slot| slot.child_block.organization }.uniq).to eq([ organization ])
      expect(program.reload).to have_attributes(status: "published", organization_id: nil)
      follow_redirect!
      expect(page.text).to include(t("flash.duplicated_composite", name: "Pretemporada", organization: "Club Norte"))
    end

    def organization_copies
      Block.where(organization: organization).where.not(id: own.id)
    end
  end

  it "lets a padel coach filter, preview, duplicate and apply the copy to a client" do
    link = create(:coach_client, :active, organization: organization, coach: coach)
    calendar = "/admin/panel/clients/#{link.id}/calendar"
    sign_in_coach(coach)

    get base, params: { sport: "padel", kind: "training_week" }
    get page.at_css("turbo-frame#library_list li a")["href"]
    expect(page.at_css("h1").text).to eq("Semana de pista")
    post page.at_css("#backoffice-main form")["action"]
    copy = Block.find_by!(organization: organization, kind: "training_week")
    get "#{calendar}/apply/new", params: { block_id: copy.id }
    expect(page.at_css("select[name=block_id] option[selected]")["value"]).to eq(copy.id)

    post "#{calendar}/apply", params: { block_id: copy.id, starts_on: "2027-01-04", range: "once", mode: "replace", confirm: 1 }

    expect(response).to have_http_status(:see_other)
    sessions = Session.joins(:training_plan).where(training_plans: { user_id: link.client_id })
    expect(sessions.map(&:name)).to eq([ "Técnica de pádel" ] * 2)
    expect(sessions.map(&:source_block_id).uniq).to eq([ Block.find_by!(organization: organization, copied_from_id: technique.id).id ])
  end

  it "works in support mode: the copy has no author and is audited" do
    admin = create(:admin)
    owner
    sign_in admin, scope: :admin
    post "/admin/organizations/#{organization.id}/support"

    expect { get base }.not_to change(SupportEvent, :count)
    expect(response).to have_http_status(:ok)
    expect { post "#{base}/#{week.id}/duplicate" }.to change(SupportEvent, :count).by(1)

    copy = Block.find_by!(organization: organization, kind: "training_week")
    expect(copy.created_by).to be_nil
    expect(response).to redirect_to("/admin/panel/blocks/#{copy.id}/edit")
    expect(SupportEvent.recent.first).to have_attributes(admin: admin, organization: organization, action: "create",
                                                         resource_type: "Block", resource_id: copy.id)
  end

  it "asks to sign in" do
    get base
    expect(response).to redirect_to("/admin/sign_in")
    expect { post "#{base}/#{technique.id}/duplicate" }.not_to change(Block, :count)
  end

  # Real round-trips only (as lists_query_count_spec.rb).
  def count_queries
    count = 0
    counter = lambda do |*, payload|
      count += 1 unless payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end
end
