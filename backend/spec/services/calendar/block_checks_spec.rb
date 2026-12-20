# frozen_string_literal: true

require "rails_helper"

# NUTRI-048: allergen blocks and diet/sport warnings of applying a block.
RSpec.describe Calendar::BlockChecks do
  let(:candidate) { Struct.new(:id, :name, :tags, :allergens) }
  let(:tofu) { candidate.new("r1", "Tofu", %w[vegan gluten_free], []) }
  let(:tortilla) { candidate.new("r2", "Tortilla", %w[vegetarian], %w[huevo]) }
  let(:profile) { build(:profile, sport: "trail", allergies: %w[huevo], diet_prefs: %w[vegetarian gluten_free]) }

  it "checks nothing without a profile" do
    checks = described_class.new(profile: nil, recipes: [ tortilla ], sports: [ "boxing" ])

    expect([ checks.blocked, checks.warnings ]).to eq([ [], [] ])
    expect { checks.refuse_blocked! }.not_to raise_error
  end

  it "blocks recipes with the client's allergens and refuses them" do
    checks = described_class.new(profile: profile, recipes: [ tofu, tortilla ], sports: [])

    expect(checks.blocked).to contain_exactly(include(code: "allergen_conflict", recipe_id: "r2", allergens: %w[huevo]))
    expect(checks.blocked.first[:message]).to include("Tortilla")
    expect { checks.refuse_blocked! }.to raise_error(Calendar::Error) { |error| expect(error.code).to eq("allergen_conflict") }
  end

  it "warns per recipe with the diets it misses (vegan satisfies vegetarian)" do
    checks = described_class.new(profile: profile, recipes: [ tofu, tortilla ], sports: [])

    expect(checks.warnings).to contain_exactly(include(code: "diet_mismatch", recipe_id: "r2", diet_prefs: %w[gluten_free]))
  end

  it "warns once per sport that is not the client's, and not without a client sport" do
    checks = described_class.new(profile: profile, recipes: [], sports: %w[trail boxing strength])

    expect(checks.warnings.map { |w| w[:sport] }).to eq(%w[boxing strength])
    expect(described_class.new(profile: build(:profile, sport: nil), recipes: [], sports: %w[boxing]).warnings).to eq([])
  end

  # NUTRI-115
  it "does not warn a gym client about a strength block, but does the other way round" do
    sports_warned = lambda do |client_sport, sports|
      described_class.new(profile: build(:profile, sport: client_sport), recipes: [], sports: sports).warnings.map { |w| w[:sport] }
    end

    expect(sports_warned.call("gym", %w[strength gym padel])).to eq(%w[padel])
    expect(sports_warned.call("strength", %w[gym])).to eq(%w[gym])
  end
end
