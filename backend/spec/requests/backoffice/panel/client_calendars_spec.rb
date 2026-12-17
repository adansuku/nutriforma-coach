# frozen_string_literal: true

require "rails_helper"

# NUTRI-053 (read side): a client's calendar in the coach panel, week and
# month, filtered by kind. Scope first (another organization or out of
# reach → 404), then ClientCalendarPolicy; only active links have one.
RSpec.describe "Coach panel client calendar", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:organization) { create(:organization, name: "Club Norte") }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization).user }
  let(:assistant) { create(:membership, :assistant, organization: organization).user }
  let(:client) { create(:user, name: "Ana Martín") }
  let!(:link) { create(:coach_client, :active, organization: organization, coach: coach, client: client) }
  let(:monday) { Date.new(2026, 12, 14) }
  let(:training_plan) { create(:training_plan, user: client, starts_on: monday) }
  let(:nutrition_plan) { create(:nutrition_plan, user: client, starts_on: monday, target_kcal: 2000) }
  let!(:strength) do
    create(:session, training_plan: training_plan, day: 2, name: "Fuerza A", sport: "trail", duration_minutes: 50,
                     origin: "coach").tap { |session| create_list(:session_exercise, 3, session: session) }
  end
  let!(:easy_run) { create(:session, training_plan: training_plan, day: 4, type: "run", name: nil) }
  let!(:oats) do
    create(:meal, nutrition_plan: nutrition_plan, day: 2, type: "breakfast", servings: 1.0,
                  recipe: create(:recipe, name: "Avena con fruta", kcal: 500))
  end
  let!(:pasta) do
    create(:meal, nutrition_plan: nutrition_plan, day: 2, type: "lunch", servings: 2.0,
                  recipe: create(:recipe, name: "Pasta integral", kcal: 750))
  end
  let(:path) { "/admin/panel/clients/#{link.id}/calendar" }

  around { |example| travel_to(Time.zone.local(2026, 12, 16, 10)) { example.run } }

  before do
    create(:profile, user: client, diet_prefs: %w[vegetarian], allergies: %w[frutos_secos])
    create(:completion, user: client, kind: "session", entity_id: strength.id, plan_id: training_plan.id)
  end

  def page
    Nokogiri::HTML(response.body)
  end

  def day(date)
    page.at_css("#calendar-day-#{date}")
  end

  def hrefs(selector)
    page.css(selector).map { |a| a["href"] }
  end

  describe "week view" do
    before { sign_in_coach(coach) }

    it "shows the current ISO week by default, today highlighted" do
      get path

      expect(response).to have_http_status(:ok)
      expect(page.css("#calendar-week > li > section").map { |s| s["data-calendar-date"] })
        .to eq((monday..monday + 6).map(&:iso8601))
      expect(day("2026-12-16")["class"]).to include("calendar-day-today")
      expect(day("2026-12-15")["class"]).not_to include("calendar-day-today")
      expect(page.at_css("#calendar-range").text).to eq("14 – 20 de diciembre de 2026")
    end

    it "places each session and meal on its date with its details" do
      get path, params: { date: "2026-12-15" }

      tuesday = day("2026-12-15")
      card = tuesday.at_css("li#session_#{strength.id}")
      expect(card.to_h).to include("data-item-type" => "session", "data-item-id" => strength.id,
                                   "data-item-date" => "2026-12-15", "data-item-completed" => "true")
      expect(card.text.squish).to include("Fuerza A", "Trail", "50 min", "3 ejercicios",
                                          I18n.t("backoffice.panel.calendar.origin.coach"),
                                          I18n.t("backoffice.panel.calendar.session.completed"))
      meals = tuesday.css("li[data-item-type=meal]")
      expect(meals.map { |m| m["id"] }).to eq([ "meal_#{oats.id}", "meal_#{pasta.id}" ])
      expect(meals.first.text.squish).to include("08:00", "Desayuno", "Avena con fruta", "1 ración", "500 kcal")
      expect(meals.last.text.squish).to include("14:00", "Comida", "Pasta integral", "2 raciones", "1.500 kcal")
      expect(meals.first["data-item-completed"]).to eq("false")

      run_card = day("2026-12-17").at_css("li#session_#{easy_run.id}")
      expect(run_card.text).to include(I18n.t("sports.session_types.run"), I18n.t("backoffice.panel.calendar.origin.engine"))
      expect(day("2026-12-14").text).to include(I18n.t("backoffice.panel.calendar.day_empty"))
    end

    it "totals the day's kcal on the server with its deviation from the plan's target" do
      get path

      footer = day("2026-12-15").at_css(".calendar-day-kcal")
      expect(footer.text.squish).to include("2.000 kcal")
      chip = footer.at_css(".nutrition-deviation-ok")
      expect(chip.text).to include(I18n.t("backoffice.panel.blocks.nutrition.deviation.levels.ok"))
      expect(day("2026-12-17").at_css(".calendar-day-kcal")).to be_nil
    end

    it "shows the header: name, link to the file, diet and allergy chips, writable" do
      get path

      expect(page.at_css("h1").text).to eq("Ana Martín")
      expect(hrefs("main a")).to include("/admin/panel/clients/#{link.id}")
      expect(page.css(".calendar-chip-diet").map(&:text)).to eq([ "Vegetariana" ])
      expect(page.at_css(".calendar-chip-allergy").text).to include("Frutos secos")
      expect(page.at_css("#calendar-read-only")).to be_nil
      expect(page.at_css("#calendar-main")["data-calendar-writable"]).to eq("true")
      expect(page.at_css("#calendar-summary").text.squish).to include("2 sesiones", "2 comidas", "1 completada")
    end

    it "keeps «Calendario» current in the nav" do
      get path

      shell_nav = "nav[aria-label='#{I18n.t('backoffice.rail.nav_label')}']"
      expect(page.css("#{shell_nav} a[aria-current='page']").map { |a| a["href"] }.uniq).to eq([ "/admin/panel/calendar" ])
    end

    it "shows a friendly empty state for a week with nothing planned" do
      get path, params: { date: "2027-02-10" }

      expect(page.at_css("#calendar-empty").text).to include(I18n.t("backoffice.panel.calendar.empty.title_week"))
      expect(page.css("li[data-item-type]")).to be_empty
    end

    it "falls back to the current week and the defaults for unknown params" do
      get path, params: { date: "not-a-date", view: "year", filter: "everything" }

      expect(response).to have_http_status(:ok)
      expect(day("2026-12-14")).to be_present
      expect(page.css("li[data-item-type]").size).to eq(4)
    end
  end

  describe "filter" do
    before { sign_in_coach(coach) }

    it "shows only sessions with training" do
      get path, params: { filter: "training" }

      expect(page.css("li[data-item-type=session]").size).to eq(2)
      expect(page.css("li[data-item-type=meal]")).to be_empty
      expect(page.at_css(".calendar-day-kcal")).to be_nil
    end

    it "shows only meals with nutrition" do
      get path, params: { filter: "nutrition" }

      expect(page.css("li[data-item-type=meal]").size).to eq(2)
      expect(page.css("li[data-item-type=session]")).to be_empty
    end
  end

  describe "navigation links" do
    before { sign_in_coach(coach) }

    it "keeps the view and the filter on previous / next / today, and the date on the toggles" do
      get path, params: { date: "2026-12-16", filter: "training" }

      expect(page.at_css("#calendar-toolbar a[rel=prev]")["href"]).to eq("#{path}?date=2026-12-07&filter=training")
      expect(page.at_css("#calendar-toolbar a[rel=next]")["href"]).to eq("#{path}?date=2026-12-21&filter=training")
      expect(hrefs("#calendar-toolbar a")).to include("#{path}?filter=training",
                                                      "#{path}?date=2026-12-16&filter=training&view=month",
                                                      "#{path}?date=2026-12-16")
      expect(page.at_css("#calendar-toolbar a[aria-current=page][href='#{path}?date=2026-12-16&filter=training']").text)
        .to eq(I18n.t("backoffice.panel.calendar.toolbar.views.week"))
    end

    it "moves a month at a time in the month view" do
      get path, params: { view: "month", date: "2026-12-16" }

      expect(page.at_css("#calendar-toolbar a[rel=prev]")["href"]).to eq("#{path}?date=2026-11-01&view=month")
      expect(page.at_css("#calendar-toolbar a[rel=next]")["href"]).to eq("#{path}?date=2027-01-01&view=month")
    end
  end

  describe "month view" do
    before { sign_in_coach(coach) }

    it "covers the month with whole weeks and compact cells that open their week" do
      get path, params: { view: "month", date: "2026-12-16" }

      expect(response).to have_http_status(:ok)
      cells = page.css("#calendar-month td")
      expect(cells.size).to eq(35)
      expect([ cells.first["data-calendar-date"], cells.last["data-calendar-date"] ]).to eq(%w[2026-11-30 2027-01-03])
      expect(cells.first["class"]).to include("calendar-month-out")
      expect(page.at_css("#calendar-range").text).to eq("Diciembre de 2026")

      tuesday = day("2026-12-15")
      expect(tuesday.css(".calendar-month-session").map(&:text)).to eq([ "Fuerza A" ])
      expect(tuesday.text.squish).to include("2 comidas", "2.000 kcal")
      expect(tuesday.at_css("a")["href"]).to eq("#{path}?date=2026-12-15")
      expect(day("2026-12-16")["class"]).to include("calendar-day-today")
    end

    it "shows at most two session names and «+N»" do
      create_list(:session, 2, training_plan: training_plan, day: 2, name: "Extra")

      get path, params: { view: "month", date: "2026-12-16" }

      tuesday = day("2026-12-15")
      expect(tuesday.css(".calendar-month-session").size).to eq(2)
      expect(tuesday.text).to include("+1")
    end

    it "crosses the year" do
      get path, params: { view: "month", date: "2027-01-10" }

      cells = page.css("#calendar-month td")
      expect([ cells.first["data-calendar-date"], cells.last["data-calendar-date"] ]).to eq(%w[2026-12-28 2027-01-31])
      expect(page.at_css("#calendar-range").text).to eq("Enero de 2027")
    end
  end

  describe "read-only states" do
    it "lets an assigned assistant read without write controls" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      get path

      expect(response).to have_http_status(:ok)
      expect(page.at_css("#calendar-read-only").text).to eq(I18n.t("backoffice.panel.calendar.read_only"))
      expect(page.at_css("#calendar-main")["data-calendar-writable"]).to eq("false")
      expect(page.css("main form")).to be_empty
      expect(page.at_css("#calendar-engine-banner")).to be_nil
    end

    it "shows the engine banner and no write controls when the engine manages the plans" do
      link.update!(engine_plans: true)
      sign_in_coach(owner)

      get path

      expect(response).to have_http_status(:ok)
      expect(page.at_css("#calendar-engine-banner").text).to include(I18n.t("backoffice.panel.calendar.engine.title"))
      expect(page.at_css("#calendar-read-only")).to be_present
      expect(page.at_css("#calendar-main")["data-calendar-writable"]).to eq("false")
      expect(page.css("main form")).to be_empty
    end

    it "shows a client without profile without diet chips" do
      Profile.where(user: client).delete_all
      sign_in_coach(coach)

      get path

      expect(page.css(".calendar-chip-diet, .calendar-chip-allergy")).to be_empty
      expect(response.body).to include(I18n.t("backoffice.panel.calendar.no_profile"))
    end
  end

  describe "inactive links" do
    before { sign_in_coach(owner) }

    it "sends an invited link back to the client's file with an alert" do
      invited = create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test")

      get "/admin/panel/clients/#{invited.id}/calendar"

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to("/admin/panel/clients/#{invited.id}")
      follow_redirect!
      expect(response.body).to include(I18n.t("backoffice.panel.calendar.inactive_client"))
    end

    it "sends an archived link back to the client's file" do
      link.update!(status: "archived", archived_at: Time.current)

      get path

      expect(response).to redirect_to("/admin/panel/clients/#{link.id}")
    end
  end

  describe "reach" do
    it "is 404 for a client of another organization" do
      foreign = create(:coach_client, :active, organization: create(:organization),
                                               client: create(:user, name: "Zoe Ajena"))
      sign_in_coach(owner)

      get "/admin/panel/clients/#{foreign.id}/calendar"

      expect(response).to have_http_status(:not_found)
      expect(response.body).not_to include(foreign.client.name)
    end

    it "is 404 for another coach's client" do
      other_coach = create(:membership, organization: organization).user
      sign_in_coach(other_coach)
      get path
      expect(response).to have_http_status(:not_found)
    end

    it "is 404 for an assistant not assigned to the client" do
      sign_in_coach(assistant)
      get path

      expect(response).to have_http_status(:not_found)
    end

    it "is 404 for an unknown link" do
      sign_in_coach(owner)
      get "/admin/panel/clients/#{SecureRandom.uuid}/calendar"

      expect(response).to have_http_status(:not_found)
    end

    it "sends an anonymous visitor to the login" do
      get path

      expect(response).to redirect_to("/admin/sign_in")
    end
  end

  describe "support mode" do
    it "lets staff read a client's calendar of the organization they support" do
      create(:membership, :owner, organization: organization)
      sign_in create(:admin), scope: :admin
      post "/admin/organizations/#{organization.id}/support"

      get path

      expect(response).to have_http_status(:ok)
      expect(page.css("li[data-item-type]").size).to eq(4)
      expect(page.at_css("#calendar-main")["data-calendar-writable"]).to eq("true")
    end
  end

  describe "entry point on the client's file" do
    it "offers «Calendario» on an active client's file, also to an assigned assistant" do
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
      sign_in_coach(assistant)

      get "/admin/panel/clients/#{link.id}"

      expect(page.at_css("a#client-calendar-link")["href"]).to eq(path)
    end

    it "does not offer it on an invitation" do
      invited = create(:coach_client, organization: organization, coach: coach, email: "nuevo@club.test")
      sign_in_coach(coach)

      get "/admin/panel/clients/#{invited.id}"

      expect(page.at_css("a#client-calendar-link")).to be_nil
    end
  end
end
