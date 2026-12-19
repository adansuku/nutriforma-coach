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

  # NUTRI-114: a program's length in weeks needs its whole tree.
  describe "with training programs" do
    # `count` programs of two weeks, each inside another one of four.
    def programs(count)
      Array.new(count) do |index|
        week = create(:block, :week, organization: organization)
        create(:block_slot, parent_block: week, child_block: create(:block, organization: organization))
        inner = create(:block, :program, organization: organization, name: "Inner #{index}")
        2.times { |number| create(:block_slot, parent_block: inner, child_block: week, day_offset: number * 7) }
        create(:block, :program, organization: organization, name: "Outer #{index}").tap do |outer|
          2.times { |number| create(:block_slot, parent_block: outer, child_block: inner, day_offset: number * 14) }
        end
      end
    end

    # How many rows show each length: a row ends with it.
    def lengths_shown
      rows = Nokogiri::HTML(response.body).css("#blocks-list li")
      rows.map { |li| li.text.scan(/(\d+) semanas/).flatten.last }.tally
    end

    it "lists the programs, with their weeks, with the same queries for 4 or 16 blocks" do
      list = -> { get "/admin/panel/blocks", params: { kind: "training_program" } }
      programs(2)
      list.call
      few = queries_of(&list)
      expect(lengths_shown).to eq("2" => 2, "4" => 2)

      programs(6)
      expect(queries_of(&list)).to eq(few)
      expect(lengths_shown).to eq("2" => 8, "4" => 8)
    end

    it "offers the programs in the picker of a program with the same queries for 2 or 8" do
      picker = -> { get "/admin/panel/blocks/picker/blocks", params: { parent_kind: "training_program" } }
      programs(1)
      picker.call
      few = queries_of(&picker)

      programs(3)
      expect(queries_of(&picker)).to eq(few)
    end
  end
end
