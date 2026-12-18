# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiGeneration, type: :model do
  it { is_expected.to validate_inclusion_of(:kind).in_array(described_class::KINDS) }
  it { is_expected.to validate_inclusion_of(:status).in_array(described_class::STATUSES) }
  it { is_expected.to validate_inclusion_of(:error_code).in_array(described_class::ERROR_CODES).allow_nil }

  it "keeps count within 1–10" do
    expect(build(:ai_generation, count: 0)).not_to be_valid
    expect(build(:ai_generation, count: 11)).not_to be_valid
    expect(build(:ai_generation, count: 10)).to be_valid
  end

  it "knows when it is finished and which model its items use" do
    expect(build(:ai_generation, status: "running")).not_to be_finished
    expect(build(:ai_generation, status: "partial")).to be_finished
    expect(build(:ai_generation, kind: "exercise").item_model).to eq(Exercise)
    expect(build(:ai_generation, kind: "recipe").item_model).to eq(Recipe)
  end

  it "lists the items that still exist" do
    recipe = create(:recipe)
    generation = create(:ai_generation, item_ids: [ recipe.id, SecureRandom.uuid ])

    expect(generation.items).to eq([ recipe ])
  end

  it "keeps its usage when deleted, and goes with its organization" do
    generation = create(:ai_generation)
    usage = create(:ai_usage, organization: generation.organization, ai_generation: generation)

    generation.destroy!
    expect(usage.reload.ai_generation_id).to be_nil

    generation.organization.destroy!
    expect(AiUsage.exists?(usage.id)).to be(false)
  end

  describe "block kinds (NUTRI-056)" do
    it "accepts the block kinds with count 1 only, in the model and the database" do
      expect(described_class::KINDS).to eq(described_class::ITEM_KINDS + described_class::BLOCK_KINDS)
      expect(build(:ai_generation, kind: "training_program", count: 1)).to be_valid
      expect(build(:ai_generation, kind: "training_program", count: 2)).not_to be_valid
      expect { create(:ai_generation, kind: "nutrition_week", count: 1) }.not_to raise_error
      expect { build(:ai_generation, kind: "meal", count: 1).save!(validate: false) }
        .to raise_error(ActiveRecord::StatementInvalid, /ai_generations_kind_check/)
    end

    it "knows it is a block and which model its new items use" do
      expect(build(:ai_generation, kind: "training_week")).to be_block
      expect(build(:ai_generation, kind: "recipe")).not_to be_block
      expect(build(:ai_generation, kind: "training_session").item_model).to eq(Exercise)
      expect(build(:ai_generation, kind: "nutrition_day").item_model).to eq(Recipe)
    end

    it "points at its root block, nullified when the block is deleted, with warnings defaulting to []" do
      block = create(:block, :program)
      generation = create(:ai_generation, organization: block.organization, kind: "training_program", count: 1, block: block)

      expect(generation.warnings).to eq([])
      block.destroy!
      expect(generation.reload.block_id).to be_nil
    end
  end
end
