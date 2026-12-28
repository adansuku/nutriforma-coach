# frozen_string_literal: true

require "rails_helper"

# NUTRI-045: favorites (per user, idempotent) and deleting library items
# that may still be in use.
RSpec.describe "Library favorites and deletion" do
  let(:organization) { create(:organization) }
  let(:user) { create(:user) }

  describe Library::Favorites do
    let(:exercise) { create(:exercise) }

    it "adds and removes idempotently" do
      expect { 2.times { described_class.add(user, exercise) } }.to change(LibraryFavorite, :count).by(1)
      expect { 2.times { described_class.remove(user, exercise) } }.to change(LibraryFavorite, :count).by(-1)
    end

    it "keeps favorites per user" do
      described_class.add(user, exercise)

      expect(described_class.ids_for(create(:user), [ exercise ])).to be_empty
      expect(described_class.ids_for(user, [ exercise, create(:exercise) ])).to eq(Set[exercise.id])
    end

    it "returns an empty set for no items" do
      expect(described_class.ids_for(user, [])).to eq(Set.new)
    end

    it "returns an empty set without a user (staff support mode, NUTRI-075)" do
      create(:library_favorite, user: user, item: exercise)

      expect(described_class.ids_for(nil, [ exercise ])).to eq(Set.new)
    end
  end

  describe Library::DestroyItem do
    it "deletes an unused item and its favorites" do
      exercise = create(:exercise, :private_item, organization: organization)
      create(:library_favorite, user: user, item: exercise)

      expect(described_class.call(exercise)).to be(true)
      expect(Exercise.exists?(exercise.id)).to be(false)
      expect(LibraryFavorite.count).to eq(0)
    end

    it "refuses an exercise used in a training plan, leaving everything in place" do
      exercise = create(:exercise, :private_item, organization: organization)
      session_exercise = create(:session_exercise, exercise: exercise)
      create(:library_favorite, user: user, item: exercise)

      expect(described_class.call(exercise)).to be(false)
      expect(Exercise.exists?(exercise.id)).to be(true)
      expect(SessionExercise.exists?(session_exercise.id)).to be(true)
      expect(LibraryFavorite.count).to eq(1)
    end

    # NUTRI-046 regression: block_exercises.exercise_id restricts the delete.
    it "refuses an exercise used in a block, leaving the block row in place" do
      exercise = create(:exercise, :private_item, organization: organization)
      block_exercise = create(:block_exercise, block: create(:block, organization: organization), exercise: exercise)

      expect(described_class.call(exercise)).to be(false)
      expect(Exercise.exists?(exercise.id)).to be(true)
      expect(BlockExercise.exists?(block_exercise.id)).to be(true)
    end

    it "refuses an exercise used in a block even when the model check is skipped (FK restrict)" do
      exercise = create(:exercise, :private_item, organization: organization)
      create(:block_exercise, block: create(:block, organization: organization), exercise: exercise)

      expect { Exercise.where(id: exercise.id).delete_all }.to raise_error(ActiveRecord::InvalidForeignKey)
    end

    it "refuses a block used inside another block and deletes an unused one (NUTRI-046)" do
      week = create(:block, :week, organization: organization)
      session = create(:block, organization: organization)
      create(:block_slot, parent_block: week, child_block: session)

      expect(described_class.call(session)).to be(false)
      expect(Block.exists?(session.id)).to be(true)
      expect(described_class.call(week)).to be(true)
      expect(BlockSlot.count).to eq(0)
      expect(described_class.call(session.reload)).to be(true)
    end

    it "refuses a block used inside another block even when the model check is skipped (FK restrict)" do
      session = create(:block, organization: organization)
      create(:block_slot, parent_block: create(:block, :week, organization: organization), child_block: session)

      expect { Block.where(id: session.id).delete_all }.to raise_error(ActiveRecord::InvalidForeignKey)
    end

    it "refuses a recipe used in a nutrition plan, keeping its ingredients" do
      recipe = create(:recipe, :private_item, organization: organization)
      create(:recipe_food, recipe: recipe, food: create(:food))
      create(:meal, recipe: recipe)

      expect(described_class.call(recipe)).to be(false)
      expect(recipe.reload.recipe_foods.count).to eq(1)
    end

    it "refuses a food used by a recipe" do
      food = create(:food, :private_item, organization: organization)
      create(:recipe_food, recipe: create(:recipe, :private_item, organization: organization), food: food)

      expect(described_class.call(food)).to be(false)
      expect(Food.exists?(food.id)).to be(true)
    end
  end
end
