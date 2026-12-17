# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: duplicating a block (shallow copy).
RSpec.describe Blocks::DuplicateBlock do
  let(:organization) { create(:organization) }
  let(:author) { create(:user, :coach) }
  let(:user) { create(:user, :coach) }

  it "copies a session as a draft of the same organization, with its exercises" do
    source = create(:block, :published, organization: organization, created_by: author, sport: "trail",
                                        session_type: "long_run", tags: %w[base], description: "Tirada", source: "ai",
                                        version: 4)
    create(:block_exercise, block: source, position: 0, metrics: { "rpe" => 7 }, notes: "Suave")
    create(:block_exercise, block: source, position: 1)

    copy = described_class.call(source, user: user)

    expect(copy).to be_persisted
    expect(copy).to have_attributes(organization_id: organization.id, name: source.name, kind: "training_session",
                                    sport: "trail", session_type: "long_run", tags: %w[base], description: "Tirada",
                                    status: "draft", source: "manual", version: 1, created_by: user,
                                    copied_from_id: source.id)
    expect(copy.block_exercises.map { |row| [ row.exercise_id, row.position, row.metrics, row.notes ] })
      .to eq(source.block_exercises.map { |row| [ row.exercise_id, row.position, row.metrics, row.notes ] })
    expect(copy.block_exercises.map(&:id)).not_to include(*source.block_exercises.map(&:id))
  end

  it "copies a week's slots pointing to the same children (shallow)" do
    week = create(:block, :week, organization: organization)
    sessions = create_list(:block, 2, organization: organization)
    create(:block_slot, parent_block: week, child_block: sessions[0], day_offset: 0, position: 0)
    create(:block_slot, parent_block: week, child_block: sessions[1], day_offset: 3, position: 0)

    copy = nil
    expect { copy = described_class.call(week, user: user) }.to change(Block, :count).by(1)

    expect(copy.slots.map { |slot| [ slot.child_block_id, slot.day_offset, slot.position ] })
      .to eq([ [ sessions[0].id, 0, 0 ], [ sessions[1].id, 3, 0 ] ])
  end

  it "drops the plan origin of a block saved from a session" do
    source = create(:block, organization: organization, source: "plan", source_session_id: SecureRandom.uuid)

    expect(described_class.call(source, user: user)).to have_attributes(source: "manual", source_session_id: nil)
  end

  # NUTRI-047
  it "copies a nutrition day's recipes" do
    source = create(:block, :nutrition_day, organization: organization)
    create(:block_recipe, block: source, position: 0, servings: 1.5, meal_type: "breakfast", time: "08:00", notes: "Fría")
    create(:block_recipe, block: source, position: 1, meal_type: "dinner")

    copy = described_class.call(source, user: user)

    expect(copy.block_recipes.map { |row| [ row.recipe_id, row.position, row.servings, row.meal_type, row.time, row.notes ] })
      .to eq(source.block_recipes.map { |row| [ row.recipe_id, row.position, row.servings, row.meal_type, row.time, row.notes ] })
    expect(copy.block_recipes.map(&:id)).not_to include(*source.block_recipes.map(&:id))
  end
end
