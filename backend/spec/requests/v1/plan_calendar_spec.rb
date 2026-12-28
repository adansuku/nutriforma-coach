# frozen_string_literal: true

require "rails_helper"

# NUTRI-023: plan days resolved to real dates by the backend, in the
# request's time zone (X-Time-Zone).
RSpec.describe "V1 plan calendar", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:monday) { Date.new(2026, 12, 14) }
  let(:headers) { auth_header_for(user).merge("X-Time-Zone" => "Europe/Madrid") }
  let(:training_plan) { create(:training_plan, user: user, starts_on: monday) }
  let(:nutrition_plan) { create(:nutrition_plan, user: user, starts_on: monday) }

  before { create(:profile, user: user) }

  def at(time, &)
    travel_to(Time.utc(*time), &)
  end

  describe "GET /v1/training-plans/:id" do
    let!(:day1) { create(:session, training_plan: training_plan, day: 1) }
    let!(:day3) { create(:session, training_plan: training_plan, day: 3) }

    it "resolves Wednesday to day 3 of a plan starting on Monday, with its session" do
      at([ 2026, 12, 16, 10 ]) { get "/v1/training-plans/#{training_plan.id}", headers: headers }

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body).to include("starts_on" => "2026-12-14", "ends_on" => "2026-12-20",
                              "today_day" => 3, "period" => "current")
      expect(body["days"][2]).to eq("day" => 3, "date" => "2026-12-16", "rest" => false, "session_id" => day3.id,
                                    "session_ids" => [ day3.id ])
      expect(body["sessions"].map { |s| [ s["day"], s["date"] ] }).to eq([ [ 1, "2026-12-14" ], [ 3, "2026-12-16" ] ])
    end

    it "makes a day without a session an explicit rest day" do
      at([ 2026, 12, 15, 10 ]) { get "/v1/training-plans/#{training_plan.id}", headers: headers }

      days = response.parsed_body["days"]
      expect(response.parsed_body["today_day"]).to eq(2)
      expect(days.size).to eq(7)
      expect(days[1]).to eq("day" => 2, "date" => "2026-12-15", "rest" => true, "session_id" => nil, "session_ids" => [])
      expect(days.map { |d| d["rest"] }).to eq([ false, true, false, true, true, true, true ])
      expect(days.last["date"]).to eq("2026-12-20")
    end

    it "is finished with no today_day once the week is over (no wrap-around)" do
      at([ 2026, 12, 23, 10 ]) { get "/v1/training-plans/#{training_plan.id}", headers: headers }

      expect(response.parsed_body).to include("period" => "finished", "today_day" => nil)
    end

    it "is upcoming with no today_day before starts_on" do
      at([ 2026, 12, 13, 10 ]) { get "/v1/training-plans/#{training_plan.id}", headers: headers }

      expect(response.parsed_body).to include("period" => "upcoming", "today_day" => nil)
    end

    context "around midnight: 23:30 UTC on Tuesday" do
      let(:tuesday_late) { [ 2026, 12, 15, 23, 30 ] }

      it "is already Wednesday in Europe/Madrid" do
        at(tuesday_late) { get "/v1/training-plans/#{training_plan.id}", headers: headers }

        expect(response.parsed_body["today_day"]).to eq(3)
      end

      it "is still Tuesday in America/New_York" do
        ny = headers.merge("X-Time-Zone" => "America/New_York")
        at(tuesday_late) { get "/v1/training-plans/#{training_plan.id}", headers: ny }

        expect(response.parsed_body["today_day"]).to eq(2)
      end

      it "falls back to the app zone (Madrid) for an invalid header, without failing" do
        invalid = headers.merge("X-Time-Zone" => "Foo/Bar")
        at(tuesday_late) { get "/v1/training-plans/#{training_plan.id}", headers: invalid }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["today_day"]).to eq(3)
      end

      it "falls back to the app zone when the header is missing" do
        at(tuesday_late) { get "/v1/training-plans/#{training_plan.id}", headers: auth_header_for(user) }

        expect(response.parsed_body["today_day"]).to eq(3)
      end
    end

    it "keeps cross-user plans hidden (404)" do
      other = create(:training_plan, starts_on: monday)
      get "/v1/training-plans/#{other.id}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /v1/training-plans" do
    it "adds ends_on to each list item" do
      training_plan
      get "/v1/training-plans", headers: headers

      expect(response.parsed_body.first).to include("starts_on" => "2026-12-14", "ends_on" => "2026-12-20")
      expect(response.parsed_body.first).not_to have_key("days")
    end
  end

  describe "GET /v1/nutrition-plans/:id" do
    before do
      user.profile.update!(meal_times: { "dinner" => "20:30" })
      create(:meal, nutrition_plan: nutrition_plan, day: 3, type: "dinner")
      create(:meal, nutrition_plan: nutrition_plan, day: 3, type: "snack")
      create(:meal, nutrition_plan: nutrition_plan, day: 1, type: "lunch")
      create(:meal, nutrition_plan: nutrition_plan, day: 3, type: "breakfast")
      create(:meal, nutrition_plan: nutrition_plan, day: 3, type: "lunch")
    end

    it "returns the calendar and each meal's date and time, ordered by day then time" do
      at([ 2026, 12, 16, 10 ]) { get "/v1/nutrition-plans/#{nutrition_plan.id}", headers: headers }

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body).to include("ends_on" => "2026-12-20", "today_day" => 3, "period" => "current")
      expect(body["days"].first).to eq("day" => 1, "date" => "2026-12-14")
      expect(body["days"].size).to eq(7)
      expect(body["meals"].map { |m| [ m["day"], m["type"], m["time"], m["date"] ] }).to eq(
        [
          [ 1, "lunch", "14:00", "2026-12-14" ],
          [ 3, "breakfast", "08:00", "2026-12-16" ],
          [ 3, "lunch", "14:00", "2026-12-16" ],
          [ 3, "snack", "17:30", "2026-12-16" ],
          [ 3, "dinner", "20:30", "2026-12-16" ]
        ]
      )
      expect(body).to include("intake_by_day", "protein")
      expect(body["meals"].first).to include("completed" => false, "recipe" => a_kind_of(Hash))
    end

    it "adds ends_on to the list" do
      get "/v1/nutrition-plans", headers: headers

      expect(response.parsed_body.first).to include("starts_on" => "2026-12-14", "ends_on" => "2026-12-20")
    end
  end

  describe "POST /v1/*-plans/generate" do
    before do
      user.profile.update!(goal: "strength", sport: "strength", level: "intermediate",
                           days_per_week: 3, equipment: "gym")
      3.times { create(:exercise, type: "strength", sport: "strength", level: "intermediate", equipment: "gym") }
      3.times { |i| create(:recipe, kcal: 300 + (i * 80)) }
    end

    it "starts the plan on today in the request's zone" do
      at([ 2026, 12, 15, 23, 30 ]) do
        post "/v1/training-plans/generate", headers: headers, as: :json
        post "/v1/nutrition-plans/generate", headers: headers, as: :json
      end

      expect(user.training_plans.sole.starts_on).to eq(Date.new(2026, 12, 16))
      expect(user.nutrition_plans.sole.starts_on).to eq(Date.new(2026, 12, 16))
      expect(response.parsed_body).to include("today_day" => 1, "period" => "current")
    end

    it "uses the device's zone when it is behind the app zone" do
      ny = headers.merge("X-Time-Zone" => "America/New_York")
      at([ 2026, 12, 15, 23, 30 ]) { post "/v1/training-plans/generate", headers: ny, as: :json }

      expect(user.training_plans.sole.starts_on).to eq(Date.new(2026, 12, 15))
      expect(response.parsed_body["days"].size).to eq(7)
    end
  end
  # T1 coverage audit (NUTRI-023).
  describe "time zone header and authentication" do
    it "still answers 401 to an unauthenticated request carrying X-Time-Zone" do
      get "/v1/training-plans/#{training_plan.id}", headers: { "X-Time-Zone" => "America/New_York" }

      expect(response).to have_http_status(:unauthorized)
    end

    it "does not leak the request zone into the process after the request" do
      get "/v1/training-plans/#{training_plan.id}", headers: headers.merge("X-Time-Zone" => "Asia/Tokyo")

      expect(response).to have_http_status(:ok)
      expect(Time.zone.name).to eq("Madrid")
    end

    it "falls back to the app zone for an empty or path-like header" do
      [ "", "../../etc/passwd" ].each do |zone|
        at([ 2026, 12, 15, 23, 30 ]) do
          get "/v1/training-plans/#{training_plan.id}", headers: headers.merge("X-Time-Zone" => zone)
        end

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["today_day"]).to eq(3)
      end
    end
  end

  describe "GET /v1/nutrition-plans/:id of another user" do
    it "is hidden (404)" do
      other = create(:nutrition_plan, starts_on: monday)
      get "/v1/nutrition-plans/#{other.id}", headers: headers

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "legacy plans without starts_on" do
    it "serializes a training plan with empty calendar fields instead of failing" do
      legacy = create(:training_plan, user: user, starts_on: nil)
      create(:session, training_plan: legacy, day: 2)

      get "/v1/training-plans/#{legacy.id}", headers: headers

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body).to include("starts_on" => nil, "ends_on" => nil, "today_day" => nil, "period" => nil, "days" => [])
      expect(body["sessions"].first).to include("day" => 2, "date" => nil)
    end

    it "serializes a nutrition plan with empty calendar fields, meals keep their time" do
      legacy = create(:nutrition_plan, user: user, starts_on: nil)
      create(:meal, nutrition_plan: legacy, day: 1, type: "dinner")

      get "/v1/nutrition-plans/#{legacy.id}", headers: headers

      body = response.parsed_body
      expect(response).to have_http_status(:ok)
      expect(body).to include("ends_on" => nil, "today_day" => nil, "period" => nil, "days" => [])
      expect(body["meals"].first).to include("date" => nil, "time" => "21:00")
    end

    it "lists them with a nil ends_on" do
      create(:training_plan, user: user, starts_on: nil)
      get "/v1/training-plans", headers: headers

      expect(response.parsed_body.first).to include("starts_on" => nil, "ends_on" => nil)
    end
  end

  describe "meal ordering edge cases" do
    it "sorts a type-less meal after the typed ones of its day, with no time" do
      create(:meal, nutrition_plan: nutrition_plan, day: 1, type: nil)
      create(:meal, nutrition_plan: nutrition_plan, day: 1, type: "dinner")
      create(:meal, nutrition_plan: nutrition_plan, day: 1, type: "breakfast")

      get "/v1/nutrition-plans/#{nutrition_plan.id}", headers: headers

      expect(response.parsed_body["meals"].map { |m| [ m["type"], m["time"] ] })
        .to eq([ [ "breakfast", "08:00" ], [ "dinner", "21:00" ], [ nil, nil ] ])
    end

    it "uses the default schedule for an owner without a profile" do
      user.profile.destroy!
      create(:meal, nutrition_plan: nutrition_plan, day: 1, type: "snack")

      get "/v1/nutrition-plans/#{nutrition_plan.id}", headers: headers

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["meals"].first["time"]).to eq("17:30")
    end
  end

  describe "POST /v1/nutrition-plans/generate response" do
    before do
      user.profile.update!(goal: "strength", sport: "strength", level: "intermediate",
                           days_per_week: 3, equipment: "gym", meal_times: { "lunch" => "13:15" })
      3.times { |i| create(:recipe, kcal: 300 + (i * 80)) }
    end

    it "carries each meal's date and the owner's time" do
      at([ 2026, 12, 16, 10 ]) { post "/v1/nutrition-plans/generate", headers: headers, as: :json }

      body = response.parsed_body
      expect(response).to have_http_status(:created)
      expect(body).to include("starts_on" => "2026-12-16", "ends_on" => "2026-12-22", "today_day" => 1)
      expect(body).to have_key("unfilled_meals")
      expect(body["meals"]).not_to be_empty
      body["meals"].each do |meal|
        expect(meal["date"]).to eq((Date.new(2026, 12, 16) + (meal["day"] - 1)).iso8601)
        expect(meal["time"]).to eq(meal["type"] == "lunch" ? "13:15" : Meal::DEFAULT_TIMES[meal["type"]])
      end
    end
  end
end
