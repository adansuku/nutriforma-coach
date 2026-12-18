# frozen_string_literal: true

require "rails_helper"

# Pure validator of an AI block plan (NUTRI-056): no database.
RSpec.describe Ai::Validators::BlockPlan do
  # Candidate ids by name.
  def ex(name)
    "aaaaaaaa-0000-0000-0000-00000000000#{%w[squat plank row].index(name) + 1}"
  end

  def rc(name)
    "bbbbbbbb-0000-0000-0000-00000000000#{%w[oats bread rice].index(name) + 1}"
  end

  def facts(kind: "training_program", **overrides)
    foods = { "ffffffff-0000-0000-0000-000000000001" => [], "ffffffff-0000-0000-0000-000000000002" => %w[gluten] }
    Ai::Validators::BlockFacts.new(**{
      kind: kind, weeks: 4, days_per_week: 2, level: "intermediate",
      exercises: { ex("squat") => { "name" => "Sentadilla", "muscle_group" => "legs" },
                   ex("plank") => { "name" => "Plancha", "muscle_group" => "core" },
                   ex("row") => { "name" => "Remo", "muscle_group" => "back" } },
      recipes: { rc("oats") => { "name" => "Avena", "tags" => %w[gluten_free breakfast], "allergens" => [] },
                 rc("bread") => { "name" => "Tostada", "tags" => %w[breakfast], "allergens" => %w[gluten] },
                 rc("rice") => { "name" => "Arroz", "tags" => %w[gluten_free lunch], "allergens" => [] } },
      session_types: %w[run strength], excluded_groups: [], diet: [], forbidden_allergens: [],
      exercise_validator: Ai::Validators::Exercise.new(sport: "trail", allowed_metrics: %w[sets reps]),
      recipe_validator: lambda { |meal_type|
        Ai::Validators::Recipe.new(foods: foods, forbidden_allergens: [], tags: [ meal_type ].compact)
      },
      sets_max: 4, volume_increase_max: 0.10
    }.merge(overrides))
  end

  def row(item, sets: 3, **values)
    { "item" => item, "sets" => sets, "reps" => "8-10", "duration_seconds" => nil, "distance_m" => nil,
      "intensity" => nil, "rest_seconds" => 90, "rounds" => nil, "notes" => nil }.merge(values.stringify_keys)
  end

  def session(ref, rows, name: "Sesión #{ref}")
    { "ref" => ref, "name" => name, "session_type" => "strength", "exercises" => rows }
  end

  def week(ref, slots, name: "Semana #{ref}")
    { "ref" => ref, "name" => name, "slots" => slots.map { |day, child| { "day_offset" => day, "ref" => child } } }
  end

  def program_plan(**overrides)
    { "name" => "Programa trail", "description" => "Base aeróbica", "new_exercises" => [], "new_recipes" => [],
      "sessions" => [ session("s1", [ row(ex("squat")), row(ex("plank")) ]), session("s2", [ row(ex("row")) ]) ],
      "days" => [], "weeks" => [ week("w1", [ [ 0, "s1" ], [ 3, "s2" ] ]) ], "program" => %w[w1 w1 w1 w1] }
      .merge(overrides.stringify_keys)
  end

  def meal(item, meal_type = "breakfast", servings: 1.0, time: "08:00")
    { "item" => item, "servings" => servings, "meal_type" => meal_type, "time" => time }
  end

  def day_plan(meals, **overrides)
    { "name" => "Día tipo", "description" => nil, "new_exercises" => [], "new_recipes" => [], "sessions" => [],
      "days" => [ { "ref" => "d1", "name" => "Lunes", "meals" => meals } ], "weeks" => [], "program" => [] }
      .merge(overrides.stringify_keys)
  end

  def validate(data, **fact_overrides)
    described_class.new(facts(**fact_overrides)).call(data)
  end

  describe "a valid program" do
    it "keeps the tree from the program down, with ids lowercased" do
      data = program_plan
      data["sessions"][0]["exercises"][0]["item"] = ex("squat").upcase
      result = validate(data)

      expect(result).to have_attributes(name: "Programa trail", description: "Base aeróbica", root: :program,
                                        program: %w[w1 w1 w1 w1], rejected: [], warnings: [], new_items: {})
      expect(result.weeks.keys).to eq(%w[w1])
      expect(result.sessions.keys).to eq(%w[s1 s2])
      expect(result.sessions["s1"][:rows].first).to include(item: ex("squat"), new: false, name: "Sentadilla")
      expect(result.sessions["s1"][:session_type]).to eq("strength")
    end

    it "ignores unreferenced sessions and weeks, and drops an unknown session type" do
      data = program_plan(sessions: program_plan["sessions"] + [ session("s9", []) ],
                          weeks: program_plan["weeks"] + [ week("w9", [ [ 0, "s9" ] ]) ])
      data["sessions"][0]["session_type"] = "sparring"
      result = validate(data)

      expect(result.sessions.keys).to eq(%w[s1 s2])
      expect(result.weeks.keys).to eq(%w[w1])
      expect(result.sessions["s1"][:session_type]).to be_nil
    end
  end

  describe "hard row rules (dropped, listed in rejected)" do
    it "drops a row of an unknown item, naming the session and the item" do
      data = program_plan
      data["sessions"][0]["exercises"] << row("inventado")
      result = validate(data)

      expect(result.rejected).to eq([ { "index" => 0, "name" => "Sesión s1 · inventado", "reasons" => %w[unknown_item] } ])
      expect(result.sessions["s1"][:rows].size).to eq(2)
    end

    it "drops an exercise of a muscle group the injuries exclude (R11)" do
      result = validate(program_plan, excluded_groups: %w[legs])

      expect(result.rejected).to eq([ { "index" => 0, "name" => "Sesión s1 · Sentadilla", "reasons" => %w[injury] } ])
    end

    it "drops rows with a prescription out of range" do
      bad = [ { sets: 11 }, { sets: 0 }, { rest_seconds: 601 }, { duration_seconds: 14_401 }, { distance_m: 100_001 },
              { sets: "3" }, { reps: "x" * 31 }, { intensity: 7 } ]
      data = program_plan
      data["sessions"][0]["exercises"] += bad.map { |values| row(ex("plank"), **values) }
      result = validate(data)

      expect(result.rejected.size).to eq(bad.size)
      expect(result.rejected.map { |entry| entry["reasons"] }.uniq).to eq([ %w[invalid_prescription] ])
    end

    it "drops a row with a red line in its notes" do
      data = program_plan
      data["sessions"][0]["exercises"] << row(ex("row"), notes: "Ayuda a curar el SII")
      expect(validate(data).rejected.sole["reasons"]).to eq(%w[red_line])
    end

    it "drops the rows beyond 12 of a session" do
      data = program_plan
      data["sessions"][0]["exercises"] = Array.new(13) { row(ex("plank")) }
      result = validate(data)

      expect(result.sessions["s1"][:rows].size).to eq(12)
      expect(result.rejected.sole["reasons"]).to eq(%w[too_many_rows])
    end

    it "drops recipes with a forbidden allergen or off the diet" do
      data = day_plan([ meal(rc("oats")), meal(rc("bread")) ])
      result = validate(data, kind: "nutrition_day", diet: %w[gluten_free], forbidden_allergens: %w[gluten])

      expect(result.rejected.sole).to eq("index" => 0, "name" => "Lunes · Tostada", "reasons" => %w[allergen diet])
      expect(result.days["d1"][:rows].map { |kept| kept[:item] }).to eq([ rc("oats") ])
    end

    it "drops meal rows with servings, meal type or time out of range" do
      meals = [ meal(rc("oats")), meal(rc("rice"), servings: 0.2), meal(rc("rice"), servings: 11),
                meal(rc("rice"), "brunch"), meal(rc("rice"), time: "25:00") ]
      result = validate(day_plan(meals), kind: "nutrition_day")

      expect(result.rejected.map { |entry| entry["reasons"] }).to eq([ %w[invalid_prescription] ] * 4)
      expect(result.root).to eq("d1")
    end
  end

  describe "new items" do
    def new_exercise(ref, **values)
      { "ref" => ref, "name" => "Zancada", "type" => "strength", "muscle_group" => "core", "equipment" => "gym",
        "sport" => "trail", "level" => "beginner", "metrics" => %w[sets] }.merge(values.stringify_keys)
    end

    it "keeps the valid new items the rows use, by ref" do
      data = program_plan(new_exercises: [ new_exercise("New-1"), new_exercise("new-2") ])
      data["sessions"][1]["exercises"] << row("new-1")
      result = validate(data)

      expect(result.new_items.keys).to eq(%w[new-1])
      expect(result.new_items["new-1"]).to be_valid
      expect(result.sessions["s2"][:rows].last).to include(item: "new-1", new: true, name: "Zancada")
    end

    it "rejects an invalid new item (NUTRI-055 reasons or an injured muscle group) and drops the rows using it" do
      data = program_plan(new_exercises: [ new_exercise("new-1", sport: "boxing"), new_exercise("new-2", muscle_group: "legs") ])
      data["sessions"][1]["exercises"] += [ row("new-1"), row("new-2") ]
      result = validate(data, excluded_groups: %w[legs])

      expect(result.rejected).to include(
        { "index" => 0, "name" => "Zancada", "reasons" => %w[sport_mismatch] },
        { "index" => 1, "name" => "Zancada", "reasons" => %w[injury] },
        a_hash_including("name" => "Sesión s2 · Zancada", "reasons" => %w[unknown_item])
      )
      expect(result.new_items).to be_empty
    end

    it "rejects new items beyond 5 and repeated refs" do
      items = Array.new(6) { |index| new_exercise("new-#{index}") } + [ new_exercise("new-0") ]
      reasons = validate(program_plan(new_exercises: items)).rejected.map { |entry| entry["reasons"] }

      expect(reasons).to eq([ %w[too_many_new_items], %w[invalid_item too_many_new_items] ])
    end

    it "validates new recipes with the recipe validator, tagged with their meal" do
      recipe = { "ref" => "new-1", "name" => "Tortitas", "base_servings" => 1, "instructions" => "1. Mezcla.",
                 "meal_type" => "breakfast",
                 "ingredients" => [ { "food_id" => "ffffffff-0000-0000-0000-000000000001", "quantity_g" => 100 } ] }
      result = validate(day_plan([ meal("new-1") ], new_recipes: [ recipe ]), kind: "nutrition_day")

      expect(result.new_items["new-1"].attributes[:tags]).to eq(%w[breakfast])
    end
  end

  describe "structural failures (invalid_output)" do
    def expect_invalid(data, **fact_overrides)
      expect { validate(data, **fact_overrides) }.to raise_error(Ai::InvalidOutputError)
    end

    it "fails on an answer that is not an object or has no root" do
      expect_invalid([])
      expect_invalid(program_plan(sessions: []), kind: "training_session")
      expect_invalid(program_plan(weeks: []), kind: "training_week")
      expect_invalid(day_plan([], days: []), kind: "nutrition_day")
    end

    it "fails when a session or day is left without rows" do
      data = program_plan
      data["sessions"][1]["exercises"] = [ row("inventado") ]
      expect_invalid(data)
      expect_invalid(day_plan([ meal(rc("bread")) ]), kind: "nutrition_day", forbidden_allergens: %w[gluten])
    end

    it "fails on a week without slots, a day_offset outside 0-6 or an unknown ref" do
      expect_invalid(program_plan(weeks: [ week("w1", []) ]))
      expect_invalid(program_plan(weeks: [ week("w1", [ [ 7, "s1" ] ]) ]))
      expect_invalid(program_plan(weeks: [ week("w1", [ [ 0, "s7" ] ]) ]))
      expect_invalid(program_plan(program: %w[w1 w1 w1 w2]))
    end

    it "fails when the program length differs from the brief's weeks" do
      expect_invalid(program_plan(program: %w[w1 w1 w1]))
      expect_invalid(program_plan, weeks: 5)
    end

    it "fails on two days on one day of a nutrition week" do
      data = day_plan([ meal(rc("oats")) ], weeks: [ week("w1", [ [ 0, "d1" ], [ 0, "d1" ] ]) ])
      expect_invalid(data, kind: "nutrition_week")
    end

    it "fails on missing or repeated refs and on too many sessions, weeks or days" do
      expect_invalid(program_plan(sessions: [ session("s1", [ row(ex("row")) ]), session("S1", [ row(ex("row")) ]) ]))
      expect_invalid(program_plan(sessions: [ session(nil, [ row(ex("row")) ]) ]))
      expect_invalid(program_plan(sessions: Array.new(13) { |index| session("s#{index}", [ row(ex("row")) ]) }))
      expect_invalid(program_plan(weeks: Array.new(7) { |index| week("w#{index}", [ [ 0, "s1" ] ]) }))
      # Test-engineer audit (NUTRI-056): more than 7 days.
      days = Array.new(8) { |index| { "ref" => "d#{index}", "name" => "Día #{index}", "meals" => [ meal(rc("oats")) ] } }
      expect_invalid(day_plan([], days: days), kind: "nutrition_day")
    end

    # Test-engineer audit (NUTRI-056): the one-day-per-slot rule is for
    # nutrition weeks only; a training week may hold two sessions on a day.
    it "accepts two sessions on one day of a training week" do
      result = validate(program_plan(weeks: [ week("w1", [ [ 0, "s1" ], [ 0, "s2" ] ]) ], program: %w[w1] * 4))

      expect(result.weeks["w1"][:slots].map { |slot| slot[:day_offset] }).to eq([ 0, 0 ])
    end

    it "fails on a nutrition week slot pointing at an unknown day, and on an empty nutrition week" do
      expect_invalid(day_plan([ meal(rc("oats")) ], weeks: [ week("w1", [ [ 0, "d9" ] ]) ]), kind: "nutrition_week")
      expect_invalid(day_plan([ meal(rc("oats")) ], weeks: []), kind: "nutrition_week")
    end

    it "fails on an invalid or red-line name or description" do
      expect_invalid(program_plan(name: ""))
      expect_invalid(program_plan(name: "x" * 121))
      expect_invalid(program_plan(name: "Programa para curar el SII"))
      expect_invalid(program_plan(description: "Dieta low-FODMAP"))
      expect_invalid(program_plan(weeks: [ week("w1", [ [ 0, "s1" ] ], name: "Diagnosticar SIBO") ]))
    end
  end

  describe "soft rules (warnings)" do
    it "warns about sets above the level's max" do
      data = program_plan
      data["sessions"][0]["exercises"][0]["sets"] = 6
      expect(validate(data).warnings).to eq([ { "code" => "sets_above_level", "params" => {
        "session" => "Sesión s1", "exercise" => "Sentadilla", "sets" => 6, "max" => 4 } } ])
    end

    it "does not check sets without a level" do
      data = program_plan
      data["sessions"][0]["exercises"][0]["sets"] = 6
      expect(validate(data, sets_max: nil).warnings).to eq([])
    end

    it "warns when a week's training days differ from days_per_week" do
      warnings = validate(program_plan, days_per_week: 3).warnings
      expect(warnings).to eq([ { "code" => "days_per_week_mismatch",
                                 "params" => { "week" => "Semana w1", "count" => 2, "expected" => 3 } } ])
    end

    it "warns about a week whose volume rises over 10 % above the highest previous one, not after a deload" do
      heavy = session("s3", [ row(ex("squat"), sets: 4), row(ex("plank"), sets: 4), row(ex("row"), sets: 3) ])
      light = session("s4", [ row(ex("row"), sets: 2) ])
      data = program_plan(sessions: program_plan["sessions"] + [ heavy, light ],
                          weeks: [ week("w1", [ [ 0, "s1" ], [ 3, "s2" ] ]), week("w2", [ [ 0, "s3" ], [ 3, "s2" ] ]),
                                   week("w3", [ [ 0, "s4" ], [ 3, "s2" ] ]) ],
                          program: %w[w1 w3 w1 w2])
      # Volumes (sets + minutes): w1 = 9, w3 = 5, w1 = 9 (back after the deload), w2 = 14.
      expect(validate(data).warnings).to eq([ { "code" => "volume_jump", "params" => { "week" => 4 } } ])
    end

    it "counts duration minutes in the volume" do
      long = session("s3", [ row(ex("row"), sets: nil, duration_seconds: 3600) ])
      data = program_plan(sessions: program_plan["sessions"] + [ long ],
                          weeks: [ week("w1", [ [ 0, "s1" ], [ 3, "s2" ] ]), week("w2", [ [ 0, "s3" ], [ 3, "s2" ] ]) ],
                          program: %w[w1 w1 w2 w2])
      expect(validate(data).warnings.pluck("code")).to eq(%w[volume_jump])
    end
  end
end
