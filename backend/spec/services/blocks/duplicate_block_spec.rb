# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: duplicating a block (shallow copy); NUTRI-114: a global
# template is copied whole into the organization.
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

    copy = described_class.call(source, organization: organization, user: user)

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
    expect { copy = described_class.call(week, organization: organization, user: user) }.to change(Block, :count).by(1)

    expect(copy.slots.map { |slot| [ slot.child_block_id, slot.day_offset, slot.position ] })
      .to eq([ [ sessions[0].id, 0, 0 ], [ sessions[1].id, 3, 0 ] ])
  end

  it "drops the plan origin of a block saved from a session" do
    source = create(:block, organization: organization, source: "plan", source_session_id: SecureRandom.uuid)

    expect(described_class.call(source, organization: organization, user: user)).to have_attributes(source: "manual", source_session_id: nil)
  end

  # NUTRI-047
  it "copies a nutrition day's recipes" do
    source = create(:block, :nutrition_day, organization: organization)
    create(:block_recipe, block: source, position: 0, servings: 1.5, meal_type: "breakfast", time: "08:00", notes: "Fría")
    create(:block_recipe, block: source, position: 1, meal_type: "dinner")

    copy = described_class.call(source, organization: organization, user: user)

    expect(copy.block_recipes.map { |row| [ row.recipe_id, row.position, row.servings, row.meal_type, row.time, row.notes ] })
      .to eq(source.block_recipes.map { |row| [ row.recipe_id, row.position, row.servings, row.meal_type, row.time, row.notes ] })
    expect(copy.block_recipes.map(&:id)).not_to include(*source.block_recipes.map(&:id))
  end

  # NUTRI-114
  describe "with a global template" do
    let(:strength) { global_session(name: "Fuerza", tags: %w[base]) }
    let(:mobility) { global_session(name: "Movilidad") }
    let(:week) { global_composite("training_week", { 0 => strength, 2 => mobility, 4 => strength }, name: "Semana") }
    let(:deload) { global_composite("training_week", { 1 => strength }, name: "Descarga") }
    let(:program) { global_composite("training_program", { 0 => week, 7 => week, 14 => deload }, name: "Programa") }

    def schedule(block)
      Blocks::Schedule.new(Blocks::TreeQuery.call(block)).entries.map do |entry|
        [ entry[:day_offset], entry[:position], Block.find(entry[:session_block_id]).name ]
      end
    end

    it "copies every distinct child once, all of them drafts of the organization by the user" do
      program
      copy = nil

      # program + 2 weeks + 2 sessions, although the program lays 7 sessions.
      expect { copy = described_class.call(program, organization: organization, user: user) }
        .to change { Block.where(organization: organization).count }.by(5).and change(Block.global, :count).by(0)

      copies = Block.where(organization: organization)
      expect(copies).to all(have_attributes(status: "draft", source: "manual", version: 1, created_by_id: user.id,
                                            catalog_key: nil))
      expect(copies.map(&:copied_from_id)).to contain_exactly(program.id, week.id, deload.id, strength.id, mobility.id)
      expect(copy).to have_attributes(name: "Programa", copied_from_id: program.id)
      expect(schedule(copy)).to eq(schedule(program))
    end

    it "keeps the copy inside the organization: no slot points to a global block" do
      copy = described_class.call(program, organization: organization, user: user)
      own = Block.where(organization: organization)

      expect(copy.slots.map(&:child_block)).to all(have_attributes(organization_id: organization.id))
      expect(BlockSlot.where(parent_block: own).map(&:child_block_id)).to all(be_in(own.ids))
      expect(BlockSlot.where(parent_block: own).count).to eq(7)
    end

    it "copies the exercises of the sessions and leaves the template untouched" do
      before = [ strength.reload.attributes, strength.block_exercises.map(&:attributes) ]
      copy = described_class.call(strength, organization: organization, user: user)

      expect(copy.tags).to eq(%w[base])
      expect(copy.block_exercises.map { |row| [ row.exercise_id, row.sets ] })
        .to eq(strength.block_exercises.map { |row| [ row.exercise_id, row.sets ] })
      expect([ strength.reload.attributes, strength.block_exercises.reload.map(&:attributes) ]).to eq(before)
    end

    it "copies a nutrition week with its days and recipes" do
      day = create(:block, :nutrition_day, :global)
      create(:block_recipe, block: day, servings: 1.5)
      source = global_composite("nutrition_week", { 0 => day, 1 => day })

      copy = described_class.call(source, organization: organization, user: user)

      days = copy.slots.map(&:child_block)
      expect(days.map(&:id).uniq.size).to eq(1)
      expect(days.first.block_recipes.map(&:servings)).to eq([ 1.5 ])
      expect(days.first).to have_attributes(organization_id: organization.id, copied_from_id: day.id)
    end

    it "can be duplicated twice, and the copy duplicates shallow like any own block" do
      first = described_class.call(week, organization: organization, user: user)
      second = described_class.call(week, organization: organization, user: user)
      expect(second.slots.map(&:child_block_id) & first.slots.map(&:child_block_id)).to be_empty

      expect { described_class.call(first, organization: organization, user: user) }.to change(Block, :count).by(1)
    end

    it "saves nothing when a child can't be copied" do
      program
      strength.update_columns(name: "")

      expect { described_class.call(program, organization: organization, user: user) }
        .to raise_error(ActiveRecord::RecordInvalid)
      expect(Block.where(organization: organization)).to be_empty
    end

    it "refuses a draft template and another organization's block" do
      foreign = create(:block, :published)

      [ create(:block, :global, status: "draft"), foreign ].each do |block|
        expect { described_class.call(block, organization: organization, user: user) }
          .to raise_error(ActiveRecord::RecordNotFound)
      end
    end

    it "never creates a global block when there is no organization" do
      expect { described_class.call(strength, organization: nil, user: user) }.to raise_error(ActiveRecord::RecordInvalid)
        .and change(Block, :count).by(1) # only the template itself (lazy let)
    end
  end
end
