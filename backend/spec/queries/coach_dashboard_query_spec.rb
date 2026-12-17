# frozen_string_literal: true

require "rails_helper"

# The coach's home (NUTRI-050), rendered by the backoffice at /admin/panel
# (NUTRI-073). Rules ported from the request spec of the removed API endpoint
# (NUTRI-074). "Today" is 2027-01-13 (Wednesday) in the app zone (Madrid).
RSpec.describe CoachDashboardQuery do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2027, 1, 13) }
  let(:organization) { create(:organization) }
  let(:owner) { create(:membership, :owner, organization: organization).user }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { active_link(name: "Ana") }
  let(:client) { link.client }

  around { |example| travel_to(Time.utc(2027, 1, 13, 10)) { example.run } }

  def active_link(coach: self.coach, accepted_on: today - 30, name: "Client")
    create(:coach_client, :active, organization: organization, coach: coach,
                                   client: create(:user, name: name), accepted_at: accepted_on.in_time_zone.change(hour: 9))
  end

  # The organization's links within the user's view_clients reach, as the
  # backoffice passes them (policy_scope).
  def query(user = coach, on: today)
    links = CoachClientPolicy::Scope.new(user, organization.coach_clients).resolve
    described_class.new(links: links, today: on)
  end

  def at_noon(date)
    date.in_time_zone.change(hour: 12)
  end

  describe "#counts" do
    it "counts the active and invited links in reach, never the archived ones" do
      link
      active_link(coach: owner)
      create(:coach_client, organization: organization, coach: coach)
      create(:coach_client, :expired, organization: organization, coach: coach)
      create(:coach_client, :archived, organization: organization, coach: coach)

      expect(query(owner).counts).to eq(active_clients: 2, invited_clients: 2)
    end

    it "is zero with empty lists for an organization without clients" do
      result = query(owner)

      expect(result.counts).to eq(active_clients: 0, invited_clients: 0)
      expect([ result.pending_checkins, result.skipped_sessions, result.alerts ]).to all(be_empty)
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

    it "covers every client for the owner, own clients for a coach and assigned ones for an assistant" do
      expect(query(owner).pending_checkins.map(&:user_id)).to contain_exactly(client.id, others_link.client_id)
      expect(query(coach).pending_checkins.map(&:user_id)).to eq([ client.id ])
      expect(query(coach).counts[:active_clients]).to eq(1)
      expect(query(assistant).pending_checkins.map(&:user_id)).to eq([ client.id ])

      spare = create(:membership, :assistant, organization: organization).user
      expect(query(spare).counts).to eq(active_clients: 0, invited_clients: 0)
      expect(query(spare).pending_checkins).to be_empty
    end

    it "keeps an assistant's skipped sessions and alerts within the assigned clients" do
      [ client, others_link.client ].each do |user|
        create(:session, training_plan: create(:training_plan, user: user, starts_on: today - 7), day: 1)
      end
      create(:coach_client, organization: organization, coach: other_coach, expires_at: at_noon(today - 1))

      expect(query(assistant).skipped_sessions.map { |s| s.read_attribute("client_id") }).to eq([ client.id ])
      expect(query(assistant).alerts).to be_empty
      expect(query(owner).alerts.pluck(:kind)).to eq([ "invitation_expired" ])
    end
  end

  describe "#pending_checkins" do
    it "lists check-ins dated today-6..today, newest first" do
      inside = create(:checkin, user: client, date: today - 6)
      newest = create(:checkin, user: client, date: today)
      create(:checkin, user: client, date: today - 7)

      expect(query.pending_checkins).to eq([ newest, inside ])
    end

    it "ignores archived clients" do
      archived = active_link
      create(:checkin, user: archived.client, date: today)
      archived.update!(status: "archived", archived_at: Time.current)

      expect(query.pending_checkins).to be_empty
    end

    it "caps the list at 20" do
      21.times { |i| create(:checkin, user: client, date: today - (i % 7)) }

      expect(query.pending_checkins.size).to eq(20)
    end

    it "takes today from the caller" do
      create(:checkin, user: client, date: today + 1)

      expect(query.pending_checkins).to be_empty
      expect(query(on: today + 1).pending_checkins.size).to eq(1)
    end
  end

  describe "#skipped_sessions" do
    # Wednesday 2027-01-06 = today-7, so day N is dated 2027-01-0(5+N).
    let(:plan) { create(:training_plan, user: client, starts_on: today - 7) }

    it "lists the not completed, non-rest sessions dated today-7..today-1, newest first" do
      first = create(:session, training_plan: plan, day: 1, name: "Tempo", type: "run")
      last = create(:session, training_plan: plan, day: 7)
      done = create(:session, training_plan: plan, day: 3)
      create(:session, training_plan: plan, day: 4, type: "rest")
      create(:completion, user: client, kind: "session", entity_id: done.id, plan_id: plan.id)
      create(:session, training_plan: create(:training_plan, user: client, starts_on: today - 8, week: 2), day: 1)
      create(:session, training_plan: create(:training_plan, user: client, starts_on: today, week: 3), day: 1)

      sessions = query.skipped_sessions

      expect(sessions.map(&:id)).to eq([ last.id, first.id ])
      expect(sessions.last.read_attribute("on_date")).to eq(Date.new(2027, 1, 6))
      expect(sessions.last.read_attribute("client_id")).to eq(client.id)
    end

    it "ignores archived clients and caps the list at 20" do
      21.times { |i| create(:session, training_plan: plan, day: (i % 7) + 1) }
      archived = active_link
      create(:session, training_plan: create(:training_plan, user: archived.client, starts_on: today - 7), day: 1)
      archived.update!(status: "archived", archived_at: Time.current)

      sessions = query.skipped_sessions

      expect(sessions.size).to eq(20)
      expect(sessions.map { |s| s.read_attribute("client_id") }.uniq).to eq([ client.id ])
    end
  end

  describe "#alerts" do
    it "flags an active client accepted 14+ days ago without a check-in in the last 14 days" do
      link
      silent = active_link(accepted_on: today - 14, name: "Silent")
      active_link(accepted_on: today - 13, name: "Recent")
      stale = active_link(name: "Stale")
      create(:checkin, user: stale.client, date: today - 14)
      fresh = active_link(name: "Fresh")
      create(:checkin, user: fresh.client, date: today - 13)

      expect(query.alerts).to contain_exactly(
        { kind: "no_checkin", link: silent, date: Date.new(2026, 12, 30), detail: nil },
        { kind: "no_checkin", link: stale, date: Date.new(2026, 12, 30), detail: nil },
        { kind: "no_checkin", link: link, date: Date.new(2026, 12, 14), detail: nil }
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

      expect(query.alerts).to eq([ { kind: "injury", link: link, date: Date.new(2027, 1, 7), detail: "knee" } ])
    end

    it "flags expired invitations, never open or revoked ones" do
      expired = create(:coach_client, organization: organization, coach: coach, email: "late@test.com",
                                      expires_at: at_noon(today - 2))
      create(:coach_client, organization: organization, coach: coach)
      create(:coach_client, :expired, :archived, organization: organization, coach: coach)

      expect(query.alerts).to eq([ { kind: "invitation_expired", link: expired, date: Date.new(2027, 1, 11),
                                     detail: "late@test.com" } ])
    end

    it "sorts every kind newest first and caps the list at 20" do
      create(:checkin, user: client, date: today)
      create(:injury, profile: create(:profile, user: client), created_at: at_noon(today - 1))
      20.times do |i|
        create(:coach_client, organization: organization, coach: coach, expires_at: at_noon(today - 2 - i))
      end

      list = query.alerts

      expect(list.size).to eq(20)
      expect(list.first).to include(kind: "injury", date: Date.new(2027, 1, 12))
      expect(list.pluck(:date)).to eq(list.pluck(:date).sort.reverse)
    end

    it "only covers links in reach" do
      active_link(coach: create(:membership, organization: organization, role: "coach").user,
                  accepted_on: today - 20)

      expect(query(coach).alerts).to be_empty
      expect(query(owner).alerts.size).to eq(1)
    end
  end
end
