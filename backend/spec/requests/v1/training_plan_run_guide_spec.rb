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
