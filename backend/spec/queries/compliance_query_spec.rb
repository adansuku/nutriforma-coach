# frozen_string_literal: true

require "rails_helper"

RSpec.describe ComplianceQuery do
  let(:user) { create(:user) }
  let(:today) { Date.new(2026, 12, 16) } # Wednesday
  let(:monday) { Date.new(2026, 12, 14) }

  def call(for_user = user) = described_class.new(for_user, today: today).call

  def training_plan(starts_on: monday, owner: user, **attrs)
    create(:training_plan, user: owner, starts_on: starts_on, **attrs)
  end

  def nutrition_plan(starts_on: monday, owner: user, **attrs)
    create(:nutrition_plan, user: owner, starts_on: starts_on, **attrs)
  end

  def complete(item, owner: user, kind: "session")
    plan_id = item.respond_to?(:training_plan_id) ? item.training_plan_id : item.nutrition_plan_id
    create(:completion, user: owner, kind: kind, entity_id: item.id, plan_id: plan_id)
  end

  def status_of(result, date) = result[:week].find { |d| d[:date] == date }[:status]

  it "has no data for a user without plans" do
    expect(call).to include(streak: 0, workouts_done: 0, has_data: false)
    expect(call[:weeks].size).to eq(8)
  end

  it "maps a session to starts_on + day - 1 and marks it fulfilled when completed" do
    session = create(:session, training_plan: training_plan, day: 2)
    complete(session)
    result = call
    expect(status_of(result, monday + 1)).to eq(:fulfilled)
    expect(result).to include(streak: 1, workouts_done: 1, has_data: true)
  end

  it "counts a late completion for the planned day" do
    session = create(:session, training_plan: training_plan, day: 1)
    create(:completion, user: user, kind: "session", entity_id: session.id, plan_id: session.training_plan_id,
                        completed_at: today.in_time_zone)
    expect(status_of(call, monday)).to eq(:fulfilled)
  end

  it "marks a past planned day without completion as missed and breaks the streak" do
    plan = training_plan
    create(:session, training_plan: plan, day: 1).tap { |s| complete(s) }
    create(:session, training_plan: plan, day: 2)
    create(:session, training_plan: plan, day: 3).tap { |s| complete(s) }
    result = call
    expect(status_of(result, monday + 1)).to eq(:missed)
    expect(result[:streak]).to eq(1)
  end

  it "ignores rest sessions (no training day, no workout)" do
    create(:session, training_plan: training_plan, day: 1, type: "rest")
    result = call
    expect(status_of(result, monday)).to eq(:none)
    expect(result[:weeks].last).to include(workouts_planned: 0)
  end

  it "uses meals on days without workouts" do
    plan = nutrition_plan
    meals = create_list(:meal, 3, nutrition_plan: plan, day: 1)
    meals.first(2).each { |m| complete(m, kind: "meal") }
    expect(status_of(call, monday)).to eq(:fulfilled)
  end

  it "ignores meals on training days" do
    create(:session, training_plan: training_plan, day: 1).tap { |s| complete(s) }
    create(:meal, nutrition_plan: nutrition_plan, day: 1)
    expect(status_of(call, monday)).to eq(:fulfilled)
  end

  it "lets the latest plan win on overlap" do
    old_plan = training_plan(starts_on: monday - 2)
    new_plan = training_plan(starts_on: monday)
    old_session = create(:session, training_plan: old_plan, day: 3) # monday, shadowed
    create(:session, training_plan: new_plan, day: 1).tap { |s| complete(s) }
    expect(status_of(call, monday)).to eq(:fulfilled)
    expect(old_session).to be_persisted
    expect(call[:weeks].last).to include(workouts_planned: 1)
  end

  it "ignores completions of a plan that no longer exists" do
    session = create(:session, training_plan: training_plan, day: 1)
    complete(session)
    session.training_plan.destroy!
    expect(call).to include(workouts_done: 0, has_data: false)
  end

  describe "week regenerated in place (profile or injury change)" do
    it "keeps the days fulfilled before the sessions were recreated" do
      plan = training_plan
      old = (1..2).map { |day| create(:session, training_plan: plan, day: day).tap { |s| complete_on(s, day) } }
      old.each(&:destroy!)
      (1..3).each { |day| create(:session, training_plan: plan, day: day) }

      result = call
      expect(result[:week].first(3).map { |d| d[:status] }).to eq(%i[fulfilled fulfilled pending])
      expect(result).to include(streak: 2, workouts_done: 2)
    end

    it "keeps a workout done on a day that is a rest day in the new week" do
      plan = training_plan
      create(:session, training_plan: plan, day: 1).tap { |s| complete_on(s, 1) }.destroy!
      create(:session, training_plan: plan, day: 4)

      expect(status_of(call, monday)).to eq(:fulfilled)
      expect(call[:weeks].last).to include(workouts_planned: 2, workouts_done: 1)
    end

    it "counts a workout once when the recreated session is marked again" do
      plan = training_plan
      create(:session, training_plan: plan, day: 1).tap { |s| complete_on(s, 1) }.destroy!
      create(:session, training_plan: plan, day: 1).tap { |s| complete_on(s, 1) }

      expect(call[:weeks].last).to include(workouts_planned: 1, workouts_done: 1)
    end

    it "keeps the meals marked before they were recreated" do
      plan = nutrition_plan
      create_list(:meal, 2, nutrition_plan: plan, day: 1).each { |m| complete_on(m, 1, kind: "meal") }.each(&:destroy!)
      create_list(:meal, 4, nutrition_plan: plan, day: 1)

      expect(status_of(call, monday)).to eq(:fulfilled)
    end

    it "survives a real engine regeneration of the week" do
      create(:profile, user: user)
      create(:exercise)
      plan = training_plan(week: 1)
      create(:session, training_plan: plan, day: 1).tap { |s| complete_on(s, 1) }
      GenerateTrainingPlan.new(user, week: 1).call

      expect(status_of(call, monday)).to eq(:fulfilled)
    end

    def complete_on(item, day, kind: "session")
      plan_id = kind == "session" ? item.training_plan_id : item.nutrition_plan_id
      create(:completion, user: user, kind: kind, entity_id: item.id, plan_id: plan_id, day: day)
    end
  end

  it "counts a completed session whose plan changed after it was marked (undone move)" do
    session = create(:session, training_plan: training_plan, day: 1)
    create(:completion, user: user, kind: "session", entity_id: session.id, plan_id: SecureRandom.uuid)
    expect(status_of(call, monday)).to eq(:fulfilled)
  end

  it "counts a streak that started before the 8-week window" do
    10.times do |n|
      plan = training_plan(starts_on: monday - 7 * n, week: 10 - n)
      create(:session, training_plan: plan, day: 1).tap { |s| complete(s) }
    end
    expect(call).to include(streak: 10, workouts_done: 8)
  end

  it "ignores completions of other users on the same entity" do
    session = create(:session, training_plan: training_plan, day: 1)
    complete(session, owner: create(:user))
    expect(status_of(call, monday)).to eq(:missed)
  end

  it "does not leak other users' plans" do
    other = create(:user)
    create(:session, training_plan: training_plan(owner: other), day: 1).tap { |s| complete(s, owner: other) }
    expect(call).to include(has_data: false)
    expect(call(other)).to include(has_data: true, streak: 1)
  end

  it "includes plans older than the current week within the 8 weeks" do
    start = monday - 21
    create(:session, training_plan: training_plan(starts_on: start), day: 1).tap { |s| complete(s) }
    result = call
    expect(result[:weeks][4]).to include(week_start: start, planned_days: 1, percent: 100)
  end

  it "ignores plans without starts_on" do
    plan = create(:training_plan, user: user, starts_on: nil)
    create(:session, training_plan: plan, day: 1)
    expect(call[:has_data]).to be(false)
  end

  it "ignores a completion whose kind does not match the item type" do
    session = create(:session, training_plan: training_plan, day: 1)
    create(:completion, user: user, kind: "meal", entity_id: session.id, plan_id: session.training_plan_id)
    expect(status_of(call, monday)).to eq(:missed)
    expect(call[:workouts_done]).to eq(0)
  end

  it "marks a nutrition day with fewer than 2 completed meals as missed and resets the streak" do
    plan = nutrition_plan
    create(:meal, nutrition_plan: plan, day: 1).tap { |m| complete(m, kind: "meal") }
    create_list(:meal, 3, nutrition_plan: plan, day: 2).first.tap { |m| complete(m, kind: "meal") }
    result = call
    expect(status_of(result, monday)).to eq(:fulfilled)
    expect(status_of(result, monday + 1)).to eq(:missed)
    expect(result[:streak]).to eq(0)
  end

  it "does not count items beyond the 7 days of a plan or after the current week" do
    create(:session, training_plan: training_plan(starts_on: monday + 6), day: 2) # next Monday
    expect(call[:has_data]).to be(false)
  end

  it "uses a fixed number of queries regardless of data size" do
    plan = training_plan
    nplan = nutrition_plan
    count = lambda do
      n = 0
      sub = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, p| n += 1 unless p[:name] == "SCHEMA" }
      call
      ActiveSupport::Notifications.unsubscribe(sub)
      n
    end
    create(:session, training_plan: plan, day: 1)
    create(:meal, nutrition_plan: nplan, day: 1)
    baseline = count.call
    create_list(:session, 4, training_plan: plan, day: 2)
    create_list(:meal, 4, nutrition_plan: nplan, day: 2)
    expect(count.call).to eq(baseline)
  end
end
