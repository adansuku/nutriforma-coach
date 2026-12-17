# frozen_string_literal: true

require "rails_helper"

RSpec.describe Block, type: :model do
  let(:organization) { create(:organization) }

  it "builds a valid draft session with the defaults" do
    block = create(:block)

    expect(block).to have_attributes(status: "draft", source: "manual", version: 1, tags: [])
    expect(block).to be_session
    expect(block).not_to be_composite
  end

  it "requires an organization and a name" do
    block = build(:block, organization: nil, name: "")

    expect(block).not_to be_valid
    expect(block.errors.attribute_names).to include(:organization, :name)
  end

  it "accepts every kind in the column, the nutrition ones included" do
    described_class::KINDS.each { |kind| expect(build(:block, kind: kind)).to be_valid }
    expect(build(:block, kind: "circuit")).not_to be_valid
  end

  it "rejects unknown status and source" do
    expect(build(:block, status: "archived")).not_to be_valid
    expect(build(:block, source: "import")).not_to be_valid
  end

  it "never lets the kind change once saved" do
    block = create(:block)

    expect(block.update(kind: "training_week")).to be(false)
    expect(block.errors.details[:kind]).to include(error: :immutable)
  end

  it "quacks like a library item for LibraryItemPolicy" do
    expect(build(:block)).not_to be_global
    expect(build(:block, :published)).to be_published
    expect(build(:block, :week)).to be_composite
    expect(build(:block, :program)).to be_composite
  end

  it "normalizes tags (strip, drop blanks, unique) and keeps them limited" do
    expect(create(:block, tags: [ " fuerza ", "", "fuerza", "pierna" ]).tags).to eq(%w[fuerza pierna])
    expect(create(:block, tags: nil).tags).to eq([])
    expect(build(:block, tags: Array.new(21) { |i| "t#{i}" })).not_to be_valid
    expect(build(:block, tags: [ "x" * 41 ])).not_to be_valid
  end

  describe "sport and session_type" do
    it "validates the sport against the catalog" do
      expect(build(:block, sport: "boxing")).to be_valid
      expect(build(:block, sport: "quidditch")).not_to be_valid
    end

    it "accepts a session_type of the sport's vocabulary only" do
      expect(build(:block, sport: "trail", session_type: "long_run")).to be_valid

      block = build(:block, sport: "strength", session_type: "long_run")
      expect(block).not_to be_valid
      expect(block.errors[:session_type]).to be_present
    end

    it "accepts any known session_type when there is no sport" do
      expect(build(:block, sport: nil, session_type: "bag_work")).to be_valid
      expect(build(:block, sport: nil, session_type: "nap")).not_to be_valid
    end

    it "translates the kind name" do
      expect(described_class.kind_name("training_week")).to eq(I18n.t("blocks.kinds.training_week"))
    end
  end

  describe "deletion" do
    it "deletes its exercises and slots along with it" do
      week = create(:block, :week, organization: organization)
      session = create(:block, organization: organization)
      create(:block_slot, parent_block: week, child_block: session)
      create(:block_exercise, block: session)
      other_week = create(:block, :week, organization: organization)

      expect(other_week.destroy).to be_truthy
      expect { week.destroy! }.to change(BlockSlot, :count).by(-1)
      expect(Block.exists?(session.id)).to be(true)
    end

    it "refuses to delete a block used inside another one, leaving everything in place" do
      week = create(:block, :week, organization: organization)
      session = create(:block, organization: organization)
      create(:block_slot, parent_block: week, child_block: session)
      create(:block_exercise, block: session)

      expect(session.destroy).to be(false)
      expect { session.destroy! }.to raise_error(ActiveRecord::RecordNotDestroyed)
      expect(session.reload.block_exercises.count).to eq(1)
    end

    it "keeps the block when its creator is deleted" do
      user = create(:user, :coach)
      block = create(:block, created_by: user)

      user.destroy!

      expect(block.reload.created_by_id).to be_nil
    end

    it "makes the organization refuse to be deleted while it owns blocks" do
      create(:block, organization: organization)

      expect(organization.destroy).to be(false)
    end
  end
end
