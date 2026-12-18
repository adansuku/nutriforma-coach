# frozen_string_literal: true

require "rails_helper"

RSpec.describe "V1::Progress compliance", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:headers) { auth_header_for(user) }
  let(:today) { Date.new(2026, 12, 16) }

  before { travel_to(today.in_time_zone.change(hour: 12)) }
  after { travel_back }

  it "requires authentication" do
    get "/v1/progress"
    expect(response).to have_http_status(:unauthorized)
  end

  it "keeps the series and reports no data when the user has no plans" do
    create(:measurement, user: user, date: today, weight: 80)
    get "/v1/progress", headers: headers

    expect(response).to have_http_status(:ok)
    body = response.parsed_body
    expect(body["weight"]).to eq([ { "date" => today.to_s, "value" => 80.0 } ])
    expect(body["compliance"]).to include("streak" => 0, "workouts_done" => 0, "has_data" => false)
    expect(body["compliance"]["weeks"].size).to eq(8)
    expect(body["compliance"]["week"].size).to eq(7)
  end

  it "returns streak, week and weeks from the plan completions" do
    plan = create(:training_plan, user: user, starts_on: Date.new(2026, 12, 14))
    [ 1, 2 ].each do |day|
      session = create(:session, training_plan: plan, day: day)
      create(:completion, user: user, kind: "session", entity_id: session.id, plan_id: plan.id)
    end
    create(:session, training_plan: plan, day: 3)

    get "/v1/progress", headers: headers
    compliance = response.parsed_body["compliance"]

    expect(compliance).to include("streak" => 2, "workouts_done" => 2, "has_data" => true)
    expect(compliance["week"].map { |d| d["status"] })
      .to eq(%w[fulfilled fulfilled pending none none none none])
    expect(compliance["weeks"].last).to include(
      "week_start" => "2026-12-14", "planned_days" => 2, "fulfilled_days" => 2, "percent" => 100,
      "workouts_planned" => 3, "workouts_done" => 2
    )
  end

  it "is independent of from/to" do
    get "/v1/progress", params: { from: "2020-01-01", to: "2020-01-02" }, headers: headers
    expect(response.parsed_body["compliance"]["weeks"].last["week_start"]).to eq("2026-12-14")
  end

  it "uses the device's today (X-Time-Zone)" do
    travel_to Time.utc(2026, 12, 20, 12) # Sunday in Madrid, already Monday in Kiritimati
    get "/v1/progress", headers: headers.merge("X-Time-Zone" => "Pacific/Kiritimati")
    expect(response.parsed_body["compliance"]["week"].first["date"]).to eq("2026-12-21")
  end

  it "does not expose other users' data" do
    other = create(:user)
    plan = create(:training_plan, user: other, starts_on: Date.new(2026, 12, 14))
    session = create(:session, training_plan: plan, day: 1)
    create(:completion, user: other, kind: "session", entity_id: session.id, plan_id: plan.id)

    get "/v1/progress", headers: headers
    expect(response.parsed_body["compliance"]).to include("has_data" => false, "streak" => 0)
  end
end
