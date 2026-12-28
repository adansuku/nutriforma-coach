# frozen_string_literal: true

require "rails_helper"

# A client's file for the coach (NUTRI-050), rendered by the backoffice at
# /admin/panel/clients/:id (NUTRI-073). Rules ported from the request spec of
# the removed API endpoint (NUTRI-074). "Today" is 2027-01-13.
RSpec.describe ClientOverviewQuery do
  include ActiveSupport::Testing::TimeHelpers

  let(:today) { Date.new(2027, 1, 13) }
  let(:link) { create(:coach_client, :active) }
  let(:client) { link.client }
  let(:empty_progress) { { weight: [], adherence: [], performance: [], energy: [] } }

  around { |example| travel_to(Time.utc(2027, 1, 13, 10)) { example.run } }

  # Fresh from the database, as the backoffice loads it.
  def query(target = link)
    described_class.new(target.reload, today: today)
  end

  describe "an active client" do
    let!(:profile) { create(:profile, user: client) }

    it "returns the profile, the active goals by target date and the injuries" do
      later = create(:goal, profile: profile, target_date: today + 90)
      sooner = create(:goal, profile: profile, target_date: today + 30)
      create(:goal, profile: profile, status: "completed")
      injury = create(:injury, profile: profile, area: "knee")

      overview = query

      expect(overview.profile).to eq(profile)
      expect(overview.goals).to eq([ sooner, later ])
      expect(overview.injuries).to eq([ injury ])
    end

    it "returns the last 8 check-ins, newest first" do
      checkins = (1..9).map { |week| create(:checkin, user: client, week: week, date: today - (63 - (week * 7))) }

      expect(query.checkins).to eq(checkins.last(8).reverse)
    end

    it "returns the progress series of the last 12 weeks" do
      create(:measurement, user: client, date: today - 84, weight: 80.0)
      create(:measurement, user: client, date: today - 85, weight: 81.0)
      create(:checkin, user: client, date: today - 7, adherence: 4, energy: 3, performance: 5)

      progress = query.progress

      expect(progress[:weight]).to eq([ { date: Date.new(2026, 10, 21), value: 80.0 } ])
      expect(progress[:adherence]).to eq([ { date: Date.new(2027, 1, 6), value: 4 } ])
      expect(progress.keys).to contain_exactly(:weight, :adherence, :performance, :energy)
    end

    it "picks the plan covering today, else the most recent one" do
      create(:training_plan, user: client, starts_on: today - 20, week: 1)
      current = create(:training_plan, user: client, starts_on: today - 2, week: 2)
      create(:training_plan, user: client, starts_on: today + 5, week: 3)
      past = create(:nutrition_plan, user: client, starts_on: today - 20)
      create(:nutrition_plan, user: client, starts_on: today + 5, week: 2)

      expect(query.training_plan).to eq(current)
      expect(query.nutrition_plan).to eq(past)
    end

    it "returns no profile, goals, injuries or plans when the client has none" do
      profile.destroy!

      overview = query

      expect(overview.profile).to be_nil
      expect([ overview.goals, overview.injuries ]).to all(be_empty)
      expect([ overview.training_plan, overview.nutrition_plan ]).to all(be_nil)
    end
  end

  describe "a link without an active client" do
    def expect_empty(overview)
      expect(overview.profile).to be_nil
      expect([ overview.goals, overview.injuries, overview.checkins ]).to all(be_empty)
      expect(overview.progress).to eq(empty_progress)
      expect([ overview.training_plan, overview.nutrition_plan ]).to all(be_nil)
    end

    it "has no client data for an invitation" do
      expect_empty(query(create(:coach_client, :with_email)))
    end

    it "hides an archived (unlinked) client's data" do
      create(:profile, user: client)
      create(:checkin, user: client, date: today)
      create(:training_plan, user: client, starts_on: today)
      link.update!(status: "archived", archived_at: Time.current)

      expect_empty(query)
    end
  end

  describe "recent sessions (NUTRI-054)" do
    it "costs the same queries for one session as for several" do
      plan = create(:training_plan, user: client, starts_on: today - 6)
      count = lambda do
        queries = 0
        counter = ->(*, payload) { queries += 1 unless payload[:name] == "SCHEMA" }
        overview = query
        ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { overview.recent_sessions }
        queries
      end
      add = lambda do |day|
        session = create(:session, training_plan: plan, day: day)
        create(:session_feedback, user: client, session_id: session.id, skipped: true)
      end

      add.call(1)
      one = count.call
      (2..5).each { |day| add.call(day) }

      expect(count.call).to eq(one)
      expect(query.recent_sessions.map(&:state)).to eq([ :skipped ] * 5)
    end

    it "is empty for a link that is not active" do
      link.update!(status: "archived", archived_at: Time.current)

      expect(query.recent_sessions).to eq([])
    end
  end
end
