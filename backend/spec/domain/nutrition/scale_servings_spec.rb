# frozen_string_literal: true

require "rails_helper"

# NUTRI-047: scaling a nutrition block's servings to a kcal target (pure Ruby).
RSpec.describe Nutrition::ScaleServings do
  def total_kcal(servings, kcal_per_serving)
    servings.zip(kcal_per_serving).sum { |serving, kcal| serving * kcal }
  end

  it "multiplies every serving by target / current, rounded to 0.01" do
    expect(described_class.call(servings: [ 1.0, 2.0 ], current_kcal: 2400, target_kcal: 2000)).to eq([ 0.83, 1.67 ])
  end

  it "scales a 4-meal 2 400 kcal day to 2 000 kcal within ±2 %" do
    kcal = [ 450, 720, 230, 512 ] # breakfast, lunch, snack, dinner
    servings = [ 1.0, 1.5, 1.0, 1.25 ]
    expect(total_kcal(servings, kcal)).to eq(2400)

    scaled = described_class.call(servings: servings, current_kcal: 2400, target_kcal: 2000)

    expect(total_kcal(scaled, kcal)).to be_within(40).of(2000)
    expect(scaled).to all(satisfy { |value| value == value.round(2) })
  end

  it "scales up as well" do
    expect(described_class.call(servings: [ 1.0 ], current_kcal: 1000, target_kcal: 2500)).to eq([ 2.5 ])
  end

  it "never goes below 0.01 servings" do
    expect(described_class.call(servings: [ 0.01, 1.0 ], current_kcal: 10_000, target_kcal: 100)).to eq([ 0.01, 0.01 ])
  end

  it "raises NoKcal when the block has no kcal" do
    expect { described_class.call(servings: [], current_kcal: 0, target_kcal: 2000) }
      .to raise_error(described_class::NoKcal)
    expect { described_class.call(servings: [ 1.0 ], current_kcal: nil, target_kcal: 2000) }
      .to raise_error(described_class::NoKcal)
  end
end
