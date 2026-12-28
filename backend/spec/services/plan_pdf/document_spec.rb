# frozen_string_literal: true

require "rails_helper"

RSpec.describe PlanPdf::Document do
  include ActiveSupport::Testing::TimeHelpers

  let(:monday) { Date.new(2026, 12, 14) }
  let(:client) { create(:user, name: "Carla Núñez") }
  let!(:profile) { create(:profile, user: client, sport: "padel", goal: "health") }

  before { travel_to(Time.zone.local(2026, 12, 18, 12)) }

  def document(include: "all", from: monday, to: monday + 6, user: User.find(client.id))
    request = PlanPdf::Request.parse!(from: from, to: to, include: include, max_days: 92)
    described_class.call(client: user, request: request)
  end

  def day(content, date)
    content.weeks.flat_map(&:days).find { |entry| entry.date == date }
  end

  def training_plan(**) = create(:training_plan, user: client, starts_on: monday, **)
  def nutrition_plan(**) = create(:nutrition_plan, user: client, starts_on: monday, **)

  def recipe_with(foods, **attributes)
    create(:recipe, **attributes).tap do |recipe|
      foods.each { |food, grams| create(:recipe_food, recipe: recipe, food: food, quantity_g: grams) }
    end
  end

  describe "header" do
    before { create(:session, training_plan: training_plan) }

    it "has the client, the active coach, the organization, the goal and the next dated goal" do
      link = create(:coach_client, :active, client: client, coach: create(:user, :coach, name: "Pablo"))
      create(:goal, profile: profile, event_type: "10k", target_date: Date.new(2027, 3, 1))
      create(:goal, profile: profile, event_type: "marathon", target_date: Date.new(2027, 2, 1), status: "abandoned")

      expect(document.header).to have_attributes(
        client: "Carla Núñez", coach: "Pablo", organization: link.organization.name, sport: "Pádel", goal: "Salud",
        event: "10 km", event_date: Date.new(2027, 3, 1)
      )
    end

    # NUTRI-115
    it "labels a competition goal in both languages" do
      create(:goal, profile: profile, event_type: "competition", target_date: Date.new(2027, 3, 1))

      expect(document.header.event).to eq("Otra prueba o competición")
      expect(I18n.with_locale(:en) { PlanPdf::Header.new(client).call.event }).to eq("Other event or competition")
    end

    it "works without coach, profile or name" do
      create(:coach_client, :archived, client: client)
      profile.destroy!
      client.update!(name: nil)

      expect(document.header).to have_attributes(client: client.email, coach: nil, organization: nil, sport: nil, goal: nil, event: nil)
    end
  end

  describe "training" do
    it "gives each session its name, sport, notes and exercises with the metrics of its sport" do
      session = create(:session, training_plan: training_plan(origin: "coach"), origin: "coach", day: 2, name: "Bandeja", sport: "padel",
                                 type: "technique", notes: "Calienta antes")
      create(:session_exercise, session: session, exercise: create(:exercise, name: "Bandeja contra la pared"), sets: 4, reps: "12",
                                rpe: nil, rest_seconds: 45, notes: "Al tercio final", metrics: { "rir" => 2 }, position: 0)
      create(:session_exercise, session: session, exercise: create(:exercise, name: "Sombra"), sets: nil, reps: nil, rpe: nil,
                                rest_seconds: nil, rounds: 3, duration_seconds: 120, position: 1)

      content = document(include: "training")
      training = day(content, monday + 1).training

      expect(training.sessions.sole).to have_attributes(name: "Bandeja", type: "Técnica", sport: "Pádel", duration_minutes: 45,
                                                        notes: "Calienta antes", guide: nil)
      first, second = training.sessions.sole.exercises
      expect(first).to have_attributes(name: "Bandeja contra la pared", sets: 4, reps: "12", rest_seconds: 45, notes: "Al tercio final",
                                       metrics: [ { key: "rir", label: "RIR", value: "2" } ])
      expect(second.metrics.pluck(:key, :value)).to eq([ [ "rounds", "3" ], [ "duration_minutes", "2" ] ])
      expect(day(content, monday).nutrition).to be_nil
      expect(content.weeks.sole.shopping).to be_nil
    end

    it "explains an engine run that has no exercises, with the phase of its date" do
      profile.update!(sport: "trail")
      create(:session, training_plan: training_plan, type: "run", duration_minutes: 60)

      session = day(document, monday).training.sessions.sole

      expect(session).to have_attributes(name: nil, type: "Rodaje", exercises: [])
      expect(session.guide).to include(kind: "easy", summary: I18n.t("run_guide.summary.continuous"))
      expect(session.guide[:blocks].sum { |block| block[:minutes] }).to eq(60)
    end

    it "keeps several sessions of a day in order and tells rest from an unplanned day" do
      plan = training_plan
      create(:session, training_plan: plan, name: "Tarde", position: 1)
      create(:session, training_plan: plan, name: "Mañana", position: 0)
      create(:session, training_plan: plan, day: 2, type: "rest")

      content = document(to: monday + 7)

      expect(day(content, monday).training.sessions.map(&:name)).to eq(%w[Mañana Tarde])
      expect(day(content, monday + 1).training).to have_attributes(sessions: [], planned: true)
      expect(day(content, monday + 7).training).to have_attributes(sessions: [], planned: false)
    end
  end

  describe "overlapping plans" do
    it "leaves out the engine items of a plan covered by a newer one, never the coach's" do
      old = training_plan
      create(:session, training_plan: old, day: 3, name: "Motor vieja")
      create(:session, training_plan: old, day: 3, name: "Del entrenador", origin: "coach")
      create(:session, training_plan: old, day: 2, name: "Antes del solape")
      create(:session, training_plan: create(:training_plan, user: client, starts_on: monday + 2, week: 2), day: 1, name: "Motor nueva")

      content = document(include: "training")

      expect(day(content, monday + 1).training.sessions.map(&:name)).to eq([ "Antes del solape" ])
      expect(day(content, monday + 2).training.sessions.map(&:name)).to contain_exactly("Del entrenador", "Motor nueva")
    end

    it "does the same with the meals, also in the totals and the shopping list" do
      old = nutrition_plan
      stale, own, current = [ 100, 200, 300 ].map do |kcal|
        recipe_with({ create(:food, name: "Comida #{kcal}") => 50 }, name: "Plato #{kcal}", kcal: kcal)
      end
      create(:meal, nutrition_plan: old, day: 3, recipe: stale)
      create(:meal, nutrition_plan: old, day: 3, recipe: own, origin: "coach")
      create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: monday + 2, week: 2), day: 1, recipe: current)

      content = document(include: "nutrition")
      nutrition = day(content, monday + 2).nutrition

      expect(nutrition.meals.map(&:recipe)).to contain_exactly("Plato 200", "Plato 300")
      expect(nutrition.totals.kcal).to eq(500.0)
      expect(content.weeks.sole.shopping.items.map(&:name)).to eq([ "Comida 200", "Comida 300" ])
    end

    it "breaks a tie on the start date by the latest created" do
      create(:meal, nutrition_plan: nutrition_plan(created_at: 1.day.ago), recipe: create(:recipe, name: "Vieja"))
      create(:meal, nutrition_plan: nutrition_plan(week: 2, target_kcal: 1900), recipe: create(:recipe, name: "Nueva"))

      nutrition = day(document, monday).nutrition

      expect(nutrition.meals.map(&:recipe)).to eq([ "Nueva" ])
      expect(nutrition.target.kcal).to eq(1900)
    end
  end

  describe "nutrition" do
    let(:oats) { create(:food, name: "Avena") }
    let(:milk) { create(:food, name: "Leche") }

    it "scales the ingredients from the recipe's base servings to the meal's" do
      recipe = recipe_with({ oats => 200, milk => 600 }, name: "Gachas", base_servings: 4, kcal: 300, protein: 10, carbs: 40, fat: 5)
      create(:meal, nutrition_plan: nutrition_plan, recipe: recipe, servings: 2, type: "breakfast", notes: "Sin azúcar")

      meal = day(document, monday).nutrition.meals.sole

      expect(meal).to have_attributes(recipe: "Gachas", servings: 2.0, time: "08:00", notes: "Sin azúcar", excluded: nil)
      expect(meal.ingredients.map { |item| [ item.name, item.grams ] }).to eq([ [ "Leche", 300.0 ], [ "Avena", 100.0 ] ])
      expect(meal.macros).to have_attributes(kcal: 600.0, protein: 20.0, complete: true)
    end

    it "agrees with Nutrition::RecipeMacros: a serving is the recipe's grams over its base servings" do
      food = create(:food, kcal_100g: 100)
      recipe = recipe_with({ food => 400 }, base_servings: 4)
      create(:meal, nutrition_plan: nutrition_plan, recipe: recipe, servings: nil)

      grams = day(document, monday).nutrition.meals.sole.ingredients.sole.grams

      expect(grams).to eq(100.0)
      expect(Nutrition::RecipeMacros.new(base_servings: 4, ingredients: [ { kcal_100g: 100, quantity_g: 400 } ]).call.kcal).to eq(grams)
    end

    it "orders the day by time, the client's schedule or the meal's own" do
      profile.update!(meal_times: { "lunch" => "13:15" })
      plan = nutrition_plan
      create(:meal, nutrition_plan: plan, type: "dinner", time: "12:00")
      create(:meal, nutrition_plan: plan, type: "lunch")

      expect(day(document, monday).nutrition.meals.map(&:time)).to eq(%w[12:00 13:15])
    end

    it "totals the day against the covering plan's targets and flags a recipe without kcal" do
      plan = nutrition_plan
      create(:meal, nutrition_plan: plan, servings: 1.5)
      create(:meal, nutrition_plan: plan, type: "dinner", recipe: create(:recipe, kcal: nil))

      nutrition = day(document, monday).nutrition

      expect(nutrition.totals).to have_attributes(kcal: 600.0, complete: false)
      expect(nutrition.target).to have_attributes(kcal: 2340, protein: 168.0, carbs: 250.0, fat: 65.0)
      expect(day(document, monday + 1).nutrition).to have_attributes(meals: [], totals: nil)
    end

    it "prints only the allergen of a recipe the client can't eat, out of totals and shopping list" do
      profile.update!(allergies: %w[frutos_secos gluten])
      nuts = create(:food, name: "Nueces", allergens: %w[frutos_secos lactosa])
      plan = nutrition_plan
      create(:meal, nutrition_plan: plan, recipe: recipe_with({ nuts => 30 }, name: "Ensalada con nueces"), notes: "Más nueces")
      create(:meal, nutrition_plan: plan, type: "dinner", recipe: recipe_with({ milk => 200 }, kcal: 100))

      content = document
      nutrition = day(content, monday).nutrition

      expect(nutrition.meals.first).to have_attributes(type: "lunch", time: "14:00", excluded: [ "Frutos secos" ], recipe: nil,
                                                       ingredients: [], macros: nil, notes: nil, servings: nil)
      expect(nutrition.totals.kcal).to eq(100.0)
      expect(content.weeks.sole.shopping.items.map(&:name)).to eq([ "Leche" ])
    end

    it "adds up the shopping list per week of the range, by name" do
      gachas = recipe_with({ oats => 50, milk => 200 }, name: "Gachas")
      salt = create(:food, name: "Ácido cítrico")
      create(:recipe_food, recipe: gachas, food: salt, quantity_g: nil)
      first = nutrition_plan
      create(:meal, nutrition_plan: first, recipe: gachas, day: 1)
      create(:meal, nutrition_plan: first, recipe: gachas, day: 7, servings: 2)
      create(:meal, nutrition_plan: first, recipe: create(:recipe, name: "Sin detalle"), day: 3)
      create(:meal, nutrition_plan: create(:nutrition_plan, user: client, starts_on: monday + 7, week: 2), recipe: gachas, day: 1)

      weeks = document(to: monday + 20).weeks

      expect(weeks.map { |week| [ week.number, week.from, week.to ] })
        .to eq([ [ 1, monday, monday + 6 ], [ 2, monday + 7, monday + 13 ], [ 3, monday + 14, monday + 20 ] ])
      expect(weeks[0].shopping.items.map { |item| [ item.name, item.grams ] })
        .to eq([ [ "Ácido cítrico", nil ], [ "Avena", 150.0 ], [ "Leche", 600.0 ] ])
      expect(weeks[0].shopping.unlisted).to eq([ "Sin detalle" ])
      expect(weeks[1].shopping.items.map(&:grams)).to eq([ nil, 50.0, 200.0 ])
      expect(weeks[2].shopping).to be_nil
    end
  end

  describe "an empty range" do
    it "raises nothing_planned, also when there is only rest or only the other part" do
      create(:session, training_plan: training_plan, type: "rest")
      expect { document }.to raise_error(PlanPdf::Error, I18n.t("plan_pdf.errors.nothing_planned"))

      create(:meal, nutrition_plan: nutrition_plan)
      expect { document(include: "training") }.to raise_error(PlanPdf::Error)
      expect { document }.not_to raise_error
    end
  end

  it "runs the same number of queries for one week as for four" do
    profile.update!(sport: "trail", allergies: [ "gluten" ])
    create(:goal, profile: profile, target_date: Date.new(2027, 3, 1))
    4.times do |week|
      training = create(:training_plan, user: client, starts_on: monday + (week * 7), week: week + 1)
      nutrition = create(:nutrition_plan, user: client, starts_on: monday + (week * 7), week: week + 1)
      (1..3).each do |day|
        create(:session, training_plan: training, day: day, type: "run")
        create_list(:session_exercise, 2, session: create(:session, training_plan: training, day: day, sport: "padel", origin: "coach"))
        create(:meal, nutrition_plan: nutrition, day: day, recipe: recipe_with({ create(:food) => 50, create(:food) => 60 }))
      end
    end

    one = count_queries { document }
    four = count_queries { document(to: monday + 27) }

    expect(four).to eq(one)
    expect(one).to be <= 20
  end

  def count_queries(&)
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?([ "SCHEMA", "TRANSACTION" ]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &)
    count
  end
end
