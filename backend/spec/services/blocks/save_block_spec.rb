# frozen_string_literal: true

require "rails_helper"

# NUTRI-046: creating and updating blocks (attributes, exercises, slots,
# order, reach, cycles, depth and versioning).
RSpec.describe Blocks::SaveBlock do
  let(:organization) { create(:organization) }
  let(:user) { create(:membership, organization: organization, role: "coach").user }
  let(:squat) { create(:exercise) }
  let(:lunge) { create(:exercise, organization: organization, status: "draft") }

  def create_block(kind: "training_session", exercises: nil, slots: nil, **attributes)
    described_class.create(organization: organization, user: user, attributes: { kind: kind, name: "Block" }.merge(attributes),
                           exercises: exercises, slots: slots)
  end

  def invalid_on(attribute, error)
    raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[attribute]).to include(error: error) }
  end

  describe ".create" do
    it "creates a draft manual block of the organization created by the user" do
      block = create_block(sport: "strength", tags: %w[pierna], description: "Día de pierna")

      expect(block).to be_persisted
      expect(block).to have_attributes(organization: organization, created_by: user, status: "draft", source: "manual",
                                       version: 1, sport: "strength", tags: %w[pierna])
    end

    it "ignores attributes out of the whitelist" do
      block = create_block(source: "ai", version: 7, organization_id: create(:organization).id)

      expect(block).to have_attributes(source: "manual", version: 1, organization_id: organization.id)
    end

    # NUTRI-114: only Catalog::TemplateLoader writes blocks without organization.
    it "never creates a global block, not even with a catalog_key" do
      expect do
        expect { described_class.create(organization: nil, user: user, attributes: { kind: "meal", name: "X", catalog_key: "x" }) }
          .to invalid_on(:organization, :required)
      end.not_to change(Block, :count)
    end

    it "accepts a published status (the policy decides who may)" do
      expect(create_block(status: "published")).to be_published
    end

    it "refuses exercises on a nutrition kind (NUTRI-047) and unknown kinds" do
      expect { create_block(kind: "meal", exercises: [ { exercise_id: squat.id } ]) }
        .to invalid_on(:exercises, :training_only)
      expect { create_block(kind: "circuit") }.to raise_error(ActiveRecord::RecordInvalid)
      expect(Block.count).to eq(0)
    end

    it "stores the exercises in array order, renumbering positions" do
      block = create_block(sport: "strength", exercises: [
        { exercise_id: lunge.id, sets: 3, reps: "10", metrics: { "rir" => 2 }, position: 9 },
        { "exercise_id" => squat.id.upcase, "sets" => 5, "reps" => "5", "notes" => "Pausa abajo" }
      ])

      expect(block.block_exercises.map { |row| [ row.exercise_id, row.position ] })
        .to eq([ [ lunge.id, 0 ], [ squat.id, 1 ] ])
      expect(block.block_exercises.first.metrics).to eq("rir" => 2)
      expect(block.block_exercises.last.notes).to eq("Pausa abajo")
    end

    it "refuses an exercise outside the organization's library" do
      foreign = create(:exercise, organization: create(:organization))
      global_draft = create(:exercise, :draft)

      [ foreign, global_draft ].each do |exercise|
        expect { create_block(exercises: [ { exercise_id: exercise.id } ]) }.to invalid_on(:exercises, :outside_library)
      end
      expect { create_block(exercises: [ { exercise_id: "not-a-uuid" } ]) }.to invalid_on(:exercises, :outside_library)
      expect(Block.count).to eq(0)
    end

    it "refuses a malformed exercise list" do
      expect { create_block(exercises: "squat") }.to invalid_on(:exercises, :invalid_list)
      expect { create_block(exercises: [ { sets: 3 } ]) }.to invalid_on(:exercises, :invalid_list)
    end

    it "refuses a metric outside the block's sport (rounds in a trail block), saving nothing" do
      expect do
        create_block(sport: "trail", exercises: [ { exercise_id: squat.id, metrics: { "rounds" => 3 } } ])
      end.to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record).to be_a(BlockExercise) }
      expect(Block.count).to eq(0)
    end

    it "refuses exercises on a week" do
      expect { create_block(kind: "training_week", exercises: [ { exercise_id: squat.id } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:block]).to include(error: :not_a_session) }
    end
  end

  describe "slots" do
    let(:strength) { create(:block, organization: organization) }
    let(:run) { create(:block, organization: organization) }
    let(:week) { create(:block, :week, organization: organization) }

    it "renumbers positions per day, keeping the array order within a day" do
      block = create_block(kind: "training_week", slots: [
        { child_block_id: run.id, day_offset: 2 },
        { child_block_id: strength.id, day_offset: 0 },
        { child_block_id: strength.id, day_offset: 2 },
        { "child_block_id" => run.id, "day_offset" => "0" }
      ])

      expect(block.slots.map { |slot| [ slot.day_offset, slot.position, slot.child_block_id ] }).to eq([
        [ 0, 0, strength.id ], [ 0, 1, run.id ], [ 2, 0, run.id ], [ 2, 1, strength.id ]
      ])
    end

    it "builds a 4-week program from 3 saved sessions" do
      long_run = create(:block, organization: organization)
      week = create_block(kind: "training_week", slots: [ [ strength, 0 ], [ run, 2 ], [ long_run, 4 ] ].map do |child, day|
        { child_block_id: child.id, day_offset: day }
      end)
      program = create_block(kind: "training_program",
                             slots: [ 0, 7, 14, 21 ].map { |day| { child_block_id: week.id, day_offset: day } })

      schedule = Blocks::Schedule.new(Blocks::TreeQuery.call(program))
      expect(schedule.entries.size).to eq(12)
      expect(schedule.length_days).to eq(28)
    end

    it "refuses a day_offset 9 in a week and a week inside a week" do
      expect { create_block(kind: "training_week", slots: [ { child_block_id: strength.id, day_offset: 9 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:day_offset]).to include(error: :outside_week) }
      expect { create_block(kind: "training_week", slots: [ { child_block_id: week.id, day_offset: 0 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:child_block]).to include(a_hash_including(error: :wrong_kind)) }
      expect(Block.where(kind: "training_week").count).to eq(1)
    end

    it "refuses a program offset that is not a week start, and a missing day" do
      expect { create_block(kind: "training_program", slots: [ { child_block_id: week.id, day_offset: 3 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:day_offset]).to include(error: :not_week_start) }
      expect { create_block(kind: "training_program", slots: [ { child_block_id: week.id } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record).to be_a(BlockSlot) }
    end

    it "refuses a child of another organization or an unknown id" do
      foreign = create(:block)

      expect { create_block(kind: "training_week", slots: [ { child_block_id: foreign.id, day_offset: 0 } ]) }
        .to invalid_on(:slots, :outside_organization)
      expect { create_block(kind: "training_week", slots: [ { child_block_id: SecureRandom.uuid, day_offset: 0 } ]) }
        .to invalid_on(:slots, :outside_organization)
    end

    it "refuses a malformed slot list" do
      expect { create_block(kind: "training_week", slots: { child_block_id: strength.id }) }.to invalid_on(:slots, :invalid_list)
      expect { create_block(kind: "training_week", slots: [ { day_offset: 0 } ]) }.to invalid_on(:slots, :invalid_list)
    end

    # Regression: day_offset strings were parsed with Kernel#Integer's prefix
    # rules, so "016" became 14 (octal) and "0x0e" became 14 (hex).
    it "reads a day_offset string as a plain decimal number" do
      expect { create_block(kind: "training_program", slots: [ { child_block_id: week.id, day_offset: "016" } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:day_offset]).to include(error: :not_week_start) }
      expect { create_block(kind: "training_program", slots: [ { child_block_id: week.id, day_offset: "0x0e" } ]) }
        .to raise_error(ActiveRecord::RecordInvalid)
      program = create_block(kind: "training_program", slots: [ { child_block_id: week.id, day_offset: "014" } ])
      expect(program.slots.map(&:day_offset)).to eq([ 14 ])
    end

    it "refuses slots on a session block" do
      expect { create_block(slots: [ { child_block_id: strength.id, day_offset: 0 } ]) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record.errors.details[:parent_block]).to include(error: :not_composite) }
    end
  end

  describe "cycles and depth" do
    # A week with a session: two levels.
    let(:week) do
      create_block(kind: "training_week",
                   slots: [ { child_block_id: create(:block, organization: organization).id, day_offset: 0 } ])
    end

    def program_of(*children)
      create_block(kind: "training_program", slots: children.map { |child| { child_block_id: child.id, day_offset: 0 } })
    end

    def update_slots(block, *children)
      described_class.update(block, attributes: {}, slots: children.map { |child| { child_block_id: child.id, day_offset: 0 } })
    end

    it "refuses a program containing itself" do
      program = program_of(week)

      expect { update_slots(program, program) }.to invalid_on(:slots, :cycle)
      expect(program.reload.slots.map(&:child_block_id)).to eq([ week.id ])
    end

    it "refuses a program containing one of its ancestors (indirect cycle)" do
      inner = program_of(create(:block, :week, organization: organization)) # shallow: depth is not what fails
      middle = program_of(inner)
      outer = program_of(middle)

      expect { update_slots(inner, outer) }.to invalid_on(:slots, :cycle)
      expect { update_slots(inner, middle) }.to invalid_on(:slots, :cycle)
      expect(inner.reload.version).to eq(1)
    end

    it "accepts 4 levels and refuses a 5th one" do
      outer = program_of(program_of(week))

      expect(Blocks::Schedule.new(Blocks::TreeQuery.call(outer)).depth).to eq(4)
      expect { program_of(outer) }.to invalid_on(:slots, :too_deep)
    end

    it "counts the blocks above when a nested block grows" do
      inner = program_of(week)
      program_of(inner)

      expect { update_slots(inner, program_of(week)) }.to invalid_on(:slots, :too_deep)
      expect(inner.reload.slots.map(&:child_block_id)).to eq([ week.id ])
    end
  end

  describe ".update" do
    let(:block) { create_block(sport: "strength", exercises: [ { exercise_id: squat.id, metrics: { "rir" => 2 } } ]) }

    it "applies the attributes and increments the version on every update" do
      described_class.update(block, attributes: { name: "Pierna A" })
      described_class.update(block, attributes: {})

      expect(block.reload).to have_attributes(name: "Pierna A", version: 3)
    end

    it "leaves exercises untouched when nil and replaces them when an array (even empty)" do
      described_class.update(block, attributes: { name: "Renamed" })
      expect(block.reload.block_exercises.count).to eq(1)

      described_class.update(block, attributes: {}, exercises: [ { exercise_id: lunge.id }, { exercise_id: squat.id } ])
      expect(block.reload.block_exercises.map(&:exercise_id)).to eq([ lunge.id, squat.id ])

      described_class.update(block, attributes: {}, exercises: [])
      expect(block.reload.block_exercises).to be_empty
    end

    it "accepts the matching version and refuses a stale one with StaleVersion" do
      described_class.update(block, attributes: { name: "v2" }, expected_version: 1)

      expect { described_class.update(block, attributes: { name: "late" }, expected_version: "1") }
        .to raise_error(Blocks::StaleVersion) { |e| expect(e.current_version).to eq(2) }
      expect(block.reload).to have_attributes(name: "v2", version: 2)
    end

    it "refuses a version that is not an integer" do
      expect { described_class.update(block, attributes: {}, expected_version: "abc") }.to invalid_on(:version, :invalid)
    end

    # Regression: "010" was read as 8 (octal) and "0x01" as 1 (hex).
    it "reads the expected version as a plain decimal number" do
      block.update!(version: 8)

      expect { described_class.update(block, attributes: {}, expected_version: "010") }
        .to raise_error(Blocks::StaleVersion) { |e| expect(e.current_version).to eq(8) }
      expect { described_class.update(block, attributes: {}, expected_version: "0x08") }.to invalid_on(:version, :invalid)
      expect(described_class.update(block, attributes: {}, expected_version: "08").version).to eq(9)
    end

    it "refuses a kind change but accepts the same kind" do
      expect { described_class.update(block, attributes: { kind: "training_week" }) }.to invalid_on(:kind, :immutable)
      expect(described_class.update(block, attributes: { kind: "training_session", name: "Same" }).name).to eq("Same")
    end

    it "revalidates the kept exercises when the sport changes" do
      expect { described_class.update(block, attributes: { sport: "trail" }) }
        .to raise_error(ActiveRecord::RecordInvalid) { |e| expect(e.record).to be_a(BlockExercise) }
      expect(block.reload).to have_attributes(sport: "strength", version: 1)
    end

    it "rolls everything back when a slot or exercise fails" do
      expect do
        described_class.update(block, attributes: { name: "Broken" }, exercises: [ { exercise_id: squat.id, sets: -1 } ])
      end.to raise_error(ActiveRecord::RecordInvalid)
      expect(block.reload).to have_attributes(name: "Block", version: 1)
      expect(block.block_exercises.count).to eq(1)
    end
  end
end
