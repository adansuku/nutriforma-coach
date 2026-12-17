# frozen_string_literal: true

require "rails_helper"

# NUTRI-107: an engine run says what to do (`sessions[].guide`).
RSpec.describe "V1 training plan run guide", type: :request do
  let(:user) { create(:user) }
  let!(:profile) { create(:profile, user:, level: "intermediate") }
  let(:plan) { create(:training_plan, user:, starts_on: Date.current) }

  def add_session(**attributes)
    create(:session, { training_plan: plan, type: "run_quality", duration_minutes: 60, origin: "engine" }
      .merge(attributes))
  end

  def guides
    get "/v1/training-plans/#{plan.id}", headers: auth_header_for(user)
    expect(response).to have_http_status(:ok)
    response.parsed_body["sessions"].map { |s| s["guide"] }
  end

  def add_phase(phase_type, starts_on:, ends_on:, goal: create(:goal, profile:))
    create(:phase, goal:, phase_type:, starts_on:, ends_on:)
    goal
  end

  it "describes an engine quality run" do
    add_session
    guide = guides.first

    expect(guide).to include("kind" => "quality", "provisional" => true)
    expect(guide["summary"]).to start_with("Carrera de calidad: haces series")
    expect(guide["intensity"]).to include("label" => "Exigente", "zone" => "Z4", "rpe_min" => 7, "rpe_max" => 8)
    expect(guide["blocks"].map { |b| b.values_at("key", "title", "minutes") }).to eq(
      [ [ "warmup", "Calentamiento", 10 ], [ "main", "Parte principal", 40 ], [ "cooldown", "Vuelta a la calma", 10 ] ]
    )
    expect(guide["blocks"][1]["description"]).to eq(
      "Haz 5 series de 4 minutos a ritmo rápido (zona 4), con 2 minutos de trote suave para recuperar " \
      "después de cada una. Completa los 10 minutos que quedan corriendo suave."
    )
  end

  it "describes an easy run differently" do
    add_session(type: "run", duration_minutes: 30)
    guide = guides.first

    expect(guide).to include("kind" => "easy")
    expect(guide["intensity"]).to include("label" => "Suave", "zone" => "Z2", "rpe_min" => 3, "rpe_max" => 4)
    expect(guide["blocks"].sum { |b| b["minutes"] }).to eq(30)
  end

  it "is null for strength, a coach's session, one with exercises or without duration" do
    add_session(day: 1, type: "strength")
    add_session(day: 2, origin: "coach")
    create(:session_exercise, session: add_session(day: 3))
    add_session(day: 4, duration_minutes: nil)

    expect(guides).to eq([ nil, nil, nil, nil ])
  end

  describe "access to GET /v1/training-plans/:id" do
    before { add_session }

    def get_plan(headers = {})
      get "/v1/training-plans/#{plan.id}", headers: headers
    end

    it "answers 401 without a token" do
      get_plan

      expect(response).to have_http_status(:unauthorized)
      expect(response.parsed_body).not_to include("sessions")
    end

    it "answers 404 to another athlete" do
      get_plan(auth_header_for(create(:user)))

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).not_to include("sessions")
    end

    it "answers 404 to the client's own coach (coaches work in /admin)" do
      link = create(:coach_client, :active, client: user)

      get_plan(auth_header_for(link.coach))

      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).not_to include("sessions")
    end
  end

  # An edit keeps the session's origin "engine" (Calendar::EditSession).
  describe "an engine run a coach edited" do
    let(:link) { create(:coach_client, :active, client: user) }
    let!(:session) { add_session }

    def edit(**changes)
      Calendar::EditSession.new(organization: link.organization, coach_client: link, session:, **changes).call
    end

    def shown_session
      guides
      response.parsed_body["sessions"].first
    end

    it "keeps the guide next to the coach's notes and name" do
      edit(attributes: { name: "Rodaje", notes: "Hoy sin apretar." })

      expect(shown_session).to include("name" => "Rodaje", "notes" => "Hoy sin apretar.", "origin" => "engine")
      expect(shown_session["guide"]).to include("kind" => "quality")
    end

    it "drops the guide once the coach prescribes exercises" do
      edit(exercises: [ { exercise_id: create(:exercise).id, sets: 3, reps: "10" } ])

      expect(shown_session["guide"]).to be_nil
      expect(shown_session["exercises"].size).to eq(1)
    end

    it "follows the edited type and duration" do
      edit(attributes: { type: "run", duration_minutes: 30 })

      expect(shown_session["guide"]).to include("kind" => "easy")
      expect(shown_session["guide"]["blocks"].sum { |b| b["minutes"] }).to eq(30)
    end
  end

  describe "a trail runner's generated plan" do
    before { profile.update!(sport: "trail", days_per_week: 4, session_minutes: 60) }

    def generate
      post "/v1/training-plans/generate", headers: auth_header_for(user), as: :json
      expect(response).to have_http_status(:created)
      response.parsed_body
    end

    def expect_guided_runs(sessions, quality_zone:)
      runs, others = sessions.partition { |s| %w[run run_quality].include?(s["type"]) }
      expect(runs.map { |s| s["type"] }.uniq).to contain_exactly("run", "run_quality")
      runs.each do |session|
        expect(session["guide"]["blocks"].map { |b| b["key"] }).to eq(%w[warmup main cooldown])
        expect(session["guide"]["blocks"].sum { |b| b["minutes"] }).to eq(60)
        zone = session["type"] == "run" ? "Z2" : quality_zone
        expect(session["guide"]["intensity"]["zone"]).to eq(zone)
      end
      expect(others.map { |s| s["guide"] }).to all(be_nil)
    end

    it "guides every run, both when generating and when reading it back" do
      created = generate
      expect_guided_runs(created["sessions"], quality_zone: "Z4")

      get "/v1/training-plans/#{created['id']}", headers: auth_header_for(user)

      expect_guided_runs(response.parsed_body["sessions"], quality_zone: "Z4")
    end

    it "uses the phase assigned from the athlete's goal" do
      AssignPhases.new(create(:goal, profile:, target_date: 9.months.from_now.to_date)).call

      expect_guided_runs(generate["sessions"], quality_zone: "Z3")
    end
  end

  it "takes the phase covering each session's date" do
    goal = add_phase("base", starts_on: Date.current, ends_on: Date.current + 2)
    add_phase("build", starts_on: Date.current + 3, ends_on: Date.current + 30, goal:)
    add_session(day: 1)
    add_session(day: 5)

    expect(guides.map { |g| g["intensity"]["zone"] }).to eq(%w[Z3 Z4])
  end

  it "ignores the phases of a goal that is not active" do
    goal = create(:goal, profile:, status: "abandoned")
    add_phase("base", starts_on: Date.current, ends_on: Date.current + 30, goal:)
    add_session

    expect(guides.first["intensity"]["zone"]).to eq("Z4")
  end

  it "uses today's phase for a plan without a start date" do
    plan.update!(starts_on: nil)
    add_phase("base", starts_on: Date.current - 1, ends_on: Date.current + 1)
    add_session

    expect(guides.first["intensity"]["zone"]).to eq("Z3")
  end

  it "uses the beginner guide when the profile has no level" do
    profile.update!(level: nil)
    add_session

    expect(guides.first["blocks"][1]["description"]).to start_with("Haz 6 series de 2 minutos")
  end

  it "loads the goal phases once for the whole plan" do
    add_phase("base", starts_on: Date.current, ends_on: Date.current + 30)
    (1..4).each { |day| add_session(day:) }
    queries = []
    counter = ->(*, payload) { queries << payload[:sql] }

    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { guides }

    expect(queries.grep(/FROM "(goals|phases)"/).size).to eq(2)
  end
end
