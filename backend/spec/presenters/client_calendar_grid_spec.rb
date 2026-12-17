# frozen_string_literal: true

require "rails_helper"

# NUTRI-053: the days of a client's calendar page (sessions, meals, day
# kcal and its deviation from the covering nutrition plan's target).
RSpec.describe ClientCalendarGrid do
  let(:organization) { create(:organization) }
  let(:client) { create(:user) }
  let(:monday) { Date.new(2026, 12, 14) }
  let(:training_plan) { create(:training_plan, user: client, starts_on: monday) }
  let(:nutrition_plan) { create(:nutrition_plan, user: client, starts_on: monday, target_kcal: 2000) }
  let(:oats) { create(:recipe, name: "Avena", kcal: 500) }
  let(:pasta) { create(:recipe, name: "Pasta", kcal: 750) }

  def grid(filter: "all", from: monday, to: monday + 6)
    query = ClientCalendarQuery.new(organization: organization, client: client, from: from, to: to)
    described_class.new(query, filter: filter)
  end

  it "lists every date of the range, empty ones too" do
    days = grid.days

    expect(days.map(&:date)).to eq((monday..monday + 6).to_a)
    expect(days).to all(be_empty)
    expect(grid).to be_empty
    expect(grid.day(monday + 7)).to be_nil
  end

  it "places sessions and meals on their date, with exercises and completion" do
    session = create(:session, training_plan: training_plan, day: 2, name: "Fuerza A")
    create_list(:session_exercise, 2, session: session)
    meal = create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 3, type: "breakfast")
    create(:completion, user: client, kind: "session", entity_id: session.id, plan_id: training_plan.id)

    tuesday = grid.day(monday + 1)
    expect(tuesday.sessions.map(&:record)).to eq([ session ])
    expect(tuesday.sessions.first).to have_attributes(completed: true, exercise_count: 2)
    expect(grid.day(monday + 2).meals.map(&:record)).to eq([ meal ])
    expect(grid.counts).to eq(sessions: 1, completed: 1, meals: 1)
  end

  it "orders a day's meals by time (own time, else the client's schedule)" do
    create(:profile, user: client, meal_times: { "dinner" => "20:00" })
    dinner = create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 1, type: "dinner", position: 0)
    lunch = create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 1, type: "lunch", position: 1)
    late = create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 1, type: "snack", time: "23:00", position: 2)

    meals = grid.day(monday).meals
    expect(meals.map(&:record)).to eq([ lunch, dinner, late ])
    expect(meals.map(&:time)).to eq(%w[14:00 20:00 23:00])
  end

  it "computes the day's kcal as recipe kcal × servings (nil servings count as 1) and its deviation" do
    create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 1, type: "breakfast", servings: nil)
    create(:meal, nutrition_plan: nutrition_plan, recipe: pasta, day: 1, type: "lunch", servings: 2.0)

    day = grid.day(monday)
    expect(day.meals.map(&:kcal)).to eq([ 500.0, 1500.0 ])
    expect(day).to have_attributes(kcal: 2000, kcal_complete: true)
    expect(day.deviation).to include(actual: 2000, target: 2000, diff: 0, percent: 0.0, level: :ok)
  end

  it "flags a day whose recipe has no kcal and grades a far day as off" do
    create(:meal, nutrition_plan: nutrition_plan, recipe: create(:recipe, kcal: nil), day: 1, type: "breakfast")
    create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 1, type: "lunch")

    day = grid.day(monday)
    expect(day).to have_attributes(kcal: 500, kcal_complete: false)
    expect(day.deviation).to include(level: :off, percent: -75.0)
  end

  it "has no kcal nor deviation without meals, nor deviation without a target" do
    nutrition_plan.update!(target_kcal: nil)
    create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 2, type: "lunch")

    expect(grid.day(monday)).to have_attributes(kcal: nil, deviation: nil)
    expect(grid.day(monday + 1)).to have_attributes(kcal: 500, deviation: nil)
  end

  it "takes the target of the latest plan covering the date" do
    create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 4, type: "lunch")
    create(:nutrition_plan, user: client, starts_on: monday + 2, target_kcal: 550)
    create(:nutrition_plan, user: client, starts_on: monday - 7, target_kcal: 9000)

    expect(grid.day(monday + 3).deviation).to include(target: 550, level: :warn)
  end

  it "hides meals with the training filter and sessions with the nutrition one" do
    create(:session, training_plan: training_plan, day: 1)
    create(:meal, nutrition_plan: nutrition_plan, recipe: oats, day: 1)

    expect(grid(filter: "training").day(monday)).to have_attributes(meals: [], kcal: nil)
    expect(grid(filter: "training").day(monday).sessions.size).to eq(1)
    expect(grid(filter: "nutrition").day(monday)).to have_attributes(sessions: [])
    expect(grid(filter: "nutrition").counts).to eq(sessions: 0, completed: 0, meals: 1)
    expect(grid(filter: "bogus").day(monday).sessions.size).to eq(1)
  end
end
