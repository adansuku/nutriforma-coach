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
end
