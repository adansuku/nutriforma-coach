# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: batched nutrition summaries of blocks.
RSpec.describe Blocks::NutritionQuery do
  let(:organization) { create(:organization) }
  let(:nuts) { create(:food, allergens: %w[frutos_secos]) }
  let(:vegan) { create(:recipe, kcal: 500, protein: 20, carbs: 70, fat: 15, fiber_g: 10, tags: %w[vegan]) }
  let(:vegetarian) { create(:recipe, kcal: 700, protein: 30, carbs: 80, fat: 25, fiber_g: 6, tags: %w[vegetarian]) }

  def day_with(*rows)
    create(:block, :nutrition_day, organization: organization).tap do |day|
      rows.each_with_index do |(recipe, servings), index|
        create(:block_recipe, block: day, recipe: recipe, servings: servings, position: index)
      end
    end
  end

  def week_with(days)
    create(:block, :nutrition_week, organization: organization).tap do |week|
      days.each { |offset, day| create(:block_slot, parent_block: week, child_block: day, day_offset: offset) }
    end
  end

  it "summarizes a leaf: totals, complete, diet tags and allergens" do
    create(:recipe_food, recipe: vegetarian, food: nuts)
    day = day_with([ vegan, 2 ], [ vegetarian, 1 ])

    expect(described_class.call([ day ])[day.id]).to eq(
      totals: { kcal: 1700, protein: 70.0, carbs: 220.0, fat: 55.0, fiber_g: 26.0 },
      daily_average: nil, days_count: nil, complete: true, diet_tags: %w[vegetarian], allergens: %w[frutos_secos]
    )
  end

  it "summarizes a week from its days, averaging over the days it has" do
    light = day_with([ vegan, 2 ])
    heavy = day_with([ vegetarian, 2 ], [ create(:recipe, kcal: nil, tags: %w[vegan]), 1 ])
    week = week_with([ [ 0, light ], [ 2, heavy ], [ 4, light ] ])

    summary = described_class.call([ week ])[week.id]

    expect(summary).to include(days_count: 3, complete: false, diet_tags: %w[vegetarian], allergens: [])
    expect(summary[:totals][:kcal]).to eq(1000 + 1400 + 1000)
    expect(summary[:daily_average][:kcal]).to eq(1133)
  end

  it "gives an empty week and an empty day zero totals and no diet tags" do
    week = week_with([])
    day = day_with

    summaries = described_class.call([ week, day ])

    expect(summaries[week.id]).to include(days_count: 0, daily_average: nil, diet_tags: [], complete: true)
    expect(summaries[day.id]).to include(totals: a_hash_including(kcal: 0), diet_tags: [], allergens: [])
  end

  it "leaves training blocks out" do
    expect(described_class.call([ create(:block, organization: organization) ])).to eq({})
  end

  it "exposes a leaf's ordered rows with their recipes already loaded" do
    day = day_with([ vegetarian, 1 ], [ vegan, 1 ])
    query = described_class.new([ day ])
    query.summaries

    count = 0
    callback = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
      expect(query.rows(day.id).map(&:recipe)).to eq([ vegetarian, vegan ])
      expect(query.totals(day.id).meals.size).to eq(1)
    end
    expect(count).to eq(0)
  end

  it "loads any number of blocks in the same number of queries" do
    queries = lambda do |blocks|
      count = 0
      callback = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { described_class.call(blocks) }
      count
    end
    one = [ week_with([ [ 0, day_with([ vegan, 1 ]) ] ]), day_with([ vegetarian, 1 ]) ]
    many = one + Array.new(3) { [ week_with([ [ 0, day_with([ vegan, 1 ]) ], [ 1, day_with([ vegan, 1 ]) ] ]), day_with([ vegan, 1 ]) ] }.flatten

    expect(queries.call(many)).to eq(queries.call(one))
  end
end
