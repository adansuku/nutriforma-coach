# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: applying training blocks to real dates of a client's plans.
RSpec.describe Calendar::ApplyBlock do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }

  def apply(block, **options)
    described_class.new(organization: organization, coach_client: link, block: block, performed_by: coach,
                        starts_on: monday, **options).call
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  describe "acceptance: an 8-week program in one call" do
    let(:strength) { session_block(organization, name: "Fuerza", sport: "strength", session_type: "strength") }
    let(:run) { session_block(organization, name: "Rodaje", exercises: 1) }
    let(:week) { training_week(organization, { 0 => strength, 2 => run, 4 => [ strength, run ] }) }
    let(:program) { training_program(organization, Array.new(8) { week }, name: "Programa 8 semanas") }

    it "creates 8 weekly training plans with the dated sessions and their exercises" do
      result = apply(program)

      plans = TrainingPlan.where(user_id: client.id).order(:starts_on)
      expect(plans.map(&:starts_on)).to eq(Array.new(8) { |i| monday + (i * 7) })
      expect(plans.map(&:week)).to eq((1..8).to_a)
      expect(plans.map { |plan| [ plan.origin, plan.status, plan.source_block_id ] }.uniq)
        .to eq([ [ "coach", "active", program.id ] ])
      expect(dated_sessions(client).first(4))
        .to eq([ [ monday, "Fuerza" ], [ monday + 2, "Rodaje" ], [ monday + 4, "Fuerza" ], [ monday + 4, "Rodaje" ] ])
      expect(dated_sessions(client).size).to eq(32)
      expect(dated_sessions(client).last).to eq([ monday + 53, "Rodaje" ])
      expect(result.report[:counts]).to include(sessions: 32, plans_created: 8, sessions_removed: 0)
      expect(result.operation).to have_attributes(kind: "apply", mode: "replace", block_id: program.id,
                                                  starts_on: monday, ends_on: monday + 55, performed_by_id: coach.id)
    end

    it "copies each session block as a snapshot: fields, exercises and trace" do
      apply(program)

      session = Session.joins(:training_plan).find_by!(training_plans: { starts_on: monday }, day: 1)
      expect(session).to have_attributes(name: "Fuerza", type: "strength", sport: "strength", origin: "coach",
                                         source_block_id: strength.id, position: 0, duration_minutes: nil)
      expect(session.calendar_operation_id).to eq(CalendarOperation.last.id)
      expect(session.session_exercises.map { |row| row.slice(:exercise_id, :sets, :rpe, :intensity, :metrics).values })
        .to eq(strength.block_exercises.map { |row| [ row.exercise_id, row.sets, 8, "RPE 8", { "rpe" => 8 } ] })
      expect(session.session_exercises.first)
        .to have_attributes(reps: "8", rest_seconds: 60, duration_seconds: 30, distance_m: 100, rounds: 2, notes: "n0")
    end

    it "keeps two sessions on the same day in the block's order" do
      apply(program)

      plan = TrainingPlan.find_by!(user_id: client.id, starts_on: monday)
      expect(plan.sessions.where(day: 5).map { |s| [ s.position, s.name ] }).to eq([ [ 0, "Fuerza" ], [ 1, "Rodaje" ] ])
    end
  end

  describe "replace and append" do
    let(:block) { session_block(organization, name: "Nueva") }
    let(:plan) { create(:training_plan, user: client, starts_on: monday, week: 3) }
    let!(:existing) { create(:session, training_plan: plan, day: 1, position: 0) }

    it "replace removes the date's sessions and writes into the plan that covers it" do
      result = apply(block)

      expect(Session.exists?(existing.id)).to be(false)
      expect(plan.reload.sessions.map(&:name)).to eq([ "Nueva" ])
      expect(result.report[:counts]).to include(sessions: 1, sessions_removed: 1, plans_created: 0)
      expect(result.report[:conflicts]).to eq([ { date: monday, meals: [],
                                                  sessions: [ { id: existing.id, type: "strength", name: nil,
                                                                origin: "engine", completed: false } ] } ])
    end

    it "append adds after the date's sessions" do
      apply(block, mode: "append")

      expect(plan.reload.sessions.map { |s| [ s.position, s.name ] }).to eq([ [ 0, nil ], [ 1, "Nueva" ] ])
    end

    it "never removes a completed session: it is kept and reported" do
      create(:completion, user: client, kind: "session", entity_id: existing.id, plan_id: plan.id)

      result = apply(block)

      expect(Session.exists?(existing.id)).to be(true)
      expect(plan.reload.sessions.map { |s| [ s.position, s.name ] }).to eq([ [ 0, nil ], [ 1, "Nueva" ] ])
      expect(result.report[:kept]).to eq([ { type: "session", id: existing.id, date: monday } ])
      expect(result.report[:conflicts].first[:sessions].first[:completed]).to be(true)
    end

    it "replace removes the date's sessions from every overlapping plan" do
      overlapping = create(:training_plan, user: client, starts_on: monday - 3, week: 1)
      other = create(:session, training_plan: overlapping, day: 4)

      result = apply(block)

      expect([ Session.exists?(existing.id), Session.exists?(other.id) ]).to eq([ false, false ])
      expect(result.report[:conflicts].first[:sessions].map { |s| s[:id] }).to contain_exactly(existing.id, other.id)
    end

    it "leaves other dates alone" do
      other_day = create(:session, training_plan: plan, day: 2)

      apply(block)

      expect(Session.exists?(other_day.id)).to be(true)
    end
  end

  describe "plan windows" do
    let(:block) { session_block(organization, name: "S", exercises: 0) }

    it "puts dates into an overlapping engine plan that covers them" do
      engine = create(:training_plan, user: client, starts_on: monday - 2, week: 1)

      apply(block, until_on: monday + 6)

      expect(engine.reload.sessions.map(&:day)).to eq([ 3, 4, 5, 6, 7 ])
      expect(TrainingPlan.where(user_id: client.id).where.not(id: engine.id).pluck(:starts_on, :week))
        .to eq([ [ monday + 5, 2 ] ])
    end

    it "creates plans before an existing one on its 7-day grid" do
      create(:training_plan, user: client, starts_on: Date.new(2027, 1, 20), week: 4) # a Wednesday

      apply(block, until_on: monday + 2)

      expect(TrainingPlan.where(user_id: client.id).order(:starts_on).pluck(:starts_on, :week))
        .to eq([ [ Date.new(2026, 12, 30), 5 ], [ Date.new(2027, 1, 6), 6 ], [ Date.new(2027, 1, 20), 4 ] ])
      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 1, monday + 2 ])
    end

    it "anchors on the client's nutrition plans when there is no training plan" do
      create(:nutrition_plan, user: client, starts_on: Date.new(2027, 1, 1)) # a Friday

      apply(block)

      expect(TrainingPlan.find_by!(user_id: client.id).starts_on).to eq(Date.new(2027, 1, 1))
    end
  end

  describe "tiling" do
    let(:block) { session_block(organization, name: "S", exercises: 0) }

    it "repeats a session on the given weekdays up to until" do
      result = apply(block, until_on: monday + 13, weekdays: [ 1, 3, 5 ])

      expect(dated_sessions(client).map { |date, _| date.cwday }).to eq([ 1, 3, 5, 1, 3, 5 ])
      expect(result.operation.payload["options"])
        .to eq("starts_on" => "2027-01-04", "until" => "2027-01-17", "weekdays" => [ 1, 3, 5 ], "mode" => "replace",
               "meal_type" => nil)
    end

    it "repeats a week and cuts it at until mid-week" do
      week = training_week(organization, { 0 => block, 3 => block, 5 => block })

      apply(week, until_on: monday + 10)

      expect(dated_sessions(client).map(&:first)).to eq([ monday, monday + 3, monday + 5, monday + 7, monday + 10 ])
    end
  end

  describe "dry run" do
    let(:block) { session_block(organization, name: "S") }

    it "writes nothing and returns the same report" do
      plan = create(:training_plan, user: client, starts_on: monday)
      create(:session, training_plan: plan, day: 1)

      result = nil

      expect { result = apply(block, dry_run: true) }
        .not_to change { [ plan_rows(client), CalendarOperation.count ] }
      expect(result.operation).to be_nil
      expect(result.report[:counts]).to include(sessions: 1, sessions_removed: 1)
      expect(result.report[:conflicts].size).to eq(1)
    end
  end

  it "keeps the plan unchanged when the block is edited after applying" do
    block = session_block(organization, name: "Antes")
    apply(block)

    block.update!(name: "Después")
    block.block_exercises.first.update!(sets: 99)

    session = Session.joins(:training_plan).find_by!(training_plans: { user_id: client.id })
    expect(session.name).to eq("Antes")
    expect(session.session_exercises.map(&:sets)).to eq([ 3, 4 ])
  end

  it "warns when the block's sport is not the client's" do
    create(:profile, user: client, sport: "trail")

    result = apply(session_block(organization, sport: "strength"))

    expect(result.report[:warnings]).to contain_exactly(include(code: "sport_mismatch", sport: "strength",
                                                                client_sport: "trail"))
    expect(result.operation).to be_persisted
  end

  describe "refusals" do
    let(:block) { session_block(organization) }

    it "refuses a link that is not active" do
      link.update!(status: "archived", archived_at: Time.current)

      expect { apply(block) }.to error_code("client_not_active")
      expect(CalendarOperation.count).to eq(0)
    end

    it "refuses an invited link" do
      invited = create(:coach_client, organization: organization, coach: coach)

      expect do
        described_class.new(organization: organization, coach_client: invited, block: block, performed_by: coach,
                            starts_on: monday).call
      end.to error_code("client_not_active")
    end

    it "treats a block of another organization as not found" do
      expect { apply(session_block(create(:organization))) }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "treats a link of another organization as not found" do
      other = create(:coach_client, :active)

      expect do
        described_class.new(organization: organization, coach_client: other, block: block, performed_by: coach,
                            starts_on: monday).call
      end.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "refuses a span over 364 days, until before starts_on and bad options" do
      expect { apply(block, until_on: monday + 364) }.to error_code("span_too_long")
      expect { apply(block, until_on: monday - 1) }.to error_code("until_before_start")
      expect { apply(block, mode: "merge") }.to error_code("invalid_mode")
      expect { apply(block, weekdays: [ 0, 8 ]) }.to error_code("invalid_weekdays")
      expect { apply(block, starts_on: "2027-13-01") }.to error_code("invalid_dates")
      expect { apply(block, starts_on: nil) }.to error_code("invalid_dates")
      expect(CalendarOperation.count).to eq(0)
    end

    it "accepts the dates and weekdays as strings" do
      result = apply(block, starts_on: "2027-01-04", until_on: "2027-01-10", weekdays: %w[2 4])

      expect(dated_sessions(client).map(&:first)).to eq([ monday + 1, monday + 3 ])
      expect(result.operation.ends_on).to eq(monday + 6)
    end

    it "refuses a tree deeper than the block depth cap" do
      nested = training_week(organization, { 0 => block })
      4.times { nested = training_program(organization, [ nested ]) }

      expect { apply(nested) }.to error_code("too_deep")
    end

    it "refuses a block with nothing to lay on those dates" do
      expect { apply(training_program(organization, [])) }.to error_code("nothing_to_apply")
      expect { apply(block, weekdays: [ 7 ]) }.to error_code("nothing_to_apply")
    end
  end
end
