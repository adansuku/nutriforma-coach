# frozen_string_literal: true

require "rails_helper"

RSpec.describe Ai::CandidateFoods do
  let(:organization) { create(:organization) }
  let!(:rice) { create(:food, name: "Arroz", allergens: []) }
  let!(:bread) { create(:food, name: "Pan", allergens: %w[gluten]) }
  let!(:milk) { create(:food, name: "Leche", allergens: %w[lactosa]) }
  let!(:own) { create(:food, :private_item, organization: organization, name: "Bebida propia", allergens: []) }

  before do
    create(:food, name: "Borrador global", status: "draft")
    create(:food, :private_item, organization: organization, name: "Borrador propio", status: "draft")
    create(:food, :private_item, name: "De otra organización")
  end

  def candidates(organization: self.organization, **brief)
    described_class.for(organization: organization, brief: Ai::Brief.new({ kind: "recipe" }.merge(brief)))
  end

  it "is the organization's published library, by name" do
    expect(candidates).to eq([ rice, own, milk, bread ])
  end

  it "is the global published catalog for staff" do
    expect(candidates(organization: nil)).to eq([ rice, milk, bread ])
  end

  it "drops foods with an excluded or diet-implied allergen" do
    expect(candidates(diet: %w[gluten_free])).to eq([ rice, own, milk ])
    expect(candidates(diet: %w[lactose_free], excluded_allergens: %w[gluten])).to eq([ rice, own ])
  end

  it "caps the list" do
    stub_const("#{described_class}::LIMIT", 2)

    expect(candidates).to eq([ rice, own ])
  end

  it "caps the list lower for a block brief (NUTRI-056)" do
    stub_const("#{described_class}::BLOCK_LIMIT", 1)

    expect(candidates(kind: "nutrition_day")).to eq([ rice ])
    expect(described_class::BLOCK_LIMIT).to be < described_class::LIMIT
  end
end
