# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: copying a range of a client's calendar to other dates.
RSpec.describe Calendar::CopyRange do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization, role: "coach").user }
  let(:link) { create(:coach_client, :active, organization: organization, coach: coach) }
  let(:client) { link.client }
  let(:monday) { Date.new(2027, 1, 4) }
  let(:block) { create(:block, organization: organization) }

  def copy(from: monday, to: monday + 6, targets: [ monday + 7 ], **options)
    described_class.new(organization: organization, coach_client: link, performed_by: coach, from: from, to: to,
                        targets: targets, **options).call
  end

  def undo
    Calendar::UndoOperation.new(organization: organization, coach_client: link, performed_by: coach).call
  end

  def error_code(code)
    raise_error(Calendar::Error) { |error| expect(error.code).to eq(code) }
  end

  def dated_meals(user)
    Meal.joins(:nutrition_plan).where(nutrition_plans: { user_id: user.id })
        .order(Arel.sql("nutrition_plans.starts_on + (meals.day - 1)"), :position)
        .pluck(Arel.sql("nutrition_plans.starts_on + (meals.day - 1)"), :type)
  end

  context "with a week of sessions and meals" do
    let!(:plan) { create(:training_plan, user: client, starts_on: monday) }
    let!(:tuesday) do
      create(:session, training_plan: plan, day: 2, name: "Fuerza", origin: "coach", source_block_id: block.id,
                       notes: "n", sport: "strength", type: "strength").tap do |session|
        create(:session_exercise, session: session, position: 0, sets: 4, reps: "6", intensity: "RPE 8",
                                  metrics: { "rpe" => 8 }, distance_m: 100)
      end
    end
    let!(:engine_thursday) { create(:session, training_plan: plan, day: 4, type: "run") }
    let!(:meal_plan) { create(:nutrition_plan, user: client, starts_on: monday) }
    let!(:meal) { create(:meal, nutrition_plan: meal_plan, day: 3, type: "dinner", time: "21:30", notes: "x") }

    it "duplicates the week one week later as snapshots keeping origin and source block" do
      result = copy

      expect(dated_sessions(client).map(&:first)).to eq([ monday + 1, monday + 3, monday + 8, monday + 10 ])
      copied = Session.where(calendar_operation_id: result.operation.id).order(:day).to_a
      expect(copied.map(&:origin)).to eq(%w[coach engine])
      expect(copied.first).to have_attributes(name: "Fuerza", notes: "n", sport: "strength", source_block_id: block.id)
      expect(copied.first.session_exercises.first)
        .to have_attributes(sets: 4, reps: "6", intensity: "RPE 8", metrics: { "rpe" => 8 }, distance_m: 100)
      expect(dated_meals(client)).to eq([ [ monday + 2, "dinner" ], [ monday + 9, "dinner" ] ])
      expect(Meal.find_by(calendar_operation_id: result.operation.id)).to have_attributes(time: "21:30", notes: "x")
      expect(result.operation).to have_attributes(kind: "copy", starts_on: monday + 7, ends_on: monday + 13)
      expect(result.report[:counts]).to include(sessions: 2, meals: 1, plans_created: 2)
    end

    it "copies to several targets and only the scope asked" do
      result = copy(targets: [ monday + 14, monday + 7 ], scope: "training")

      expect(dated_sessions(client).map(&:first))
        .to eq([ monday + 1, monday + 3, monday + 8, monday + 10, monday + 15, monday + 17 ])
      expect(dated_meals(client).size).to eq(1)
      expect(result.report[:counts]).to include(sessions: 4, meals: 0)
    end

    it "replaces the whole target range of the scope and reports what was there" do
      target_plan = create(:training_plan, user: client, starts_on: monday + 7, week: 2)
      other = create(:session, training_plan: target_plan, day: 7, name: "Domingo")

      result = copy(scope: "training")

      expect(Session.exists?(other.id)).to be(false)
      expect(result.report[:conflicts]).to eq([ { date: monday + 13, sessions: [
        { id: other.id, type: "strength", name: "Domingo", origin: "engine", completed: false }
      ], meals: [] } ])
      expect(result.report[:counts]).to include(sessions_removed: 1)
    end

    it "appends after what the targets hold" do
      target_plan = create(:training_plan, user: client, starts_on: monday + 7, week: 2)
      create(:session, training_plan: target_plan, day: 2, name: "Ya estaba")

      copy(mode: "append", scope: "training")

      expect(dated_sessions(client).select { |date, _| date == monday + 8 }.map(&:last)).to eq([ "Ya estaba", "Fuerza" ])
    end

    it "keeps a completed target item and reports it" do
      target_plan = create(:training_plan, user: client, starts_on: monday + 7, week: 2)
      done = create(:session, training_plan: target_plan, day: 2)
      create(:completion, user: client, kind: "session", entity_id: done.id, plan_id: target_plan.id)

      result = copy(scope: "training")

      expect(Session.exists?(done.id)).to be(true)
      expect(result.report[:kept]).to eq([ { type: "session", id: done.id, date: monday + 8 } ])
    end

    it "handles overlapping source and target ranges (sources are read first)" do
      copy(from: monday + 1, to: monday + 3, targets: [ monday + 2 ], scope: "training")

      expect(dated_sessions(client)).to eq([ [ monday + 1, "Fuerza" ], [ monday + 2, "Fuerza" ], [ monday + 4, nil ] ])
    end

    it "undoes an overlapping copy back to the previous rows (the source it replaced comes back with its id)" do
      before = plan_rows(client)

      copy(from: monday + 1, to: monday + 3, targets: [ monday + 2 ], scope: "training")
      expect(Session.exists?(engine_thursday.id)).to be(false)
      undo

      expect(plan_rows(client)).to eq(before)
    end

    it "writes nothing on a dry run but reports" do
      before = plan_rows(client)

      result = copy(dry_run: true)

      expect(result.operation).to be_nil
      expect(result.report[:counts]).to include(sessions: 2, meals: 1)
      expect(plan_rows(client)).to eq(before)
      expect(CalendarOperation.count).to eq(0)
    end

    it "is undone back to the previous rows" do
      target_plan = create(:training_plan, user: client, starts_on: monday + 7, week: 2)
      create(:session, training_plan: target_plan, day: 3, name: "Replaced")
      before = plan_rows(client)

      copy
      undo

      expect(plan_rows(client)).to eq(before)
    end
  end

  it "refuses an empty source range" do
    expect { copy }.to error_code("nothing_to_copy")
  end

  it "validates the range, targets, scope and mode" do
    expect { copy(to: monday - 1) }.to error_code("until_before_start")
    expect { copy(to: monday + 28) }.to error_code("span_too_long")
    expect { copy(targets: []) }.to error_code("invalid_targets")
    expect { copy(targets: Array.new(13) { |i| monday + (7 * (i + 1)) }) }.to error_code("invalid_targets")
    expect { copy(targets: [ "2027-02-30" ]) }.to error_code("invalid_dates")
    expect { copy(from: "nope") }.to error_code("invalid_dates")
    expect { copy(scope: "everything") }.to error_code("invalid_scope")
    expect { copy(mode: "merge") }.to error_code("invalid_mode")
  end

  it "refuses a link that is not active, and one of another organization" do
    link.update!(status: "archived", archived_at: Time.current)
    expect { copy }.to error_code("client_not_active")

    other = create(:coach_client, :active)
    expect do
      described_class.new(organization: organization, coach_client: other, performed_by: coach, from: monday,
                          to: monday, targets: [ monday + 7 ]).call
    end.to raise_error(ActiveRecord::RecordNotFound)
  end
end
