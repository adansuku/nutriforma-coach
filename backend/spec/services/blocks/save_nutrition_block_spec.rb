# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: creating and updating nutrition blocks (recipes, order, reach,
# kinds and week composition) through Blocks::SaveBlock / ReplaceRecipes.
RSpec.describe Blocks::SaveBlock do
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization, role: "coach").user }
  let(:oats) { create(:recipe, name: "Avena") }
  let(:own_draft) { create(:recipe, organization: organization, status: "draft", name: "Propia") }

  def create_block(kind: "nutrition_day", recipes: nil, slots: nil, exercises: nil, **attributes)
    described_class.create(organization: organization, user: user, attributes: { kind: kind, name: "Día" }.merge(attributes),
                           recipes: recipes, slots: slots, exercises: exercises)
  end

  def invalid_on(attribute, error)
    raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[attribute]).to include(error: error) }
  end

  it "creates each nutrition kind" do
    %w[meal nutrition_day nutrition_week].each do |kind|
      expect(create_block(kind: kind)).to be_persisted.and have_attributes(kind: kind, status: "draft")
    end
  end

  it "stores the recipes in array order, renumbering positions; servings default to 1" do
    block = create_block(recipes: [
      { recipe_id: own_draft.id, servings: 2, meal_type: "dinner", time: "21:00", notes: "Sin sal", position: 9 },
      { "recipe_id" => oats.id.upcase, "meal_type" => "breakfast" }
    ])

    expect(block.block_recipes.map { |row| [ row.position, row.recipe_id, row.servings, row.meal_type, row.time, row.notes ] })
      .to eq([ [ 0, own_draft.id, 2.0, "dinner", "21:00", "Sin sal" ], [ 1, oats.id, 1.0, "breakfast", nil, nil ] ])
  end

  it "replaces the recipes when sent, keeps them when not" do
    block = create_block(recipes: [ { recipe_id: oats.id, meal_type: "breakfast" } ])

    described_class.update(block, attributes: { name: "Otro" })
    expect(block.reload.block_recipes.size).to eq(1)

    described_class.update(block, attributes: {}, recipes: [])
    expect(block.reload.block_recipes).to be_empty
  end

  it "refuses a recipe out of the organization's library (a global draft or another organization's)" do
    [ create(:recipe, :draft), create(:recipe, organization: create(:organization)) ].each do |recipe|
      expect { create_block(recipes: [ { recipe_id: recipe.id, meal_type: "lunch" } ]) }
        .to invalid_on(:recipes, :outside_library)
    end
    expect(Block.count).to eq(0)
  end

  it "refuses a malformed recipe list" do
    [ nil, "x", [ "x" ], [ { servings: 1 } ] ].each do |value|
      expect { create_block(recipes: value.nil? ? [ nil ] : value) }.to invalid_on(:recipes, :invalid_list)
    end
  end

  it "requires a meal type in a day but not in a meal" do
    expect { create_block(recipes: [ { recipe_id: oats.id } ]) }.to raise_error(ActiveRecord::RecordInvalid) { |e|
      expect(e.record.errors.details[:meal_type]).to include(error: :required_in_day)
    }
    expect(create_block(kind: "meal", recipes: [ { recipe_id: oats.id } ]).block_recipes.size).to eq(1)
    expect(Block.where(kind: "nutrition_day")).to be_empty
  end

  it "refuses exercises on a nutrition block and recipes on a training block" do
    expect { create_block(exercises: []) }.to invalid_on(:exercises, :training_only)
    expect { create_block(kind: "training_session", recipes: []) }.to invalid_on(:recipes, :nutrition_only)
    expect(Block.count).to eq(0)
  end

  it "refuses recipes on a nutrition week and session_type on a nutrition block" do
    expect { create_block(kind: "nutrition_week", recipes: [ { recipe_id: oats.id, meal_type: "lunch" } ]) }
      .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:block]).to include(error: :not_nutrition) }
    expect { create_block(sport: "trail", session_type: "long_run") }.to invalid_on(:session_type, :training_only)
  end

  describe "nutrition week" do
    let(:monday) { create(:block, :nutrition_day, organization: organization) }
    let(:tuesday) { create(:block, :nutrition_day, organization: organization) }

    it "holds nutrition days, one per day_offset" do
      week = create_block(kind: "nutrition_week", slots: [ { child_block_id: monday.id, day_offset: 0 },
                                                           { child_block_id: tuesday.id, day_offset: 1 },
                                                           { child_block_id: monday.id, day_offset: 3 } ])

      expect(week.slots.map { |slot| [ slot.day_offset, slot.child_block_id, slot.position ] })
        .to eq([ [ 0, monday.id, 0 ], [ 1, tuesday.id, 0 ], [ 3, monday.id, 0 ] ])
    end

    it "refuses two days on the same day_offset and a meal as a child" do
      expect {
        create_block(kind: "nutrition_week", slots: [ { child_block_id: monday.id, day_offset: 3 },
                                                      { child_block_id: tuesday.id, day_offset: 3 } ])
      }.to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:day_offset]).to include(error: :day_taken) }

      meal = create(:block, :meal, organization: organization)
      expect { create_block(kind: "nutrition_week", slots: [ { child_block_id: meal.id, day_offset: 0 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e|
          expect(e.record.errors.details[:child_block]).to include(a_hash_including(error: :wrong_kind))
        }
      expect(Block.where(kind: "nutrition_week")).to be_empty
    end

    it "keeps a day used by a week from being deleted" do
      create_block(kind: "nutrition_week", slots: [ { child_block_id: monday.id, day_offset: 0 } ])

      expect(Library::DestroyItem.call(monday)).to be(false)
    end
  end
end
