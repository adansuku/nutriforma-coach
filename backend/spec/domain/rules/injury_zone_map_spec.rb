# frozen_string_literal: true

require "rails_helper"

RSpec.describe Rules::InjuryZoneMap do
  describe ".for_area" do
    it "maps a known area to its muscle groups" do
      expect(described_class.for_area("rodilla")).to eq(%w[legs])
    end

    it "maps a multi-group area" do
      expect(described_class.for_area("lumbar")).to eq(%w[back core])
    end

    it "is case-insensitive and trims whitespace" do
      expect(described_class.for_area("  Rodilla  ")).to eq(%w[legs])
    end

    it "normalizes accents" do
      expect(described_class.for_area("muñeca")).to eq(%w[arms])
    end

    it "fails open (empty array) for an unmapped area" do
      expect(described_class.for_area("dedo del pie")).to eq([])
    end

    it "fails open for nil" do
      expect(described_class.for_area(nil)).to eq([])
    end
  end

  describe ".for_areas" do
    it "unions and deduplicates muscle groups across several areas" do
      result = described_class.for_areas(%w[rodilla tobillo])
      expect(result).to eq(%w[legs])
    end

    it "combines distinct groups from different areas" do
      result = described_class.for_areas(%w[rodilla hombro])
      expect(result).to contain_exactly("legs", "shoulders", "arms")
    end

    it "ignores unmapped areas without failing" do
      result = described_class.for_areas(%w[rodilla dedo_del_pie])
      expect(result).to eq(%w[legs])
    end

    it "returns empty for a blank list" do
      expect(described_class.for_areas([])).to eq([])
      expect(described_class.for_areas(nil)).to eq([])
    end
  end
end
