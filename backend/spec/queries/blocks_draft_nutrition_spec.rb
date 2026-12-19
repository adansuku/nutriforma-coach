# frozen_string_literal: true

require "rails_helper"

# NUTRI-052: nutrition of an editor's unsaved meal, day or week rows, equal
# to what Blocks::NutritionQuery gives the same block once saved.
RSpec.describe Blocks::DraftNutrition do
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization, role: "coach").user }
  let(:nuts) { create(:food, allergens: %w[frutos_secos]) }
  let(:oats) { create(:recipe, kcal: 451, protein: 18.33, carbs: 70.17, fat: 10.05, fiber_g: 9, tags: %w[vegan]) }
  let(:rice) { create(:recipe, kcal: 487, protein: 30.41, carbs: 60.66, fat: 12.12, fiber_g: 4, tags: %w[vegetarian]) }
  let(:own) do
    create(:recipe, organization: organization, kcal: 233, protein: 15.07, carbs: 20.3, fat: 8.88, fiber_g: 2, tags: [])
      .tap { |recipe| create(:recipe_food, recipe: recipe, food: nuts) }
  end
  let(:no_kcal) { create(:recipe, kcal: nil, protein: 5, tags: %w[vegan]) }

  # The rows an editor posts: strings, as a form sends them.
  def day_rows
    [ { "recipe_id" => oats.id, "servings" => "1", "meal_type" => "breakfast", "time" => "08:00" },
      { "recipe_id" => rice.id, "servings" => "2.25", "meal_type" => "lunch", "time" => "14:00" },
      { "recipe_id" => own.id, "servings" => "0.75", "meal_type" => "breakfast", "notes" => "Con fruta" },
      { "recipe_id" => rice.id, "servings" => "1.33", "meal_type" => "dinner" } ]
  end

  def save(kind, **items)
    Blocks::SaveBlock.create(organization: organization, user: user, attributes: { kind: kind, name: kind }, **items)
  end

  def draft(kind, **options)
    described_class.new(organization: organization, kind: kind, **options)
  end

  def saved_summary(block)
    Blocks::NutritionQuery.call([ block ])[block.id]
  end

  def count_queries(&)
    count = 0
    callback = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &)
    count
  end

  describe "acceptance: the draft totals match the saved block's" do
    it "for a typical day built from library recipes" do
      day = save("nutrition_day", recipes: day_rows)
      unsaved = draft("nutrition_day", recipes: day_rows)

      expect(unsaved.summary).to eq(saved_summary(day))
      expect(unsaved.totals).to eq(saved_summary(day)[:totals])
      expect(unsaved.allergens).to eq(%w[frutos_secos])
      expect(unsaved.diet_tags).to eq([])
      expect(unsaved.complete?).to be(true)
      expect(unsaved.row_totals.values).to eq(Blocks::NutritionQuery.new([ day ]).totals(day.id).row_totals.values)
      expect(unsaved.meals.map { |meal| meal.except(:recipe_row_ids) })
        .to eq(Blocks::NutritionQuery.new([ day ]).totals(day.id).meals.map { |meal| meal.except(:recipe_row_ids) })
    end

    it "for a saved meal and day read back through for_block, rows keyed by their ids" do
      meal = save("meal", recipes: [ { recipe_id: oats.id, servings: 1.5 }, { recipe_id: no_kcal.id } ])
      day = save("nutrition_day", recipes: day_rows)

      [ meal, day ].each do |block|
        query = Blocks::NutritionQuery.new([ block ])
        from_block = described_class.for_block(block.reload)

        expect(from_block.summary).to eq(query.summaries[block.id])
        expect(from_block.row_totals).to eq(query.totals(block.id).row_totals)
        expect(from_block.meals).to eq(query.totals(block.id).meals)
        expect(from_block.rows.map { |row| row[:key] }).to eq(block.block_recipes.map(&:id))
      end
      expect(described_class.for_block(meal).complete?).to be(false)
    end

    it "for a week, with its days per weekday and the daily average" do
      light = save("nutrition_day", recipes: [ { recipe_id: oats.id, meal_type: "lunch" } ])
      heavy = save("nutrition_day", recipes: day_rows)
      slots = [ { child_block_id: light.id, day_offset: 0 }, { child_block_id: heavy.id, day_offset: 2 },
                { child_block_id: light.id, day_offset: 4 } ]
      week = save("nutrition_week", slots: slots)

      unsaved = draft("nutrition_week", slots: slots.map { |slot| slot.transform_keys(&:to_s).transform_values(&:to_s) })

      expect(unsaved.summary).to eq(saved_summary(week))
      expect(described_class.for_block(week.reload).summary).to eq(saved_summary(week))
      expect(unsaved.daily_average).to eq(saved_summary(week)[:daily_average])
      expect(unsaved.days.map { |day| [ day[:day_offset], day[:block], day[:totals], day[:complete] ] }).to eq(
        [ [ 0, light, saved_summary(light)[:totals], true ], [ 2, heavy, saved_summary(heavy)[:totals], true ],
          [ 4, light, saved_summary(light)[:totals], true ] ]
      )
      expect(unsaved.row_totals).to eq({})
      expect(unsaved.meals).to eq([])
    end
  end

  describe "rows" do
    it "keys rows by the client key or their index, and ignores what can't be counted" do
      foreign = create(:recipe, organization: create(:organization))
      rows = [
        { recipe_id: oats.id, servings: 2, key: "row-a", meal_type: "brunch", time: "8h" },
        { recipe_id: foreign.id },
        { recipe_id: create(:recipe, :draft).id },
        { recipe_id: "not-a-uuid" },
        { recipe_id: rice.id, servings: "0" },
        { recipe_id: rice.id, servings: "-1" },
        { recipe_id: rice.id, servings: "mucho" },
        "x",
        { "recipe_id" => rice.id.upcase, "servings" => "" }
      ]

      unsaved = draft("meal", recipes: rows)

      expect(unsaved.rows.map { |row| row.slice(:key, :servings, :meal_type, :time) }).to eq(
        [ { key: "row-a", servings: 2.0, meal_type: nil, time: nil }, { key: 8, servings: 1.0, meal_type: nil, time: nil } ]
      )
      expect(unsaved.rows.map { |row| row[:recipe] }).to eq([ oats, rice ])
      expect(unsaved.row_totals.keys).to eq([ "row-a", 8 ])
      expect(unsaved.totals[:kcal]).to eq(451 * 2 + 487)
    end

    it "gives no rows zero totals without querying" do
      unsaved = draft("nutrition_day", recipes: [])

      expect(count_queries { unsaved.summary }).to eq(0)
      expect(unsaved.totals).to include(kcal: 0, protein: 0.0)
      expect(unsaved).to be_complete
    end

    it "uses one query whatever the number of rows" do
      rows = day_rows
      few = count_queries { draft("nutrition_day", recipes: rows.first(1)).summary }
      many = count_queries { draft("nutrition_day", recipes: rows * 5).summary }

      expect(many).to eq(few)
      expect(few).to eq(1)
    end

    it "refuses a training kind" do
      expect { draft("training_session") }.to raise_error(ArgumentError)
    end
  end

  describe "week slots" do
    let(:monday) { save("nutrition_day", recipes: [ { recipe_id: oats.id, meal_type: "lunch" } ]) }
    let(:tuesday) { save("nutrition_day", recipes: [ { recipe_id: rice.id, meal_type: "lunch" } ]) }

    it "ignores days of another organization, other kinds and offsets outside the week; the last slot of a day wins" do
      slots = [
        { child_block_id: monday.id, day_offset: 0 },
        { child_block_id: tuesday.id, day_offset: 0 },
        { child_block_id: create(:block, :nutrition_day).id, day_offset: 1 },
        { child_block_id: save("meal", recipes: [ { recipe_id: oats.id } ]).id, day_offset: 2 },
        { child_block_id: monday.id, day_offset: 7 },
        { child_block_id: monday.id, day_offset: "x" },
        { child_block_id: "nope", day_offset: 3 },
        { child_block_id: monday.id, day_offset: "5" }
      ]

      days = draft("nutrition_week", slots: slots).days

      expect(days.map { |day| [ day[:day_offset], day[:block] ] }).to eq([ [ 0, tuesday ], [ 5, monday ] ])
    end

    it "uses three queries whatever the number of days" do
      slots = (0..6).map { |offset| { child_block_id: (offset.even? ? monday : tuesday).id, day_offset: offset } }
      few = count_queries { draft("nutrition_week", slots: slots.first(1)).summary }
      many = count_queries { draft("nutrition_week", slots: slots).summary }

      expect(many).to eq(few)
      expect(few).to eq(3)
    end
  end

  describe "deviation" do
    let(:rows) { [ { recipe_id: oats.id, servings: 2 }, { recipe_id: rice.id } ] }

    it "compares a meal or day's totals with its target, only for the keys it sets" do
      totals = draft("meal", recipes: rows).totals
      deviation = draft("meal", recipes: rows, target: { "kcal" => "1400", "protein" => 62, "fat" => "" }).deviation

      expect(deviation.keys).to eq(%i[kcal protein])
      expect(deviation[:kcal]).to eq(actual: totals[:kcal], target: 1400, diff: totals[:kcal] - 1400,
                                     percent: ((totals[:kcal] - 1400) * 100.0 / 1400).round(1), level: :ok)
      expect(deviation[:protein]).to include(actual: totals[:protein], target: 62.0, level: :warn)
    end

    it "compares a week's daily average" do
      day = save("nutrition_day", recipes: [ { recipe_id: oats.id, meal_type: "lunch" } ])
      week = draft("nutrition_week", slots: [ { child_block_id: day.id, day_offset: 0 }, { child_block_id: day.id, day_offset: 1 } ],
                                     target: { kcal: 600 })

      expect(week.deviation[:kcal]).to include(actual: 451, target: 600, diff: -149, level: :off)
    end

    it "is empty without a target or with an invalid one, and takes the saved block's" do
      expect(draft("meal", recipes: rows).deviation).to eq({})
      expect(draft("meal", recipes: rows, target: { kcal: 5 }).deviation).to eq({})
      expect(draft("meal", recipes: rows, target: "x").target).to be_nil

      block = save("meal", recipes: rows)
      block.update!(target: { kcal: 1389 })
      expect(described_class.for_block(block).deviation[:kcal]).to include(diff: 0, percent: 0.0, level: :ok)
    end
  end

  # NUTRI-114: a global template has no organization.
  it "gives a global template's day and week the same numbers as NutritionQuery" do
    day = create(:block, :nutrition_day, :global)
    create(:block_recipe, block: day, recipe: oats, servings: 2, meal_type: "breakfast")
    create(:block_recipe, block: day, recipe: create(:recipe, :draft, kcal: 100), position: 1) # retired since
    week = global_composite("nutrition_week", { 0 => day, 3 => day })

    [ day, week ].each { |block| expect(described_class.for_block(block).summary).to eq(saved_summary(block)) }
    expect(described_class.for_block(day).totals[:kcal]).to eq(1002)
  end
end
