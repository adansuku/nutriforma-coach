# frozen_string_literal: true

require "rails_helper"

# NUTRI-050: a client's file for the coach. Scope first with view_clients
# (out of reach → 404), then view_client_data. "Today" is 2027-01-13.
RSpec.describe "V1 client overview", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2027, 1, 13) }
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }

  around { |example| travel_to(Time.utc(2027, 1, 13, 10)) { example.run } }

  def get_overview(user, target = link)
    get "/v1/organizations/#{organization.id}/clients/#{target.id}/overview", headers: auth_header_for(user)
    response.parsed_body
  end

  describe "access" do
    let(:other_coach) { create(:membership, organization: organization, role: "coach").user }
    let(:assistant) { create(:membership, :assistant, organization: organization).user }

    before { create(:coach_client_assistant, coach_client: link, assistant: assistant) }

    it "lets the owner, the client's coach and an assigned assistant read it" do
      [ owner, coach, assistant ].each do |user|
        get_overview(user)
        expect(response).to have_http_status(:ok)
      end
    end

    it "is 404 for another coach, an unassigned assistant, the athlete, a non-member and another org's owner" do
      users = [ other_coach, create(:membership, :assistant, organization: organization).user, client,
                create(:user), create(:membership, :owner).user ]

      users.each do |user|
        get_overview(user)
        expect(response).to have_http_status(:not_found)
      end
    end

    it "is 404 for a client of another organization asked through this one" do
      get_overview(owner, create(:coach_client, :active))

      expect(response).to have_http_status(:not_found)
    end

    it "is 401 without a token" do
      get "/v1/organizations/#{organization.id}/clients/#{link.id}/overview"

      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe "an active client" do
    let!(:profile) { create(:profile, user: client, allergies: [ "gluten" ]) }

    it "returns the link, profile, active goals and injuries with the athlete-side shapes" do
      goal = create(:goal, profile: profile)
      create(:goal, profile: profile, status: "completed")
      injury = create(:injury, profile: profile, area: "knee")

      body = get_overview(coach)

      expect(body["client"]).to include("id" => link.id, "status" => "active",
                                        "client" => include("id" => client.id))
      expect(body["profile"]).to include("id" => profile.id, "user_id" => client.id, "allergies" => [ "gluten" ])
      expect(body["goals"].pluck("id")).to eq([ goal.id ])
      expect(body["goals"].first).to include("event_type" => "10k", "viability" => be_a(Hash))
      expect(body["injuries"]).to eq([ { "id" => injury.id, "profile_id" => profile.id, "area" => "knee",
                                         "note" => injury.note } ])
    end

    it "returns the last 8 check-ins, newest first" do
      checkins = (1..9).map { |week| create(:checkin, user: client, week: week, date: today - (63 - (week * 7))) }

      body = get_overview(coach)

      expect(body["checkins"].pluck("id")).to eq(checkins.last(8).reverse.map(&:id))
      expect(body["checkins"].first.keys).to match_array(CheckinSerializer::FIELDS.map(&:to_s))
    end

    it "returns the progress series of the last 12 weeks" do
      create(:measurement, user: client, date: today - 84, weight: 80.0)
      create(:measurement, user: client, date: today - 85, weight: 81.0)
      create(:checkin, user: client, date: today - 7, adherence: 4, energy: 3, performance: 5)

      progress = get_overview(coach)["progress"]

      expect(progress["weight"]).to eq([ { "date" => "2026-10-21", "value" => 80.0 } ])
      expect(progress["adherence"]).to eq([ { "date" => "2027-01-06", "value" => 4 } ])
      expect(progress.keys).to contain_exactly("weight", "adherence", "performance", "energy")
    end

    it "summarizes the plan covering today, else the most recent one" do
      create(:training_plan, user: client, starts_on: today - 20, week: 1)
      current = create(:training_plan, user: client, starts_on: today - 2, week: 2)
      create(:training_plan, user: client, starts_on: today + 5, week: 3)
      past = create(:nutrition_plan, user: client, starts_on: today - 20, target_kcal: 2100)
      create(:nutrition_plan, user: client, starts_on: today + 5, week: 2)

      plans = get_overview(coach)["plans"]

      expect(plans["training"]).to eq("id" => current.id, "origin" => "engine", "starts_on" => "2027-01-11",
                                      "ends_on" => "2027-01-17")
      expect(plans["nutrition"]).to eq("id" => past.id, "origin" => "engine", "starts_on" => "2026-12-24",
                                       "ends_on" => "2026-12-30", "target_kcal" => 2100)
    end

    it "returns nil profile and plans when the client has none" do
      profile.destroy!

      body = get_overview(coach)

      expect(body).to include("profile" => nil, "goals" => [], "injuries" => [],
                              "plans" => { "training" => nil, "nutrition" => nil })
    end
  end

  describe "a link without an active client" do
    let(:empty) do
      { "profile" => nil, "goals" => [], "injuries" => [], "checkins" => [],
        "progress" => { "weight" => [], "adherence" => [], "performance" => [], "energy" => [] },
        "plans" => { "training" => nil, "nutrition" => nil } }
    end

    it "returns the invitation with no client data" do
      invited = create(:coach_client, :with_email, organization: organization, coach: coach)

      body = get_overview(coach, invited)

      expect(response).to have_http_status(:ok)
      expect(body).to include(empty)
      expect(body["client"]).to include("id" => invited.id, "status" => "invited", "client" => nil,
                                        "code" => invited.code)
    end

    it "hides an archived (unlinked) client's data" do
      create(:profile, user: client)
      create(:checkin, user: client, date: today)
      link.update!(status: "archived", archived_at: Time.current)

      body = get_overview(owner)

      expect(response).to have_http_status(:ok)
      expect(body).to include(empty)
      expect(body["client"]).to include("status" => "archived")
    end
  end
end
