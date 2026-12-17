# frozen_string_literal: true

require "rails_helper"

# The library and block lists have no pagination (NUTRI-051), so their
# per-row work (policy checks, favourites, item counts) must not query the
# database once per row: the number of queries stays flat as rows grow.
RSpec.describe "Coach panel lists query count", type: :request do
  let(:organization) { create(:organization) }
  let(:coach) { create(:membership, organization: organization).user }

  # Real round-trips only (Active Record's per-request query cache and
  # schema/transaction statements don't count).
  def queries_of
    count = 0
    counter = lambda do |*, payload|
      count += 1 unless payload[:cached] || %w[SCHEMA TRANSACTION].include?(payload[:name])
    end
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  before { sign_in_coach(coach) }

  it "lists the exercise library with the same queries for 2 or 10 rows" do
    create_list(:exercise, 2)
    get "/admin/panel/library/exercises"
    few = queries_of { get "/admin/panel/library/exercises" }

    create_list(:exercise, 4)
    create_list(:exercise, 4, :private_item, organization: organization, created_by: coach)
    many = queries_of { get "/admin/panel/library/exercises" }

    expect(many).to eq(few)
  end

  it "lists the recipe library with the same queries for 2 or 10 rows" do
    create_list(:recipe, 2)
    get "/admin/panel/library/recipes"
    few = queries_of { get "/admin/panel/library/recipes" }

    create_list(:recipe, 4).each { |recipe| create(:recipe_food, recipe: recipe, food: create(:food, allergens: %w[gluten])) }
    create_list(:recipe, 4, :private_item, organization: organization, created_by: coach)
    many = queries_of { get "/admin/panel/library/recipes" }

    expect(many).to eq(few)
  end

  it "lists the sessions with the same queries for 2 or 8 blocks" do
    create_list(:block, 2, organization: organization, created_by: coach)
    get "/admin/panel/blocks"
    few = queries_of { get "/admin/panel/blocks" }

    create_list(:block, 6, organization: organization, created_by: coach)
    many = queries_of { get "/admin/panel/blocks" }

    expect(many).to eq(few)
  end

  it "lists the nutrition days with the same queries for 2 or 8 blocks (batched totals)" do
    recipes = create_list(:recipe, 2)
    days_with = lambda do |count|
      create_list(:block, count, :nutrition_day, organization: organization, created_by: coach).each do |day|
        recipes.each_with_index { |recipe, index| create(:block_recipe, block: day, recipe: recipe, position: index) }
      end
    end
    days_with.call(2)
    get "/admin/panel/blocks", params: { kind: "nutrition_day" }
    few = queries_of { get "/admin/panel/blocks", params: { kind: "nutrition_day" } }

    days_with.call(6)
    many = queries_of { get "/admin/panel/blocks", params: { kind: "nutrition_day" } }

    expect(many).to eq(few)
  end
end
