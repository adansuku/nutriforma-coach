# frozen_string_literal: true

require "rails_helper"

# NUTRI-050: the coach's home. Every list only covers the clients in the
# user's view_clients reach; "today" is 2027-01-13 (Wednesday) in the app
# zone (Madrid) unless X-Time-Zone says otherwise.
RSpec.describe "V1 organization dashboard", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2027, 1, 13) }
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { active_link(name: "Ana") }
  let(:client) { link.client }

  # `now:` metadata moves the clock within the same UTC day.
  around { |example| travel_to(example.metadata.fetch(:now, Time.utc(2027, 1, 13, 10))) { example.run } }

  def active_link(coach: self.coach, accepted_on: today - 30, name: "Client")
    create(:coach_client, :active, organization: organization, coach: coach,
                                   client: create(:user, name: name), accepted_at: accepted_on.in_time_zone.change(hour: 9))
  end

  def get_dashboard(user, headers: {})
    get "/v1/organizations/#{organization.id}/dashboard", headers: auth_header_for(user).merge(headers)
    response.parsed_body
  end

  def at_noon(date)
    date.in_time_zone.change(hour: 12)
  end

  describe "access" do
    it "is 401 without a token" do
      get "/v1/organizations/#{organization.id}/dashboard"

      expect(response).to have_http_status(:unauthorized)
    end

    it "is 404 for a non-member and for the owner of another organization" do
      [ create(:user), create(:membership, :owner).user ].each do |user|
        get_dashboard(user)
        expect(response).to have_http_status(:not_found)
      end
    end

    # Athletes are never members (Membership::ROLES), so the matrix row
    # athlete: false on view_clients is enforced by the membership lookup.
    it "is 404 for the organization's own client (an athlete is not a member)" do
      get_dashboard(client)

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "counts" do
    it "counts the active and invited links in reach, never the archived ones" do
      link
      active_link(coach: owner)
      create(:coach_client, organization: organization, coach: coach)
      create(:coach_client, :expired, organization: organization, coach: coach)
      create(:coach_client, :archived, organization: organization, coach: coach)

      body = get_dashboard(owner)

      expect(response).to have_http_status(:ok)
      expect(body["organization_id"]).to eq(organization.id)
      expect(body["counts"]).to eq("active_clients" => 2, "invited_clients" => 2)
    end

    it "is zero with empty lists for an organization without clients" do
      expect(get_dashboard(owner)).to eq(
        "organization_id" => organization.id, "counts" => { "active_clients" => 0, "invited_clients" => 0 },
        "pending_checkins" => [], "skipped_sessions" => [], "alerts" => []
      )
    end
  end

  describe "reach per role" do
    let(:other_coach) { create(:membership, organization: organization, role: "coach").user }
    let(:assistant) { create(:membership, :assistant, organization: organization).user }
    let!(:others_link) { active_link(coach: other_coach, name: "Other") }

    before do
      create(:checkin, user: client, date: today)
      create(:checkin, user: others_link.client, date: today)
      create(:coach_client_assistant, coach_client: link, assistant: assistant)
    end

    it "shows the owner every client" do
      body = get_dashboard(owner)

      expect(body["counts"]["active_clients"]).to eq(2)
      expect(body["pending_checkins"].pluck("client_name")).to contain_exactly("Ana", "Other")
    end

    it "shows a coach only their own clients" do
      body = get_dashboard(coach)

      expect(body["counts"]["active_clients"]).to eq(1)
      expect(body["pending_checkins"].pluck("coach_client_id")).to eq([ link.id ])
    end

    it "shows an assistant only the clients assigned to them" do
      expect(get_dashboard(assistant)["pending_checkins"].pluck("coach_client_id")).to eq([ link.id ])

      spare = create(:membership, :assistant, organization: organization).user
      expect(get_dashboard(spare)).to include("counts" => { "active_clients" => 0, "invited_clients" => 0 },
                                              "pending_checkins" => [])
    end

    it "keeps an assistant's skipped sessions and alerts within the assigned clients" do
      [ client, others_link.client ].each do |user|
        create(:session, training_plan: create(:training_plan, user: user, starts_on: today - 7), day: 1)
      end
      create(:coach_client, organization: organization, coach: other_coach, expires_at: at_noon(today - 1))

      body = get_dashboard(assistant)

      expect(body["skipped_sessions"].pluck("coach_client_id")).to eq([ link.id ])
      expect(body["alerts"]).to be_empty
      expect(get_dashboard(owner)["alerts"].pluck("kind")).to eq([ "invitation_expired" ])
    end
  end

  describe "pending_checkins" do
    it "lists check-ins dated today-6..today, newest first, with their fields" do
      inside = create(:checkin, user: client, date: today - 6, week: 3, adherence: 2, energy: 5)
      newest = create(:checkin, user: client, date: today, week: 4)
      create(:checkin, user: client, date: today - 7)

      body = get_dashboard(coach)

      expect(body["pending_checkins"].pluck("checkin_id")).to eq([ newest.id, inside.id ])
      expect(body["pending_checkins"].last).to eq(
        "coach_client_id" => link.id, "client_name" => "Ana", "checkin_id" => inside.id,
        "date" => "2027-01-07", "week" => 3, "adherence" => 2, "energy" => 5
      )
    end

    it "ignores archived clients" do
      archived = active_link
      create(:checkin, user: archived.client, date: today)
      archived.update!(status: "archived", archived_at: Time.current)

      expect(get_dashboard(coach)["pending_checkins"]).to be_empty
    end

    it "caps the list at 20" do
      21.times { |i| create(:checkin, user: client, date: today - (i % 7)) }

      expect(get_dashboard(coach)["pending_checkins"].size).to eq(20)
    end

    it "takes today from X-Time-Zone", now: Time.utc(2027, 1, 13, 22, 30) do
      create(:checkin, user: client, date: today + 1)

      expect(get_dashboard(coach)["pending_checkins"]).to be_empty
      expect(get_dashboard(coach, headers: { "X-Time-Zone" => "Pacific/Kiritimati" })["pending_checkins"].size)
        .to eq(1)
    end
  end

  describe "skipped_sessions" do
    # Wednesday 2027-01-06 = today-7, so day N is dated 2027-01-0(5+N).
    let(:plan) { create(:training_plan, user: client, starts_on: today - 7) }

    it "lists the not completed sessions dated today-7..today-1, newest first" do
      first = create(:session, training_plan: plan, day: 1, name: "Tempo", type: "run")
      last = create(:session, training_plan: plan, day: 7)
      done = create(:session, training_plan: plan, day: 3)
      create(:session, training_plan: plan, day: 4, type: "rest")
      create(:completion, user: client, kind: "session", entity_id: done.id, plan_id: plan.id)
      create(:session, training_plan: create(:training_plan, user: client, starts_on: today - 8, week: 2), day: 1)
      create(:session, training_plan: create(:training_plan, user: client, starts_on: today, week: 3), day: 1)

      body = get_dashboard(coach)

      expect(body["skipped_sessions"].pluck("session_id")).to eq([ last.id, first.id ])
      expect(body["skipped_sessions"].last).to eq(
        "coach_client_id" => link.id, "client_name" => "Ana", "session_id" => first.id,
        "date" => "2027-01-06", "name" => "Tempo", "type" => "run"
      )
    end

    it "ignores archived clients and caps the list at 20" do
      21.times { |i| create(:session, training_plan: plan, day: (i % 7) + 1) }
      archived = active_link
      create(:session, training_plan: create(:training_plan, user: archived.client, starts_on: today - 7), day: 1)
      archived.update!(status: "archived", archived_at: Time.current)

      sessions = get_dashboard(coach)["skipped_sessions"]

      expect(sessions.size).to eq(20)
      expect(sessions.pluck("coach_client_id").uniq).to eq([ link.id ])
    end
  end

  describe "alerts" do
    def alerts(user = coach)
      get_dashboard(user)["alerts"]
    end

    it "flags an active client accepted 14+ days ago without a check-in in the last 14 days" do
      link
      silent = active_link(accepted_on: today - 14, name: "Silent")
      active_link(accepted_on: today - 13, name: "Recent")
      stale = active_link(name: "Stale")
      create(:checkin, user: stale.client, date: today - 14)
      fresh = active_link(name: "Fresh")
      create(:checkin, user: fresh.client, date: today - 13)

      expect(alerts).to contain_exactly(
        { "kind" => "no_checkin", "coach_client_id" => silent.id, "client_name" => "Silent",
          "date" => "2026-12-30", "detail" => nil },
        { "kind" => "no_checkin", "coach_client_id" => stale.id, "client_name" => "Stale",
          "date" => "2026-12-30", "detail" => nil },
        { "kind" => "no_checkin", "coach_client_id" => link.id, "client_name" => "Ana",
          "date" => "2026-12-14", "detail" => nil }
      )
    end

    it "flags injuries of active clients created in the last 7 days" do
      create(:checkin, user: client, date: today)
      profile = create(:profile, user: client)
      create(:injury, profile: profile, area: "knee", created_at: at_noon(today - 6))
      create(:injury, profile: profile, area: "back", created_at: at_noon(today - 7))
      archived = active_link
      create(:injury, profile: create(:profile, user: archived.client), created_at: Time.current)
      archived.update!(status: "archived", archived_at: Time.current)

      expect(alerts).to eq([ { "kind" => "injury", "coach_client_id" => link.id, "client_name" => "Ana",
                               "date" => "2027-01-07", "detail" => "knee" } ])
    end

    it "flags expired invitations, never open or revoked ones" do
      expired = create(:coach_client, organization: organization, coach: coach, email: "late@test.com",
                                      expires_at: at_noon(today - 2))
      create(:coach_client, organization: organization, coach: coach)
      create(:coach_client, :expired, :archived, organization: organization, coach: coach)

      expect(alerts).to eq([ { "kind" => "invitation_expired", "coach_client_id" => expired.id,
                               "client_name" => "late@test.com", "date" => "2027-01-11",
                               "detail" => "late@test.com" } ])
    end

    it "sorts every kind newest first and caps the list at 20" do
      create(:checkin, user: client, date: today)
      create(:injury, profile: create(:profile, user: client), created_at: at_noon(today - 1))
      20.times do |i|
        create(:coach_client, organization: organization, coach: coach, expires_at: at_noon(today - 2 - i))
      end

      list = alerts

      expect(list.size).to eq(20)
      expect(list.first).to include("kind" => "injury", "date" => "2027-01-12")
      expect(list.pluck("date")).to eq(list.pluck("date").sort.reverse)
    end

    it "only covers links in reach" do
      active_link(coach: create(:membership, organization: organization, role: "coach").user,
                  accepted_on: today - 20)

      expect(alerts(coach)).to be_empty
      expect(alerts(owner).size).to eq(1)
    end
  end
end
