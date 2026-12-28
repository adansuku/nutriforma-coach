# frozen_string_literal: true

require "rails_helper"

# NUTRI-052: the nutrition target of a block (pure Ruby, no DB).
RSpec.describe Nutrition::BlockTarget do
  describe ".normalize" do
    it "casts numeric strings, rounds grams to one decimal and orders the keys" do
      expect(described_class.normalize(fat: "60.04", kcal: "2400", protein: 150, carbs: 250.26))
        .to eq("kcal" => 2400, "protein" => 150.0, "carbs" => 250.3, "fat" => 60.0)
    end

    it "takes a whole float as kcal" do
      expect(described_class.normalize("kcal" => 2000.0)).to eq("kcal" => 2000)
    end

    it "drops blank values and turns an empty target into nil" do
      expect(described_class.normalize("kcal" => "", "protein" => nil, "fat" => " 70 ")).to eq("fat" => 70.0)
      expect(described_class.normalize("kcal" => "  ")).to be_nil
      expect(described_class.normalize({})).to be_nil
    end

    it "leaves what it can't read untouched for the validation, unknown keys last" do
      expect(described_class.normalize("sugar" => 10, "kcal" => "2000.5", "carbs" => "lots"))
        .to eq("kcal" => "2000.5", "carbs" => "lots", "sugar" => 10)
      expect(described_class.normalize("2000")).to eq("2000")
      expect(described_class.normalize(nil)).to be_nil
    end
  end

  describe ".errors" do
    it "is empty for a valid target and for none" do
      expect(described_class.errors("kcal" => 2000, "protein" => 0.0, "fat" => 1000)).to eq([])
      expect(described_class.errors(nil)).to eq([])
    end

    it "reports the shape, unknown keys and out-of-range values" do
      expect(described_class.errors([ 1 ])).to eq([ [ :invalid, {} ] ])
      expect(described_class.errors("kcal" => 99, "sugar" => 1, "protein" => 1000.1, "fat" => "x")).to eq(
        [ [ :unknown_keys, { value: "sugar" } ], [ :kcal_out_of_range, { min: 100, max: 10_000 } ],
          [ :grams_out_of_range, { min: 0, max: 1000 } ] ]
      )
      expect(described_class.errors("kcal" => 10_001)).to eq([ [ :kcal_out_of_range, { min: 100, max: 10_000 } ] ])
      expect(described_class.errors("kcal" => 2000.5).map(&:first)).to eq([ :kcal_out_of_range ])
    end
  end

  describe ".scale" do
    it "sets kcal and scales the macro targets by the kcal ratio" do
      expect(described_class.scale({ "kcal" => 2400, "protein" => 120.0, "fat" => 80.0 }, 2000))
        .to eq("kcal" => 2000, "protein" => 100.0, "fat" => 66.7)
    end

    it "drops the macro targets when there was no kcal target, and starts one from nothing" do
      expect(described_class.scale({ "protein" => 120.0 }, 1800)).to eq("kcal" => 1800)
      expect(described_class.scale(nil, 1800)).to eq("kcal" => 1800)
    end
  end
end
